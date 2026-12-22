//
//  FakeGoalsService.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//

import Foundation

@testable import Aite

enum FakeGoalsServiceError: Error {
    case fake
}

class FakeGoalsService: GoalsServiceProtocol {
    private var shouldThrow: Bool = false
    private var goals: [Goal] = []

    func enableThrowables() {
        shouldThrow = true
    }

    func clearThrowables() {
        shouldThrow = false
    }

    func saveGoals(_ goals: [Goal]) throws {
        try goals.validateSequences()
        self.goals = goals
    }

    func getAllGoals() -> [Goal] {
        return goals
    }

    func addGoal(_ goal: Goal) throws {
        if shouldThrow {
            throw FakeGoalsServiceError.fake
        }
        goals.append(goal)
    }

    func addGoalDoNotThrow(_ goal: Goal) {
        goals.append(goal)
    }

    func removeGoal(_ goal: Goal) throws {
        if shouldThrow {
            throw FakeGoalsServiceError.fake
        }
        goals.removeAll { $0.id == goal.id }
    }

    func removeAllGoals() {
        goals.removeAll()
    }

    func moveGoals(from: IndexSet, to: Int) throws {
        if shouldThrow {
            throw FakeGoalsServiceError.fake
        }
        goals.move(fromOffsets: from, toOffset: to)
    }
    
    func updateGoal(goalId: UUID, newGoal: Goal) throws {
        guard let index = goals.firstIndex(of: goals.first(where: { $0.id == goalId })!) else {
            throw FakeGoalsServiceError.fake
        }
        goals[index] = newGoal
    }
}
