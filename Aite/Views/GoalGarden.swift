//
//  GoalGarden.swift
//  Aite
//
//  Created by Jose Tlacuilo on 16/12/26.
//

import CanopyKit
import SwiftUI

struct GoalPlant: Identifiable {
    let goal: Goal
    let context: GoalProgressContext?
    let progress: Double
    let estimatedCompletionDate: Date?
    let waitingFor: String?
    var id: UUID { goal.id }

    var belongsInGarden: Bool {
        guard let context else { return false }
        switch goal.status(context: context) {
        case .claimed, .completed: return true
        case .inProgress, .ready, .waiting: return false
        }
    }

    var pendingCompletion: Date? {
        if let estimatedCompletionDate { return estimatedCompletionDate }
        guard let context, case .timeframe(_, let now) = context,
              case .timeframe(let date) = goal.resolvedTarget(context: context),
              date > now else { return nil }
        return date
    }

    static func rows(_ goals: [Goal], savings: SavingsViewModel, now: Date) -> [GoalPlant] {
        var reserved = 0.0
        var previous: Goal?
        return goals.map { goal in
            if goal.follows == nil { reserved = 0 }
            let waiting = goal.follows != nil && previous?.isClaimed == false
            let row = GoalPlant(
                goal: goal, availableSavings: savings.availableSavings - reserved,
                startDate: savings.savingsStartDate, now: now,
                estimatedCompletionDate: savings.estimatedCompletionDate(for: goal, reserved: reserved),
                waitingFor: waiting ? previous?.name : nil
            )
            // Credit and claimed goals have already reduced Available Savings.
            if case .money(let amount) = goal.target, !goal.isClaimed, !goal.isCredit {
                reserved += amount
            }
            previous = goal
            return row
        }
    }

    init(goal: Goal, availableSavings: Double, startDate: Date?, now: Date,
         estimatedCompletionDate: Date? = nil, waitingFor: String? = nil) {
        self.waitingFor = waitingFor
        self.estimatedCompletionDate = estimatedCompletionDate
        self.goal = goal
        let context: GoalProgressContext? = switch goal.target {
        case .money: .money(availableSavings: availableSavings, waiting: waitingFor != nil)
        case .timeframe: startDate.map { .timeframe(startDate: $0, currentDate: now) }
        }
        self.context = context

        progress = context.flatMap { goal.progress(context: $0) } ?? 0
    }

    var gardenEntry: GardenCollection.Entry {
        .init(id: id, growth: progress, planted: belongsInGarden)
    }
}

extension EnvironmentValues {
    @Entry var goalGarden = GardenCollection([])
}

struct GoalGarden: View {
    @Environment(\.goalGarden) private var collection

    var body: some View {
        GardenPager(collection.garden, pageLabel: Text("Garden"))
            .overlay { GardenBlend() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("goalGarden")
    }
}
