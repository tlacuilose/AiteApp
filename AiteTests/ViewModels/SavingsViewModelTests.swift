import Foundation
import Testing

@testable import Aite

@Suite
struct SavingsViewModelTests {
    @Test func startsUnconfigured() {
        let vm = SavingsViewModel(
            savingsService: FakeSavingsService(), goalsService: FakeGoalsService())
        #expect(vm.savingsStartDate == nil)
        #expect(vm.savingsPerMonth == 0)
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
        #expect(vm.savingsPerMonth == 100)
        #expect(vm.availableSavings > 90 && vm.availableSavings < 110)
    }

    @Test func borrowedGoalReducesAvailableSavingsAfterRefresh() throws {
        let savings = FakeSavingsService()
        let goals = FakeGoalsService()
        try savings.setSavingsStartDate(Date().addingTimeInterval(-30 * 24 * 3600))
        try savings.setSavingItems([SavingItem(description: "Coffee", monthlyAmount: 1000)])
        let goal = Goal(name: "Borrow", target: .money(100))
        try goals.addGoal(goal)
        let vm = SavingsViewModel(savingsService: savings, goalsService: goals)
        let before = vm.availableSavings
        var borrowedGoal = goal
        try borrowedGoal.updateBorrowed(borrow: true)
        try goals.updateGoal(goalId: goal.id, newGoal: borrowedGoal)
        vm.loadData()
        #expect(abs(vm.availableSavings - (before - 100)) < 0.01)
    }
}
