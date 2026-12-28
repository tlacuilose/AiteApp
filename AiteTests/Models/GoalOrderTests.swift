import CanopyKit
import Foundation
import Testing
@testable import Aite

struct GoalOrderTests {
    let now = Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10))!

    @Test func sequenceUsesFinalFundingTimeWithoutChangingAllocation() throws {
        let service = FakeSavingsService()
        try service.setSavingsStartDate(Date().addingTimeInterval(-86_400))
        try service.setSavingItems([SavingItem(description: "Work", monthlyAmount: 100)])
        let savings = SavingsViewModel(savingsService: service, goalsService: GoalsService(defaults: FakeUserDefaults()))
        let first = Goal(name: "First", target: .money(100))
        let last = Goal(name: "Last", target: .money(200), follows: first.id)
        let middle = Goal(name: "Middle", target: .timeframe(months: 2))
        let rows = GoalRowModel.rows([first, last, middle], savings: savings, now: savings.balanceDate)
        let sorted = GoalOrder.earliest.ordered(rows, now: savings.balanceDate)
        #expect(sorted.map(\.goal) == [middle, first, last])
        #expect(sorted.last?.waitingFor == first.name)
        #expect(sorted.last?.progress == rows[1].progress)
        #expect(sorted.last?.estimatedCompletionDate == nil)
        #expect(sorted.last?.pendingCompletion == rows[1].pendingCompletion)
        #expect(GoalOrder.latest.ordered(rows, now: savings.balanceDate).map(\.goal) == [first, last, middle])
        #expect(GoalOrder.custom.ordered(rows, now: savings.balanceDate).map(\.goal) == [first, last, middle])
    }

    @Test func datesUsePreciseTimesAndUnknownsStayLast() {
        func row(_ name: String, _ target: GoalTarget = .money(100), claimed: Bool = false,
                 seconds: Double? = nil, start: Date? = nil) -> GoalRowModel {
            GoalRowModel(goal: Goal(name: name, target: target, isClaimed: claimed),
                         availableSavings: 10, startDate: start, now: now,
                         fundingDate: seconds.map { now.addingTimeInterval($0) })
        }
        let rows = [
            row("Unknown"), row("A", seconds: 90_000), row("Claimed", claimed: true),
            row("Ready", .money(5)), row("No start", .timeframe(days: 1)),
            row("B", seconds: 86_400), row("Past", .timeframe(days: 1), start: now.addingTimeInterval(-259_200))
        ]
        let unknown = ["Unknown", "Claimed", "No start"]
        #expect(GoalOrder.earliest.ordered(rows, now: now).map(\.goal.name) == ["Past", "Ready", "B", "A"] + unknown)
        #expect(GoalOrder.latest.ordered(rows, now: now).map(\.goal.name) == ["A", "B", "Ready", "Past"] + unknown)
    }

    @Test func sameDayReadyAndFunding() throws {
        let service = FakeSavingsService()
        try service.setSavingsStartDate(now.addingTimeInterval(-180))
        try service.setSavingItems([SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth * 5 / 6)])
        let savings = SavingsViewModel(savingsService: service, goalsService: GoalsService(defaults: FakeUserDefaults()))
        savings.update(at: now)
        #expect(abs(savings.availableSavings - 150) < 0.001)
        let goals = [100, 200, 20, 250, 20].map { Goal(name: String($0), target: .money(Double($0))) }
        let rows = GoalRowModel.rows(goals, savings: savings, now: now)
        #expect(rows[1].finishDate(now: now) == now.addingTimeInterval(60))
        #expect(rows[3].finishDate(now: now) == now.addingTimeInterval(120))
        let original = Array(rows.prefix(3))
        #expect(GoalOrder.earliest.ordered(original, now: now).map(\.goal.name) == ["20", "100", "200"])
        #expect(GoalOrder.latest.ordered(original, now: now).map(\.goal.name) == ["200", "100", "20"])
        #expect(GoalOrder.custom.ordered(original, now: now).map(\.goal.name) == ["100", "200", "20"])
        for _ in 0..<3 {
            #expect(GoalOrder.earliest.ordered(rows, now: now).map(\.id) == [2, 4, 0, 1, 3].map { goals[$0].id })
            #expect(GoalOrder.latest.ordered(rows, now: now).map(\.id) == [3, 1, 0, 2, 4].map { goals[$0].id })
            #expect(GoalOrder.custom.ordered(rows, now: now).map(\.goal) == goals)
        }
    }

    @Test func equalTimeGroupsKeepTheirSlotsInEveryPermutation() {
        let large = Goal(name: "Tent", target: .money(100))
        let small = Goal(name: "Map", target: .money(20))
        let start = Goal(name: "Boots", target: .money(10))
        let end = Goal(name: "Pack", target: .money(30), follows: start.id)
        let time = Goal(name: "Hike", target: .timeframe(days: 1))
        let groups = [[large], [start, end], [small], [time]]
        func check(_ indices: [Int]) {
            if indices.count < groups.count {
                for i in groups.indices where !indices.contains(i) { check(indices + [i]) }
                return
            }
            let goals = indices.flatMap { groups[$0] }
            let rows = goals.map {
                GoalRowModel(goal: $0, availableSavings: 150, startDate: now.addingTimeInterval(-86_400),
                             now: now, waitingFor: $0.follows == nil ? nil : start.name)
            }
            for order in [GoalOrder.earliest, .latest] {
                var amounts = order == .earliest ? [small, large] : [large, small]
                let expected = goals.map { $0 == small || $0 == large ? amounts.removeFirst() : $0 }
                #expect(order.ordered(rows, now: now).map(\.goal) == expected)
            }
        }
        check([])
    }

    @Test func visibilityLeavesFundingLinksAndGardenIntact() throws {
        let parent = Goal(name: "Boots", target: .money(10), isClaimed: true)
        let child = Goal(name: "Pack", target: .money(20), isClaimed: true, follows: parent.id)
        let ready = Goal(name: "Rope", target: .money(30), follows: child.id)
        let waiting = Goal(name: "Gloves", target: .money(40), follows: ready.id)
        let funding = Goal(name: "Tent", target: .money(200), showsEstimatedCompletionDate: true, follows: waiting.id)
        let credit = Goal(name: "Bike", target: .money(10), isCredit: true)
        let past = Goal(name: "Hike", target: .timeframe(days: 1))
        let service = GoalsService(defaults: FakeUserDefaults())
        try service.saveGoals([past, parent, child, ready, waiting, funding, credit])
        let vm = GoalsViewModel(goalsService: service)
        let savingsService = FakeSavingsService()
        try savingsService.setSavingsStartDate(now.addingTimeInterval(-172_800))
        try savingsService.setSavingItems([SavingItem(description: "Work", monthlyAmount: 95 * Utils.secondsInMonth / 86_400)])
        let savings = SavingsViewModel(savingsService: savingsService, goalsService: service)
        savings.update(at: now)
        let hidden = GoalVisibility(showClaimed: false, showCompleted: false)
        func rows() -> [GoalRowModel] { GoalRowModel.rows(vm.goals, savings: savings, now: now) }
        #expect(rows().filter(hidden.includes).last?.id == credit.id)
        try vm.autoClaimCredits(availableSavings: savings.availableSavings)
        let original = rows()
        #expect(original.last?.goal.isClaimed == true)
        let garden = GardenCollection(original.map(\.gardenEntry))
        #expect(garden.garden.plants.count == 4)
        let date = try #require(original[5].estimatedCompletionDate)
        #expect(abs(date.timeIntervalSince(now) - 120 * 86_400.0 / 95) < 0.001)
        for claimed in [true, false] {
            for completed in [true, false] {
                let filter = GoalVisibility(showClaimed: claimed, showCompleted: completed)
                let visible = original.filter(filter.includes)
                var expected = completed ? [past.id] : []
                if claimed { expected += [parent.id, child.id] }
                expected += [ready.id, waiting.id, funding.id]
                if claimed { expected.append(credit.id) }
                #expect(visible.map(\.id) == expected)
                #expect(visible.first { $0.id == waiting.id }?.waitingFor == ready.name)
                #expect(visible.first { $0.id == funding.id }?.estimatedCompletionDate == date)
                #expect(visible.first { $0.id == funding.id }?.progress == original[5].progress)
                #expect(abs(savings.availableSavings - 150) < 0.001)
                #expect(service.getAllGoals() == original.map(\.goal))
                let current = GardenCollection(rows().map(\.gardenEntry), snapshot: garden.snapshot)
                #expect(current.garden.plants == garden.garden.plants)
            }
        }
    }

    @Test func completionBecomesHiddenAtDeadline() {
        let goal = Goal(name: "Hike", target: .timeframe(days: 1))
        let filter = GoalVisibility(showCompleted: false)
        func visible(_ offset: Double) -> Bool {
            filter.includes(GoalRowModel(goal: goal, availableSavings: 0, startDate: now,
                                         now: now.addingTimeInterval(offset)))
        }
        #expect(visible(86_399))
        #expect(!visible(86_400))
    }
}
