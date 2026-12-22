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
    let plant: Plant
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

        // Use a stable seed so edits, reordering and relaunches preserve each specimen.
        let seed = goal.id.uuidString.utf8.reduce(UInt64(0)) { ($0 &* 31) &+ UInt64($1) }
        let species = Species.allCases
        plant = Plant(
            id: seed, species: species[Int(seed % UInt64(species.count))],
            growth: context.flatMap { goal.progress(context: $0) } ?? 0
        )
    }
}

struct GoalGarden: View {
    private let garden: Garden

    init(_ goals: [GoalPlant]) {
        var garden = Garden(seed: 42)
        for goal in goals where goal.belongsInGarden {
            garden.plant(goal.plant)
        }
        self.garden = garden
    }

    var body: some View {
        if garden.plotCount == 1 {
            plot(0)
        } else {
            TabView {
                ForEach(0..<garden.plotCount, id: \.self) { index in
                    plot(index)
                }
            }
            .tabViewStyle(.page)
            .indexViewStyle(.page(backgroundDisplayMode: .always))
        }
    }

    private func plot(_ index: Int) -> some View {
        GardenView(garden, plot: index)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Garden")
            .accessibilityIdentifier("goalGarden")
    }
}
