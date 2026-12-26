//
//  GoalPlantTests.swift
//  Aite
//
//  Created by Jose Tlacuilo on 16/12/26.
//

import Foundation
import Testing
@testable import Aite

struct GoalPlantTests {
    @MainActor
    @Test func savedPlantingOrderSurvivesReorderingAndEarlierClaims() throws {
        let plants = (0..<3).map { index in
            GoalPlant(goal: Goal(name: String(index), target: .money(1), isClaimed: true),
                      availableSavings: 1, startDate: nil, now: Date()).plant
        }
        let saved = try JSONEncoder().encode([plants[2].id, plants[1].id])
        let restored = GoalGarden.garden(for: plants, order: saved)
        #expect(restored.plants == [plants[2], plants[1], plants[0]])
        let updated = try JSONEncoder().encode(restored.plants.map(\.id))
        #expect(GoalGarden.garden(for: Array(plants.reversed()), order: updated) == restored)
    }

    @Test func growthTracksFundingWithoutChangingSpecies() {
        let goal = Goal(name: "Trip", target: .money(500))
        let first = GoalPlant(goal: goal, availableSavings: 125, startDate: nil, now: Date())
        let edited = Goal(id: goal.id, name: "Vacation", target: .money(250))
        let second = GoalPlant(goal: edited, availableSavings: 125, startDate: nil, now: Date())
        #expect(first.plant.growth == 0.25)
        #expect(second.plant.growth == 0.5)
        #expect(first.plant.species == second.plant.species)
        #expect(first.plant.id == second.plant.id)
    }

    @Test func creditAndClaimedGrowth() {
        let credit = Goal(name: "Trip", target: .money(500), isCredit: true)
        let claimed = Goal(name: "Trip", target: .money(500), isClaimed: true)
        #expect(GoalPlant(goal: credit, availableSavings: -100, startDate: nil, now: Date()).plant.growth == 0.8)
        #expect(GoalPlant(goal: claimed, availableSavings: 0, startDate: nil, now: Date()).plant.growth == 1)
    }

    @Test func readyMoneyRequiresClaimAndUndoRemovesPlant() throws {
        var goal = Goal(name: "Trip", target: .money(500))
        func item() -> GoalPlant {
            GoalPlant(goal: goal, availableSavings: 500, startDate: nil, now: Date())
        }
        #expect(!item().belongsInGarden)
        try goal.claim(context: .money(availableSavings: 500))
        #expect(item().belongsInGarden)
        goal.undoClaim()
        #expect(!item().belongsInGarden)
    }

    @Test func creditEntersGardenOnlyAfterAutoClaim() {
        var goal = Goal(name: "Trip", target: .money(500), isCredit: true)
        #expect(!GoalPlant(goal: goal, availableSavings: -1, startDate: nil, now: Date()).belongsInGarden)
        let autoClaimed = goal.autoClaimIfCovered(availableSavings: 0)
        #expect(autoClaimed)
        #expect(GoalPlant(goal: goal, availableSavings: 0, startDate: nil, now: Date()).belongsInGarden)
    }

    @Test func timeframeEntersGardenAtDeadline() throws {
        let goal = Goal(name: "Wait", target: .timeframe(days: 1))
        let start = Date()
        let deadline = try #require(Calendar.current.date(byAdding: .day, value: 1, to: start))
        let before = GoalPlant(goal: goal, availableSavings: 0, startDate: start,
                               now: deadline.addingTimeInterval(-1))
        #expect(!before.belongsInGarden)
        #expect(before.pendingCompletion == deadline)
        let finished = GoalPlant(goal: goal, availableSavings: 0, startDate: start, now: deadline)
        #expect(finished.belongsInGarden)
        #expect(finished.pendingCompletion == nil)
        #expect(!GoalPlant(goal: goal, availableSavings: 0, startDate: nil, now: deadline).belongsInGarden)
    }

    @Test func timeframeNeedsStartDate() {
        let goal = Goal(name: "Wait", target: .timeframe(days: 1))
        let now = Date()
        #expect(GoalPlant(goal: goal, availableSavings: 0, startDate: nil, now: now).plant.growth == 0)
        let start = now.addingTimeInterval(-48 * 3600)
        #expect(GoalPlant(goal: goal, availableSavings: 0, startDate: start, now: now).plant.growth == 1)
    }
}
