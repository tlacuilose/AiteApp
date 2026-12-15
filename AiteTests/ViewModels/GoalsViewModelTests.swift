//
//  GoalsViewModelTests.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//
//  The Test Target's locale should be English

import Foundation
import Testing

@testable import Aite

@Suite
struct GoalsViewModelTests {
    let fakeGoalsService = FakeGoalsService()
    let viewModel: GoalsViewModel
    init() {
        fakeGoalsService.clearThrowables()
        viewModel = GoalsViewModel(goalsService: fakeGoalsService)
    }

    @Test
    func init_whenNoGoals_returnsEmptyArray() {
        let fakeGoalsService = FakeGoalsService()
        let viewModel = GoalsViewModel(goalsService: fakeGoalsService)
        #expect(viewModel.goals.isEmpty)
    }

    @Test
    func init_whenGoalsProvided_returnsGoals() {
        let fakeGoalsService = FakeGoalsService()
        let fakeGoal = Goal(name: "Test Goal", target: .money(100))
        try! fakeGoalsService.addGoal(fakeGoal)

        let viewModel = GoalsViewModel(goalsService: fakeGoalsService)
        #expect(viewModel.goals.count == 1)
        #expect(viewModel.goals.first == fakeGoal)
    }

    @Test
    func loadData_whenGoalsChange_refreshes() throws {
        let goal = Goal(name: "Test Goal", target: .money(100))
        try fakeGoalsService.addGoal(goal)
        viewModel.loadData()
        #expect(viewModel.goals == [goal])
    }

    @Test
    func addGoal_whenValidGoal_updatesGoals() {
        fakeGoalsService.removeAllGoals()

        let fakeGoal = Goal(name: "Test Goal", target: .money(100))
        try! viewModel.addGoal(fakeGoal)

        #expect(viewModel.goals.count == 1)
        #expect(viewModel.goals.first == fakeGoal)

        fakeGoalsService.removeAllGoals()
    }

    @Test
    func addGoal_whenServiceThrows_doesNotAddGoal() {
        fakeGoalsService.enableThrowables()
        fakeGoalsService.removeAllGoals()

        let fakeGoal = Goal(name: "Test Goal", target: .money(100))
        #expect(throws: (any Error).self) {
            try viewModel.addGoal(fakeGoal)
        }

        #expect(viewModel.goals.isEmpty)

        fakeGoalsService.clearThrowables()
    }

    @Test
    func removeGoal_whenGoalExists_updatesGoals() {
        fakeGoalsService.removeAllGoals()

        let goalOne = Goal(name: "Goal One", target: .money(100))
        let goalTwo = Goal(name: "Goal Two", target: .money(200))

        try! viewModel.addGoal(goalOne)
        try! viewModel.addGoal(goalTwo)

        try! viewModel.removeGoal(goalOne)

        #expect(viewModel.goals.count == 1)
        #expect(viewModel.goals.first == goalTwo)

        fakeGoalsService.removeAllGoals()
    }

    @Test
    func removeGoal_whenGoalIsNotSaved_doesNotUpdateGoals() {
        fakeGoalsService.removeAllGoals()

        let goalOne = Goal(name: "Goal One", target: .money(100))
        let goalTwo = Goal(name: "Goal Two", target: .money(200))

        try! viewModel.addGoal(goalOne)

        try! viewModel.removeGoal(goalTwo)

        #expect(viewModel.goals.count == 1)

        fakeGoalsService.removeAllGoals()
    }

    @Test
    func removeGoal_whenServiceThrows_doesNotRemoveGoal() {
        fakeGoalsService.enableThrowables()
        fakeGoalsService.removeAllGoals()

        let goalOne = Goal(name: "Goal One", target: .money(100))
        let goalTwo = Goal(name: "Goal Two", target: .money(200))

        fakeGoalsService.addGoalDoNotThrow(goalOne)
        fakeGoalsService.addGoalDoNotThrow(goalTwo)

        // Using the init to load the goals in the service
        let vm = GoalsViewModel(goalsService: fakeGoalsService)

        #expect(throws: (any Error).self) {
            try vm.removeGoal(goalOne)
        }

        #expect(vm.goals.count == 2)

        fakeGoalsService.clearThrowables()
        fakeGoalsService.removeAllGoals()
    }

    @Test
    func removeAllGoals_whenNotEmpty_emptiesGoals() {
        fakeGoalsService.removeAllGoals()

        let goalOne = Goal(name: "Goal One", target: .money(100))
        let goalTwo = Goal(name: "Goal Two", target: .money(200))

        try! viewModel.addGoal(goalOne)
        try! viewModel.addGoal(goalTwo)

        viewModel.removeAllGoals()

        #expect(viewModel.goals.isEmpty)
    }

    @Test
    func moveGoals_whenServiceDoesNotThrow_movesGoals() {
        fakeGoalsService.removeAllGoals()

        let goalOne = Goal(name: "Goal One", target: .money(1))
        let goalTwo = Goal(name: "Goal Two", target: .money(2))
        let goalThree = Goal(name: "Goal Three", target: .money(3))

        try! viewModel.addGoal(goalOne)
        try! viewModel.addGoal(goalTwo)
        try! viewModel.addGoal(goalThree)

        try! viewModel.moveGoals(from: IndexSet(integer: 0), to: 2)

        // Check the service to see how move works
        #expect(viewModel.goals.count == 3)

        fakeGoalsService.removeAllGoals()
    }

    @Test
    func moveGoals_whenServiceThrows_throwsError() {
        fakeGoalsService.removeAllGoals()

        let goalOne = Goal(name: "Goal One", target: .money(1))
        let goalTwo = Goal(name: "Goal Two", target: .money(2))
        let goalThree = Goal(name: "Goal Three", target: .money(3))

        try! viewModel.addGoal(goalOne)
        try! viewModel.addGoal(goalTwo)
        try! viewModel.addGoal(goalThree)

        fakeGoalsService.enableThrowables()

        #expect(throws: (any Error).self) {
            try viewModel.moveGoals(from: IndexSet(integer: 0), to: 2)
        }

        fakeGoalsService.clearThrowables()
        fakeGoalsService.removeAllGoals()
    }

    @Test
    func setRedeemedGoal_whenPossible_updateGivenGoal() {
        fakeGoalsService.removeAllGoals()

        let goalOne = Goal(name: "Goal One", target: .money(1))
        let goalTwo = Goal(name: "Goal Two", target: .money(2))

        try! viewModel.addGoal(goalOne)
        try! viewModel.addGoal(goalTwo)

        let context = GoalProgressContext.money(availableSavings: 2)

        try! viewModel.setRedeemedGoal(goal: goalTwo, context: context, redeemed: true)

        #expect(viewModel.goals[1].isRedeemed)

        fakeGoalsService.removeAllGoals()
    }

    @Test
    func multipleCreditGoalsAreAllowedAndEditingNotifiesSavings() throws {
        let service = FakeGoalsService()
        var changeCount = 0
        let vm = GoalsViewModel(goalsService: service) { changeCount += 1 }
        let first = Goal(name: "First", target: .money(100), isCredit: true)
        let second = Goal(name: "Second", target: .money(200), isCredit: true)
        try vm.addGoal(first)
        try vm.addGoal(second)
        #expect(vm.goals.filter(\.isCredit).count == 2)

        let edited = Goal(id: first.id, name: "Updated", target: .money(150), isCredit: true)
        try vm.updateGoal(edited)
        #expect(vm.goals.first?.id == first.id)
        #expect(vm.goals.first?.name == "Updated")
        #expect(changeCount == 3)
    }

    @Test
    func undoClaimAfterSpendingAllAvailableSavings() throws {
        let service = FakeGoalsService()
        var changes = 0
        let vm = GoalsViewModel(goalsService: service) { changes += 1 }
        let goal = Goal(name: "Trip", target: .money(100))
        try vm.addGoal(goal)
        try vm.setRedeemedGoal(goal: goal, context: .money(availableSavings: 100), redeemed: true)
        let claimed = try #require(vm.goals.first)
        #expect(claimed.isRedeemed)
        try vm.setRedeemedGoal(goal: claimed, context: .money(availableSavings: 0), redeemed: false)
        #expect(vm.goals.first == goal)
        #expect(service.getAllGoals().first == goal)
        #expect(changes == 3)
    }

    @Test
    func normalGoalCanBeRedeemedWhileAnotherIsCredit() throws {
        let service = FakeGoalsService()
        let vm = GoalsViewModel(goalsService: service)
        try vm.addGoal(Goal(name: "Credit", target: .money(100), isCredit: true))
        let goal = Goal(name: "Regular", target: .money(100))
        try vm.addGoal(goal)
        try vm.setRedeemedGoal(goal: goal, context: .money(availableSavings: 100), redeemed: true)
        #expect(vm.goals.last?.isRedeemed == true)
    }
}
