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

        let reference = GoalReference.money(from: 2)

        try! viewModel.setRedeemedGoal(goal: goalTwo, reference: reference, redeemed: true)

        #expect(viewModel.goals[1].isRedeemed)

        fakeGoalsService.removeAllGoals()
    }

    @Suite
    struct BorrowingTests {
        let fakeGoalsService = FakeGoalsService()
        let viewModel: GoalsViewModel

        init() {
            fakeGoalsService.clearThrowables()
            viewModel = GoalsViewModel(goalsService: fakeGoalsService)
        }

        @Test
        func borrow_whenMoneyGoal_succeeds() throws {
            fakeGoalsService.removeAllGoals()

            let goal = Goal(name: "Borrow money", target: .money(1000.0))
            try! viewModel.addGoal(goal)

            try! viewModel.setBorrowedGoal(goal: goal, borrow: true)

            #expect(viewModel.goals.first!.isBorrowed)

            fakeGoalsService.removeAllGoals()
        }

        @Test
        func unborrow_whenMoneyGoal_succeeds() throws {
            fakeGoalsService.removeAllGoals()

            let goal = Goal(name: "Borrow money", target: .money(1000.0))
            try! viewModel.addGoal(goal)

            try! viewModel.setBorrowedGoal(goal: goal, borrow: true)
            #expect(viewModel.goals.first!.isBorrowed)

            try! viewModel.setBorrowedGoal(goal: goal, borrow: false)
            #expect(!viewModel.goals.first!.isBorrowed)

            fakeGoalsService.removeAllGoals()
        }

        @Test
        func borrow_whenCalled_notifiesSavings() throws {
            fakeGoalsService.removeAllGoals()
            var changeCount = 0
            let notifyingViewModel = GoalsViewModel(goalsService: fakeGoalsService) {
                changeCount += 1
            }
            let goal = Goal(name: "Borrow money", target: .money(1000.0))
            try notifyingViewModel.addGoal(goal)
            try notifyingViewModel.setBorrowedGoal(goal: goal, borrow: true)
            #expect(changeCount == 2)
            fakeGoalsService.removeAllGoals()
        }

        @Test
        func borrow_whenAnotherGoalIsBorrowed_throws() {
            fakeGoalsService.removeAllGoals()

            let goal1 = Goal(name: "Borrow money 1", target: .money(1000.0))
            let goal2 = Goal(name: "Borrow money 2", target: .money(1000.0))
            try! viewModel.addGoal(goal1)
            try! viewModel.addGoal(goal2)

            try! viewModel.setBorrowedGoal(goal: goal1, borrow: true)

            #expect(throws: BorrowingError.alreadyBorrowed) {
                try viewModel.setBorrowedGoal(goal: goal2, borrow: true)
            }

            fakeGoalsService.removeAllGoals()
        }

        @Test
        func redeem_whenAnotherGoalIsBorrowed_throws() {
            fakeGoalsService.removeAllGoals()

            let goal1 = Goal(name: "Borrow money 1", target: .money(1000.0))
            let goal2 = Goal(name: "Redeem money 2", target: .money(1000.0))
            try! viewModel.addGoal(goal1)
            try! viewModel.addGoal(goal2)

            try! viewModel.setBorrowedGoal(goal: goal1, borrow: true)

            let reference = GoalReference.money(from: 1000.0)
            #expect(throws: UnredeemableGoalError.aGoalIsBorrowed) {
                try viewModel.setRedeemedGoal(goal: goal2, reference: reference, redeemed: true)
            }

            fakeGoalsService.removeAllGoals()
        }
    }
}
