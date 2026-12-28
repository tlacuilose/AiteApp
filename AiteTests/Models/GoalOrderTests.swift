import CanopyKit
import Foundation
import Testing
@testable import Aite

struct GoalOrderTests {
    let now = Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10))!

    @Test func menuKeepsEarliestBetweenCustomAndLatest() {
        #expect(GoalOrder.allCases == [.custom, .earliest, .latest])
        #expect(GoalOrder.allCases.map(\.icon) == [
            "arrow.up.arrow.down", "hourglass.bottomhalf.filled", "hourglass.tophalf.filled"
        ])
    }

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
        let unknown = ["Unknown", "No start"]
        #expect(GoalOrder.earliest.ordered(rows, now: now).map(\.goal.name) == ["Claimed", "Past", "Ready", "B", "A"] + unknown)
        #expect(GoalOrder.latest.ordered(rows, now: now).map(\.goal.name) == ["Claimed", "A", "B", "Ready", "Past"] + unknown)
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
        let hidden = GoalVisibility(inProgressOnly: true)
        func rows() -> [GoalRowModel] { GoalRowModel.rows(vm.goals, savings: savings, now: now) }
        #expect(rows().filter(hidden.includes).map(\.id) == [funding.id])
        try vm.autoClaimCredits(availableSavings: savings.availableSavings)
        let original = rows()
        #expect(original.last?.goal.isClaimed == true)
        let garden = GardenCollection(original.map(\.gardenEntry))
        #expect(garden.garden.plants.count == 4)
        let date = try #require(original[5].estimatedCompletionDate)
        #expect(abs(date.timeIntervalSince(now) - 120 * 86_400.0 / 95) < 0.001)
        for order in GoalOrder.allCases {
            let ordered = order.ordered(original, now: now)
            #expect(ordered.prefix(3).map(\.id) == [parent.id, child.id, credit.id])
            #expect(ordered.count == original.count)
            #expect(ordered.first { $0.id == waiting.id }?.waitingFor == ready.name)
            for _ in 0..<3 {
                let visible = ordered.filter(hidden.includes)
                #expect(visible.map(\.id) == [funding.id])
                #expect(ordered.filter(GoalVisibility().includes).map(\.goal) == ordered.map(\.goal))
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
        let filter = GoalVisibility(inProgressOnly: true)
        func visible(_ offset: Double) -> Bool {
            filter.includes(GoalRowModel(goal: goal, availableSavings: 0, startDate: now,
                                         now: now.addingTimeInterval(offset)))
        }
        #expect(visible(86_399))
        #expect(!visible(86_400))
    }

    @Test func exactThresholdsAndPinningSurviveRepeatedTransitions() throws {
        let filter = GoalVisibility(inProgressOnly: true)
        let money = Goal(name: "Map", target: .money(100))
        let claimed = Goal(name: "Bag", target: .money(10), isClaimed: true)
        let credit = Goal(name: "Pass", target: .money(25), isCredit: true)
        let time = Goal(name: "Hike", target: .timeframe(days: 1))
        let later = Goal(name: "Camp", target: .timeframe(days: 2))
        let goals = [money, time, claimed, later, credit]
        for order in GoalOrder.allCases {
            for _ in 0..<3 {
                let service = GoalsService(defaults: FakeUserDefaults())
                try service.saveGoals(goals)
                let vm = GoalsViewModel(goalsService: service)
                let savings = FakeSavingsService()
                try savings.setSavingsStartDate(now)
                try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth / 640)])
                let summary = SavingsViewModel(savingsService: savings, goalsService: service)
                func timeline(_ seconds: Double) -> [GoalRowModel] {
                    summary.update(at: now.addingTimeInterval(seconds))
                    return order.ordered(GoalRowModel.rows(vm.goals, savings: summary, now: summary.balanceDate),
                                         now: summary.balanceDate)
                }
                // $135 accrued at one day, less $10 claimed and $25 Credit.
                let before = timeline(86_393.6)
                let almost = try #require(before.first { $0.id == money.id })
                #expect(abs(almost.progress - 0.9999) < 0.000001)
                #expect(Set(before.filter(filter.includes).map(\.id)) == [money.id, time.id, later.id])
                try vm.autoClaimCredits(availableSavings: summary.availableSavings)
                let after = timeline(86_401)
                #expect(after.prefix(2).map(\.id) == [claimed.id, credit.id])
                #expect(after.filter(filter.includes).map(\.id) == [later.id])
                let ready = try #require(after.first { $0.id == money.id })
                try vm.claimGoal(money, context: try #require(ready.context))
                #expect(timeline(86_401).first?.id == money.id)
                try vm.undoClaimGoal(vm.goals[0])
                #expect(timeline(86_401).map(\.id) == after.map(\.id))
                #expect(service.getAllGoals().map(\.id) == goals.map(\.id))
            }
        }
    }

    @Test func pinningAndFilteringConnectOnlyVisibleNeighbors() throws {
        let claim = Goal(name: "Boots", target: .money(10), isClaimed: true)
        let ready = Goal(name: "Pack", target: .money(20), follows: claim.id)
        let full = Goal(name: "Map", target: .money(30), follows: ready.id)
        let partial = Goal(name: "Rope", target: .money(100), follows: full.id)
        let other = Goal(name: "Tent", target: .money(500))
        let goals = [other, claim, ready, full, partial]
        let service = FakeSavingsService()
        try service.setSavingsStartDate(now.addingTimeInterval(-110))
        try service.setSavingItems([SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth)])
        let storage = GoalsService(defaults: FakeUserDefaults())
        try storage.saveGoals(goals)
        let savings = SavingsViewModel(savingsService: service, goalsService: storage)
        savings.update(at: now)
        let rows = GoalRowModel.rows(goals, savings: savings, now: now)
        #expect(rows[3].progress == 1 && rows[4].progress == 0.5)
        #expect(rows[4].waitingFor == full.name)
        let filter = GoalVisibility(inProgressOnly: true)
        for order in GoalOrder.allCases {
            let all = order.ordered(rows, now: now)
            let links = GoalLinks(display: all.map(\.goal), goals: goals)
            #expect(all.first?.id == claim.id)
            #expect(links.parents == [ready.id, full.id])
            #expect(links.followers == [full.id, partial.id])
            #expect(links.separated[ready.id] == claim.name)
            let visible = all.filter(filter.includes)
            #expect(Set(visible.map(\.id)) == [other.id, partial.id])
            let reduced = GoalLinks(display: visible.map(\.goal), goals: goals)
            #expect(reduced.parents.isEmpty && reduced.followers.isEmpty)
            #expect(reduced.separated[partial.id] == full.name)
            #expect(visible.first { $0.id == partial.id }?.pendingCompletion == rows.last?.pendingCompletion)
            #expect(storage.getAllGoals() == goals)
        }
    }
}
