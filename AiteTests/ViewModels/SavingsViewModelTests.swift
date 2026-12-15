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
}
