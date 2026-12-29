import Foundation
import Testing
@testable import Aite

struct BehaviorContractTests {
    @Test func coverageBoundaryAndReversal() throws {
        let start = Date(timeIntervalSinceReferenceDate: 730_000_000)
        let savings = FakeSavingsService()
        let goals = FakeGoalsService()
        try savings.setSavingsStartDate(start)
        try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: 100)])
        let credit = Goal(name: "Trip", target: .money(100), isCredit: true)
        try goals.addGoal(credit)
        let vm = GoalsViewModel(goalsService: goals)
        let balance = SavingsViewModel(savingsService: savings, goalsService: goals)
        let nominal = start.addingTimeInterval(Utils.secondsInMonth)
        balance.update(at: nominal)
        // The existing Double calculation may be just below zero at a displayed zero.
        #expect(abs(balance.availableSavings) < 0.000001)
        let covered = nominal.addingTimeInterval(1)
        balance.update(at: covered.addingTimeInterval(-2))
        try vm.autoClaimCredits(availableSavings: balance.availableSavings)
        #expect(!vm.goals[0].isClaimed)
        balance.update(at: covered)
        let net = balance.availableSavings
        #expect(net > 0)
        try vm.autoClaimCredits(availableSavings: balance.availableSavings)
        balance.loadData()
        balance.update(at: covered)
        #expect(vm.goals[0].isClaimed)
        #expect(balance.availableSavings == net)
        try vm.autoClaimCredits(availableSavings: -1)
        #expect(vm.goals[0].isClaimed)
        try vm.undoClaimGoal(vm.goals[0])
        balance.loadData()
        balance.update(at: covered)
        #expect(!vm.goals[0].isCredit && !vm.goals[0].isClaimed)
        #expect(balance.availableSavings == net + 100)
    }
}
