//
//  GoalPlantTests.swift
//  Aite
//
//  Created by Jose Tlacuilo on 16/12/26.
//

import CanopyKit
import Foundation
import Testing
@testable import Aite

struct GoalPlantTests {
    @MainActor
    @Test func savedPlantingOrderSurvivesReorderingAndEarlierClaims() throws {
        let goals = (0..<3).map { Goal(name: String($0), target: .money(1), isClaimed: true) }
        let entries = goals.map {
            GoalPlant(goal: $0, availableSavings: 1, startDate: nil, now: Date()).gardenEntry
        }
        let old = GardenCollection(Array(entries.reversed().prefix(2)), legacyOrder: Data())
        let saved = try JSONEncoder().encode(old.garden.plants.map(\.id))
        let restored = GardenCollection(entries, legacyOrder: saved)
        #expect(restored.garden.plants == goals.reversed().compactMap { restored.specimen(for: $0.id) })
        let updated = GardenCollection(entries.reversed(), snapshot: restored.snapshot)
        #expect(updated.garden == restored.garden)
    }

    @Test func growthTracksFundingWithoutChangingSpecies() {
        let goal = Goal(name: "Trip", target: .money(500))
        let first = GoalPlant(goal: goal, availableSavings: 125, startDate: nil, now: Date())
        let edited = Goal(id: goal.id, name: "Vacation", target: .money(250))
        let second = GoalPlant(goal: edited, availableSavings: 125, startDate: nil, now: Date())
        #expect(first.progress == 0.25)
        #expect(second.progress == 0.5)
        let before = GardenCollection([first.gardenEntry], legacyOrder: Data())
        let after = GardenCollection([second.gardenEntry], snapshot: before.snapshot)
        let original = before.specimen(for: goal.id)
        #expect(original != nil)
        #expect(original?.species == after.specimen(for: edited.id)?.species)
        #expect(original?.id == after.specimen(for: edited.id)?.id)
        #expect(after.specimen(for: edited.id)?.growth == 0.5)
        #expect(after.garden.plants.isEmpty)
    }

    @Test func creditAndClaimedGrowth() {
        let credit = Goal(name: "Trip", target: .money(500), isCredit: true)
        let claimed = Goal(name: "Trip", target: .money(500), isClaimed: true)
        #expect(GoalPlant(goal: credit, availableSavings: -100, startDate: nil, now: Date()).progress == 0.8)
        #expect(GoalPlant(goal: claimed, availableSavings: 0, startDate: nil, now: Date()).progress == 1)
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
        #expect(GoalPlant(goal: goal, availableSavings: 0, startDate: nil, now: now).progress == 0)
        let start = now.addingTimeInterval(-48 * 3600)
        #expect(GoalPlant(goal: goal, availableSavings: 0, startDate: start, now: now).progress == 1)
    }
}
