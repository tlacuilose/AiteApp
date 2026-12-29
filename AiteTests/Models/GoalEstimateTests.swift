import Foundation
import Testing
@testable import Aite

struct GoalEstimateTests {
    @Test func mainPreferencesSurviveUpgradeAndResave() throws {
        // Goal encoded by 50d7b11. A legacy timeframe false also represents a deliberate opt-out on dev.
        let bytes = Data("""
        [{"id":"00000000-0000-0000-0000-000000000004","isClaimed":false,"isCredit":false,
         "name":"Map","showsEstimatedCompletionDate":false,
         "target":{"timeframe":{"days":0,"months":3,"weeks":0,"years":0}}},
        {"id":"00000000-0000-0000-0000-000000000007","isClaimed":false,"isCredit":false,
         "name":"Tent","showsEstimatedCompletionDate":false,
         "target":{"money":{"_0":30}}},
        {"id":"00000000-0000-0000-0000-000000000008","isClaimed":false,"isCredit":false,
         "name":"Boots","showsEstimatedCompletionDate":true,
         "target":{"money":{"_0":40}}}]
        """.utf8)
        let defaults = FakeUserDefaults()
        defaults.set(bytes, forKey: GoalsService.DefaultsKeys.goals)
        let service = GoalsService(defaults: defaults)
        let goals = service.getAllGoals()
        #expect(goals.map(\.showsEstimatedCompletionDate) == [false, false, true])
        let first = try #require(goals.first)
        let start = Date()
        let row = GoalRowModel(goal: first, availableSavings: 0, startDate: start, now: start)
        #expect(row.estimatedCompletionDate == nil)
        #expect(row.pendingCompletion == Calendar.current.date(byAdding: .month, value: 3, to: start))
        try service.saveGoals(goals)
        #expect(service.getAllGoals() == goals)
    }

    @Test(arguments: [GoalTarget.money(50), .timeframe(months: 3)])
    func defaultsAndPersistence(target: GoalTarget) throws {
        let goal = Goal(name: "Trip", target: target)
        #expect(goal.showsEstimatedCompletionDate)
        let hidden = Goal(name: "Trip", target: target, showsEstimatedCompletionDate: false)
        let service = GoalsService(defaults: FakeUserDefaults())
        try service.saveGoals([goal, hidden])
        #expect(service.getAllGoals() == [goal, hidden])

        var legacy = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(goal)) as? [String: Any])
        legacy.removeValue(forKey: "showsEstimatedCompletionDate")
        let data = try JSONSerialization.data(withJSONObject: legacy)
        let old = try JSONDecoder().decode(Goal.self, from: data)
        #expect(!old.showsEstimatedCompletionDate)
    }

    @Test func selectedUnitsSurviveCalendarBoundaries() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let cases: [(GoalTarget, DateComponents, DateComponents)] = [
            (.timeframe(days: 1), .init(year: 2024, month: 3, day: 9), .init(year: 2024, month: 3, day: 10)),
            (.timeframe(weeks: 2), .init(year: 2024, month: 10, day: 27), .init(year: 2024, month: 11, day: 10)),
            (.timeframe(months: 3), .init(year: 2023, month: 11, day: 30), .init(year: 2024, month: 2, day: 29)),
            (.timeframe(years: 1), .init(year: 2024, month: 2, day: 29), .init(year: 2025, month: 2, day: 28))
        ]
        for (target, from, to) in cases {
            let components = try #require(target.timeframeComponents)
            let start = try #require(calendar.date(from: from)?.addingTimeInterval(43200))
            let finish = try #require(calendar.date(byAdding: components, to: start))
            #expect(calendar.dateComponents([.year, .month, .day], from: finish) == to)
            #expect(calendar.component(.hour, from: finish) == 12)
            guard case .timeframe(let d, let w, let m, let y) = target else { continue }
            #expect(components == DateComponents(year: y, month: m, day: d, weekOfMonth: w))
        }
    }

    @Test(arguments: [true, false])
    func displayDoesNotMoveDeadline(visible: Bool) throws {
        let calendar = Calendar.current
        let start = try #require(calendar.date(from: DateComponents(year: 2024, month: 1, day: 31,
                                                                   hour: 15, minute: 17, second: 33)))
        let finish = try #require(calendar.date(byAdding: .month, value: 1, to: start))
        let goal = Goal(name: "Trip", target: .timeframe(months: 1), showsEstimatedCompletionDate: visible)
        let missing = GoalRowModel(goal: goal, availableSavings: 0, startDate: nil, now: start)
        #expect(missing.estimatedCompletionDate == nil)
        for offset in [-1.0, 0, 1] {
            let now = finish.addingTimeInterval(offset)
            let row = GoalRowModel(goal: goal, availableSavings: 0, startDate: start, now: now)
            #expect(row.estimatedCompletionDate == (visible ? finish : nil))
            #expect(row.finishDate(now: now) == finish)
            #expect(row.pendingCompletion == (offset < 0 ? finish : nil))
            #expect(row.isAchieved == (offset >= 0))
            #expect(GoalVisibility(inProgressOnly: true).includes(row) == (offset < 0))
            let later = GoalRowModel(goal: Goal(name: "Bike", target: .money(100)), availableSavings: 0,
                                     startDate: start, now: now, fundingDate: finish.addingTimeInterval(2))
            #expect(GoalOrder.earliest.ordered([later, row], now: now).first?.id == goal.id)
        }
    }

    @Test(arguments: [true, false])
    func visibilityPreservesCreditAndSequenceReservations(visible: Bool) throws {
        let now = Date()
        let service = GoalsService(defaults: FakeUserDefaults())
        let credit = Goal(name: "Tent", target: .money(150), isCredit: true, showsEstimatedCompletionDate: visible)
        let bike = Goal(name: "Bike", target: .money(200), showsEstimatedCompletionDate: visible)
        let trip = Goal(name: "Trip", target: .money(300), showsEstimatedCompletionDate: visible, follows: bike.id)
        try service.saveGoals([credit, bike, trip])
        let savings = FakeSavingsService()
        try savings.setSavingsStartDate(now.addingTimeInterval(-100))
        try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth)])
        let vm = SavingsViewModel(savingsService: savings, goalsService: service)
        vm.update(at: now)
        #expect(abs(vm.availableSavings + 50) < 0.001)
        let rows = GoalRowModel.rows(service.getAllGoals(), savings: vm, now: now)
        #expect(rows.last?.waitingFor == bike.name)
        for (row, seconds) in zip(rows, [50.0, 250, 550]) {
            let date = now.addingTimeInterval(seconds)
            #expect(row.pendingCompletion == date)
            #expect(row.estimatedCompletionDate == (visible ? date : nil))
        }
    }
}
