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

    func updateGoal(_ goal: Goal) throws {
        try goalsService.updateGoal(goalId: goal.id, newGoal: goal)
        loadData()
        onGoalsChanged()
    }

    func moveGoals(from: IndexSet, to: Int) throws {
        try goalsService.moveGoals(from: from, to: to)

        loadData()
        onGoalsChanged()
    }

    func autoClaimCredits(availableSavings: Double) throws {
        guard availableSavings >= 0 else { return }
        var changed = false
        defer {
            // Claiming an existing Credit does not change its deduction.
            if changed { loadData() }
        }
        for var goal in goals {
            guard goal.autoClaimIfCovered(availableSavings: availableSavings) else { continue }
            try goalsService.updateGoal(goalId: goal.id, newGoal: goal)
            changed = true
        }
    }

    func setRedeemedGoal(goal: Goal, context: GoalProgressContext, redeemed: Bool) throws {
        var newGoal = goal
        try newGoal.updateRedeemed(context: context, redeem: redeemed)
        try goalsService.updateGoal(goalId: goal.id, newGoal: newGoal)

        loadData()
        onGoalsChanged()
    }

}
