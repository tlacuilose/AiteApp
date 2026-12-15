import Foundation
import Testing

@testable import Aite

@Suite
struct SavingsViewModelTests {
    @Test func startsUnconfigured() {
        let vm = SavingsViewModel(
            savingsService: FakeSavingsService(), goalsService: FakeGoalsService())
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
        try vm.setRedeemedGoal(goal: goal, context: .money(availableSavings: initial), redeemed: true)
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
        let goal = Goal(name: "Trip", target: .money(500), isRedeemed: true)
        try vm.addGoal(goal)
        try vm.updateGoal(Goal(id: goal.id, name: goal.name, target: goal.target, isCredit: true))
        try vm.autoClaimCredits(availableSavings: -0.01)
        #expect(vm.goals.first?.isRedeemed == false)
        try vm.autoClaimCredits(availableSavings: balance)
        let claimed = try #require(service.getAllGoals().first)
        #expect(claimed.isRedeemed && claimed.isCredit)
        #expect(claimed.progress(context: .money(availableSavings: balance)) == 1)
        try vm.setRedeemedGoal(goal: claimed, context: .money(availableSavings: balance), redeemed: false)
        let restored = try #require(service.getAllGoals().first)
        #expect(!restored.isCredit && !restored.isRedeemed)
    }

    @Test func overlappingCreditAndClaimFlagsOnlyDeductOnce() throws {
        let savings = FakeSavingsService()
        let goals = FakeGoalsService()
        try savings.setSavingsStartDate(Date())
        try goals.addGoal(Goal(name: "Trip", target: .money(100), isRedeemed: true, isCredit: true))
        let summary = SavingsViewModel(savingsService: savings, goalsService: goals)
        #expect(summary.availableSavings == -100)
    }
}
