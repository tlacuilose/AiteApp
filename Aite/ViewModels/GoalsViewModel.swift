#if DEBUG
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
        goalsService: GoalsServiceProtocol = GoalsService(),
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

    func replaceGoals(_ updated: [Goal]) throws {
        try goalsService.saveGoals(updated)
        loadData()
        onGoalsChanged()
    }

    func updateGoal(_ goal: Goal, detachHead: Bool = false) throws {
        if detachHead {
            try replaceGoals(goals.editing(goal, detachHead: true))
            return
        }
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

    func claimGoal(_ goal: Goal, context: GoalProgressContext) throws {
        var updatedGoal = goal
        try updatedGoal.claim(context: context)
        try updateGoal(updatedGoal)
    }

    func undoClaimGoal(_ goal: Goal) throws {
        var updatedGoal = goal
        updatedGoal.undoClaim()
        try updateGoal(updatedGoal)
    }
}

#endif
