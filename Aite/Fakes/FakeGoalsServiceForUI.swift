#if DEBUG
//
//  FakeGoalsServiceForUI.swift
//  Aite
//
//  Created by Jose Tlacuilo on 26/03/25.
//
import Foundation

enum FakeUIError: Error, LocalizedError {
    case goalNotCodable
    case negativeValue

    var errorDescription: String? {
        switch self {
        case .goalNotCodable:
            return String(localized: "The goal is not codable")
        case .negativeValue:
            return String(localized: "The amount cannot be negative")
        }
    }
}

class FakeGoalsServiceForUI: GoalsServiceProtocol {
    private var goals: [Goal] = [
        Goal(name: "Money Goal", target: .money(100)),
        Goal(name: "Timeframe Goal", target: .timeframe(days: 0, weeks: 0, months: 2, years: 0)),
        Goal(name: "Error Goal", target: .money(100)),
    ]

    init(goals: [Goal]) {
        self.goals = goals
    }

    init(scrollableGoalCount: Int, claimed: Bool = false) {
        goals = (0..<scrollableGoalCount).map {
            Goal(name: "Test-\($0)", target: .money(100), isClaimed: claimed)
        }
    }

    init(clearGoals: Bool = false) {
        if clearGoals {
            goals.removeAll()
        }
    }

    func saveGoals(_ goals: [Goal]) throws {
        try goals.validateSequences()
        self.goals = goals
    }

    func getAllGoals() -> [Goal] {
        return goals
    }

    func addGoal(_ goal: Goal) throws {
        if goal.name == "Error" {
            throw FakeUIError.goalNotCodable
        }

        if goal.target == .money(-100) {
            throw FakeUIError.negativeValue
        }

        goals.append(goal)
    }

    func removeGoal(_ goal: Goal) throws {
        if goal.name == "Error Goal" {
            throw FakeUIError.goalNotCodable
        }
        goals.removeAll { $0.id == goal.id }
    }

    func removeAllGoals() {
        goals.removeAll()
    }

    func moveGoals(from: IndexSet, to: Int) throws {
        goals.move(fromOffsets: from, toOffset: to)
    }
    
    func updateGoal(goalId: UUID, newGoal: Goal) throws {
        guard goalId == newGoal.id,
              let index = goals.firstIndex(where: { $0.id == goalId }) else {
            throw FakeUIError.goalNotCodable
        }
        goals[index] = newGoal
    }
}

#endif
