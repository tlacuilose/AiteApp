//
//  GoalsService.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//

import Foundation

enum GoalsServiceError: Error, LocalizedError {
    case negativeValue
    case inconsistentUpdate
    case invalidCreditTarget

    var errorDescription: String? {
        switch self {
        case .negativeValue:
            return String(localized: "The amount cannot be negative")
        case .inconsistentUpdate:
            return String(localized: "The update is inconsistent")
        case .invalidCreditTarget:
            return String(localized: "Credit is only available for money goals")
        }
    }
}

enum GoalCodingError: Error, LocalizedError {
    case goalNotCodable

    var errorDescription: String? {
        switch self {
        case .goalNotCodable:
            return String(localized: "The goal is not codable")
        }
    }
}

class GoalsService: GoalsServiceProtocol {
    static let shared = GoalsService()

    private let defaults: UserDefaults

    enum DefaultsKeys {
        static let goals = "goals"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func getAllGoals() -> [Goal] {
        guard let data = defaults.data(forKey: DefaultsKeys.goals),
            let goals = try? JSONDecoder().decode([Goal].self, from: data)
        else {
            return []
        }
        return goals
    }

    func addGoal(_ goal: Goal) throws {
        let goals = getAllGoals()
        guard !goals.contains(where: { $0.id == goal.id }) else { throw GoalsServiceError.inconsistentUpdate }
        try saveGoals(goals.editing(goal))
    }

    func removeGoal(_ goal: Goal) throws {
        var goals = getAllGoals()
        guard let index = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        goals.detach(at: index)
        try saveGoals(goals)
    }

    func removeAllGoals() {
        defaults.removeObject(forKey: DefaultsKeys.goals)
    }

    func moveGoals(from: IndexSet, to: Int) throws {
        var goals = getAllGoals()
        goals.move(fromOffsets: from, toOffset: to)

        try saveGoals(goals)
    }
    
    func updateGoal(goalId: UUID, newGoal: Goal) throws {
        guard goalId == newGoal.id else {
            throw GoalsServiceError.inconsistentUpdate
        }
        
        let goals = getAllGoals()
        guard goals.contains(where: { $0.id == goalId }) else {
            throw GoalsServiceError.inconsistentUpdate
        }
        try saveGoals(goals.editing(newGoal))
    }

    func saveGoals(_ goals: [Goal]) throws {
        try goals.validateSequences()
        try goals.forEach(validateGoal)
        do {
            let encoded = try JSONEncoder().encode(goals)
            defaults.set(encoded, forKey: DefaultsKeys.goals)
        } catch {
            throw GoalCodingError.goalNotCodable
        }
    }
    
    private func validateGoal(_ goal: Goal) throws {
        switch goal.target {
        case .money(let amount):
            if !amount.isFinite || amount < 0 {
                throw GoalsServiceError.negativeValue
            }
        case .timeframe(let days, let weeks, let months, let years):
            if goal.isCredit { throw GoalsServiceError.invalidCreditTarget }
            if days < 0 || weeks < 0 || months < 0 || years < 0 {
                throw GoalsServiceError.negativeValue
            }
        }
    }
}
