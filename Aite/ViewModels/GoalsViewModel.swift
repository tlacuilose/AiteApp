//
//  GoalsViewModel.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//
import Foundation

class GoalsViewModel: ObservableObject {
    private let goalsService: GoalsServiceProtocol
    private let onGoalsChanged: () -> Void
    @Published private(set) var goals: [Goal] = []

    init(
        goalsService: GoalsServiceProtocol = GoalsService.shared,
        onGoalsChanged: @escaping () -> Void = {}
    ) {
        self.goalsService = goalsService
        self.onGoalsChanged = onGoalsChanged
        loadData()
    }

    func loadData() {
        goals = goalsService.getAllGoals()
    }

    func addGoal(_ goal: Goal) throws {
        try goalsService.addGoal(goal)

        loadData()
        onGoalsChanged()
    }

    func removeGoal(_ goal: Goal) throws {
        try goalsService.removeGoal(goal)

        loadData()
        onGoalsChanged()
    }

    func removeAllGoals() {
        goalsService.removeAllGoals()

        loadData()
        onGoalsChanged()
    }

    func moveGoals(from: IndexSet, to: Int) throws {
        try goalsService.moveGoals(from: from, to: to)

        loadData()
        onGoalsChanged()
    }

    func setRedeemedGoal(goal: Goal, reference: GoalReference, redeemed: Bool) throws {
        if goals.contains(where: { $0.isBorrowed && $0.id != goal.id }) {
            throw UnredeemableGoalError.aGoalIsBorrowed
        }

        var newGoal = goal
        try newGoal.updateRedeemed(reference: reference, redeem: redeemed)
        try goalsService.updateGoal(goalId: goal.id, newGoal: newGoal)

        loadData()
        onGoalsChanged()
    }

    func setBorrowedGoal(goal: Goal, borrow: Bool) throws {
        if goals.contains(where: { $0.isBorrowed && $0.id != goal.id }) {
            throw BorrowingError.alreadyBorrowed
        }

        var newGoal = goal
        try newGoal.updateBorrowed(borrow: borrow)
        try goalsService.updateGoal(goalId: goal.id, newGoal: newGoal)

        loadData()
        onGoalsChanged()
    }
}
