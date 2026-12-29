import Foundation
import Testing

@testable import Aite

@Suite
struct SavingsViewModelTests {
    @Test func estimatedDatesUseNetSavingsAndCurrentRate() throws {
        let savings = FakeSavingsService()
        let goals = FakeGoalsService()
        let start = Date().addingTimeInterval(-Utils.secondsInMonth / 2)
        try savings.setSavingsStartDate(start)
        try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: 100)])
        let trip = Goal(name: "Trip", target: .money(200), showsEstimatedCompletionDate: true)
        let credit = Goal(name: "Bike", target: .money(150), isCredit: true,
                          showsEstimatedCompletionDate: true)
        try goals.addGoal(credit)
        let vm = SavingsViewModel(savingsService: savings, goalsService: goals)
        let balance = vm.availableSavings
        let tripDate = try #require(vm.estimatedCompletionDate(for: trip))
        let creditDate = try #require(vm.estimatedCompletionDate(for: credit))
        #expect(abs(tripDate.timeIntervalSince(start) - 3.5 * Utils.secondsInMonth) < 0.01)
        #expect(abs(creditDate.timeIntervalSince(start) - 1.5 * Utils.secondsInMonth) < 0.01)
        #expect(vm.availableSavings == balance)

        try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: 200)])
        vm.loadData()
        let earlier = try #require(vm.estimatedCompletionDate(for: trip))
        #expect(abs(earlier.timeIntervalSince(start) - 1.75 * Utils.secondsInMonth) < 0.01)
    }

    @Test func estimatesRequireActiveOptedInMoneyGoalAndSavings() throws {
        let savings = FakeSavingsService()
        let vm = SavingsViewModel(savingsService: savings, goalsService: FakeGoalsService())
        let trip = Goal(name: "Trip", target: .money(200), showsEstimatedCompletionDate: true)
        #expect(vm.estimatedCompletionDate(for: trip) == nil)
        try savings.setSavingsStartDate(Date().addingTimeInterval(-Utils.secondsInMonth))
        vm.loadData()
        #expect(vm.estimatedCompletionDate(for: trip) == nil)
        try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: 100)])
        vm.loadData()
        #expect(vm.estimatedCompletionDate(for: trip) != nil)
        for goal in [
            Goal(name: "Hidden", target: .money(200), showsEstimatedCompletionDate: false),
            Goal(name: "Ready", target: .money(50), showsEstimatedCompletionDate: true),
            Goal(name: "Claimed", target: .money(200), isClaimed: true, showsEstimatedCompletionDate: true),
            Goal(name: "Time", target: .timeframe(days: 5), showsEstimatedCompletionDate: true)
        ] {
            #expect(vm.estimatedCompletionDate(for: goal) == nil)
        }
    }

    @Test func schedulesVisibleChangesWithoutReloadingStorage() throws {
        let service = FakeSavingsService()
        let start = Date(timeIntervalSinceReferenceDate: 750_000_000)
        try service.setSavingsStartDate(start)
        try service.setSavingItems([SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth / 1000)])
        let vm = SavingsViewModel(savingsService: service, goalsService: FakeGoalsService())
        try service.setSavingItems([])
        vm.update(at: start)
        let next = try #require(vm.nextUpdate(currencyUnit: 0.01, deadline: nil))
        #expect(abs(next.timeIntervalSince(start) - 5) < 0.01)
        #expect(vm.nextUpdate(currencyUnit: 1, deadline: nil) == start.addingTimeInterval(60))
        vm.update(at: start.addingTimeInterval(3600))
        #expect(abs(vm.availableSavings - 3.6) < 0.00001)
        #expect(vm.elapsedTimeText == Utils.timeIntervalToString(from: start, to: vm.balanceDate))
        vm.loadData()
        #expect(vm.availableSavings == 0)
        vm.update(at: start.addingTimeInterval(3599))
        #expect(vm.nextUpdate(currencyUnit: 1, deadline: nil) == start.addingTimeInterval(3600))
    }

    @Test func hiddenEstimatesStillScheduleReadinessAndCreditCoverage() throws {
        let service = FakeSavingsService()
        let goals = FakeGoalsService()
        let start = Date()
        try service.setSavingsStartDate(start)
        try service.setSavingItems([SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth)])
        let credit = Goal(name: "Bike", target: .money(0.25), isCredit: true, showsEstimatedCompletionDate: false)
        let trip = Goal(name: "Trip", target: .money(1), showsEstimatedCompletionDate: false)
        try goals.addGoal(credit)
        let vm = SavingsViewModel(savingsService: service, goalsService: goals)
        vm.update(at: start)
        let rows = GoalRowModel.rows([credit, trip], savings: vm, now: start)
        #expect(rows.allSatisfy { $0.estimatedCompletionDate == nil })
        #expect(rows[1].pendingCompletion == start.addingTimeInterval(1.25))
        #expect(vm.nextUpdate(currencyUnit: 0.01, deadline: nil) == start.addingTimeInterval(1))
        #expect(vm.nextUpdate(currencyUnit: 0.01, deadline: rows[0].pendingCompletion) == start.addingTimeInterval(0.25))
        vm.update(at: start.addingTimeInterval(1.5))
        #expect(GoalRowModel.rows([credit, trip], savings: vm, now: vm.balanceDate)[1].progress == 1)
    }

    @Test func startsUnconfigured() {
        let vm = SavingsViewModel(
            savingsService: FakeSavingsService(), goalsService: FakeGoalsService())
        #expect(vm.nextUpdate(currencyUnit: 0.01, deadline: nil) == nil)
        #expect(vm.savingsStartDate == nil)
        #expect(vm.monthlySavings == 0)
        #expect(vm.availableSavings == 0)
        #expect(vm.elapsedTimeText == String(localized: "Set a savings start date"))
    }

    @Test func computesSavingsFromConfiguration() throws {
        let savings = FakeSavingsService()
        let startDate = Calendar.current.date(byAdding: .month, value: -1, to: Date())!
        try savings.setSavingsStartDate(startDate)
        try savings.setSavingItems([
            SavingItem(description: "Coffee", monthlyAmount: 60),
            SavingItem(description: "Transit", monthlyAmount: 40)
        ])
        let vm = SavingsViewModel(savingsService: savings, goalsService: FakeGoalsService())
        #expect(vm.savingsStartDate == startDate)
        #expect(vm.monthlySavings == 100)
        #expect(vm.availableSavings > 90 && vm.availableSavings < 110)
    }

    @Test func multipleCreditGoalsReduceAvailableSavingsAfterRefresh() throws {
        let savings = FakeSavingsService()
        let goals = FakeGoalsService()
        try savings.setSavingsStartDate(Date().addingTimeInterval(-30 * 24 * 3600))
        try savings.setSavingItems([SavingItem(description: "Coffee", monthlyAmount: 1000)])
        let first = Goal(name: "First credit", target: .money(100), isCredit: true)
        let second = Goal(name: "Second credit", target: .money(50), isCredit: true)
        let vm = SavingsViewModel(savingsService: savings, goalsService: goals)
        let before = vm.availableSavings
        try goals.addGoal(first)
        try goals.addGoal(second)
        vm.loadData()
        #expect(abs(vm.availableSavings - (before - 150)) < 0.01)
    }

    @Test(arguments: [100.0, 250.50, 60.0])
    func convertingClaimToCreditReplacesTheDeduction(amount: Double) throws {
        let savings = FakeSavingsService()
        let goals = FakeGoalsService()
        try savings.setSavingsStartDate(Date().addingTimeInterval(-30 * 86400))
        try savings.setSavingItems([SavingItem(description: "Transit", monthlyAmount: 1000)])
        let summary = SavingsViewModel(savingsService: savings, goalsService: goals)
        let vm = GoalsViewModel(goalsService: goals) { summary.loadData() }
        let initial = summary.availableSavings
        let goal = Goal(name: "Trip", target: .money(100))
        try vm.addGoal(goal)
        try vm.claimGoal(goal, context: .money(availableSavings: initial))
        #expect(abs(summary.availableSavings - (initial - 100)) < 0.01)

        let claimed = try #require(vm.goals.first)
        let credit = Goal(id: claimed.id, name: claimed.name, target: .money(amount), isCredit: true)
        try vm.updateGoal(credit)
        #expect(vm.goals == [credit])
        #expect(abs(summary.availableSavings - (initial - amount)) < 0.01)
    }

    @Test(arguments: [0.0, 50.0])
    func coveredCreditIsPersistedAndCanBeUndone(balance: Double) throws {
        let service = GoalsService(defaults: FakeUserDefaults())
        let vm = GoalsViewModel(goalsService: service)
        let goal = Goal(name: "Trip", target: .money(500), isClaimed: true)
        try vm.addGoal(goal)
        try vm.updateGoal(Goal(id: goal.id, name: goal.name, target: goal.target, isCredit: true))
        try vm.autoClaimCredits(availableSavings: -0.01)
        #expect(vm.goals.first?.isClaimed == false)
        try vm.autoClaimCredits(availableSavings: balance)
        let claimed = try #require(service.getAllGoals().first)
        #expect(claimed.isClaimed && claimed.isCredit)
        #expect(claimed.progress(context: .money(availableSavings: balance)) == 1)
        try vm.undoClaimGoal(claimed)
        let restored = try #require(service.getAllGoals().first)
        #expect(!restored.isCredit && !restored.isClaimed)
    }

    @Test func overlappingCreditAndClaimFlagsOnlyDeductOnce() throws {
        let savings = FakeSavingsService()
        let goals = FakeGoalsService()
        try savings.setSavingsStartDate(Date())
        try goals.addGoal(Goal(name: "Trip", target: .money(100), isClaimed: true, isCredit: true))
        let summary = SavingsViewModel(savingsService: savings, goalsService: goals)
        #expect(summary.availableSavings == -100)
    }
}
