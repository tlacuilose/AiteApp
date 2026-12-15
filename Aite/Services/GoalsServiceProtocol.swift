//
//  GoalsServiceProtocol.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//

import Foundation

protocol GoalsServiceProtocol {
    func getAllGoals() -> [Goal]
    func addGoal(_ goal: Goal) throws
    func removeGoal(_ goal: Goal) throws
    func removeAllGoals()
    func moveGoals(from: IndexSet, to: Int) throws
    func updateGoal(goalId: UUID, newGoal: Goal) throws
}
