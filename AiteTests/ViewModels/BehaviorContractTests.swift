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
        let covered = start.addingTimeInterval(Utils.secondsInMonth)
        balance.update(at: covered.addingTimeInterval(-1))
        try vm.autoClaimCredits(availableSavings: balance.availableSavings)
        #expect(!vm.goals[0].isClaimed)
        balance.update(at: covered)
        #expect(balance.availableSavings == 0)
        try vm.autoClaimCredits(availableSavings: balance.availableSavings)
        balance.loadData()
        balance.update(at: covered)
        #expect(vm.goals[0].isClaimed)
        #expect(balance.availableSavings == 0)
        try vm.autoClaimCredits(availableSavings: -1)
        #expect(vm.goals[0].isClaimed)
        try vm.undoClaimGoal(vm.goals[0])
        balance.loadData()
        balance.update(at: covered)
        #expect(!vm.goals[0].isCredit && !vm.goals[0].isClaimed)
        #expect(balance.availableSavings == 100)
    }
}
