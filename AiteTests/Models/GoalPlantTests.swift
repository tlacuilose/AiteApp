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

struct GoalRowModelTests {
    @Test func targetDurationDeterminesMatureSize() {
        let cases: [(GoalTarget, GrowthForm)] = [
            (.timeframe(days: 1), .groundcover), (.timeframe(days: 3), .groundcover),
            (.timeframe(days: 4), .perennial), (.timeframe(days: 13), .perennial),
            (.timeframe(weeks: 2), .shrub), (.timeframe(days: 59), .shrub),
            (.timeframe(days: 60), .understory), (.timeframe(days: 179), .understory),
            (.timeframe(months: 6), .canopy), (.timeframe(years: 1), .canopy),
            (.money(100), .groundcover), (.money(500), .perennial),
            (.money(3044), .shrub), (.money(6088), .understory), (.money(20000), .canopy)
        ]
        for (target, expected) in cases {
            #expect(GrowthForm(durationInDays: GoalRowModel.durationInDays(for: target, monthlySavings: 3044)) == expected)
        }
        #expect(GoalRowModel.durationInDays(for: .money(100), monthlySavings: 0) == 0)
    }

    @Test func completedDayReplacesSavedTreeInBothViews() throws {
        let goal = Goal(name: "One day", target: .timeframe(days: 1))
        let now = Date()
        let row = GoalRowModel(goal: goal, availableSavings: 0,
                            startDate: now.addingTimeInterval(-172800), now: now)
        let old = GardenCollection([.init(id: goal.id, growth: 1, planted: true)])
        let original = try #require(old.specimen(for: goal.id))
        let updated = GardenCollection([row.gardenEntry], snapshot: old.snapshot)
        let plant = try #require(updated.specimen(for: goal.id))
        #expect(plant.species.form == .groundcover)
        #expect(plant.species.habitat == original.species.habitat)
        #expect(plant.id == original.id)
        #expect(plant.growth == 1)
        #expect(updated.garden.plants == [plant])
    }

    @MainActor
    @Test func savedPlantingOrderSurvivesReorderingAndEarlierClaims() throws {
        let goals = (0..<3).map { Goal(name: String($0), target: .money(1), isClaimed: true) }
        let entries = goals.map {
            GoalRowModel(goal: $0, availableSavings: 1, startDate: nil, now: Date()).gardenEntry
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
        let first = GoalRowModel(goal: goal, availableSavings: 125, startDate: nil, now: Date())
        let edited = Goal(id: goal.id, name: "Vacation", target: .money(250))
        let second = GoalRowModel(goal: edited, availableSavings: 125, startDate: nil, now: Date())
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
        #expect(GoalRowModel(goal: credit, availableSavings: -100, startDate: nil, now: Date()).progress == 0.8)
        #expect(GoalRowModel(goal: claimed, availableSavings: 0, startDate: nil, now: Date()).progress == 1)
    }

    @Test func readyMoneyRequiresClaimAndUndoRemovesPlant() throws {
        var goal = Goal(name: "Trip", target: .money(500))
        func item() -> GoalRowModel {
            GoalRowModel(goal: goal, availableSavings: 500, startDate: nil, now: Date())
        }
        #expect(!item().isAchieved)
        try goal.claim(context: .money(availableSavings: 500))
        #expect(item().isAchieved)
        goal.undoClaim()
        #expect(!item().isAchieved)
    }

    @Test func creditEntersGardenOnlyAfterAutoClaim() {
        var goal = Goal(name: "Trip", target: .money(500), isCredit: true)
        #expect(!GoalRowModel(goal: goal, availableSavings: -1, startDate: nil, now: Date()).isAchieved)
        let autoClaimed = goal.autoClaimIfCovered(availableSavings: 0)
        #expect(autoClaimed)
        #expect(GoalRowModel(goal: goal, availableSavings: 0, startDate: nil, now: Date()).isAchieved)
    }

    @Test func creditPlacementTracksGardenAcrossSnapshots() {
        var goal = Goal(name: "Trip", target: .money(500), isCredit: true)
        var snapshot: Data?
        func checkPlacement(_ expected: Bool, balance: Double) {
            let row = GoalRowModel(goal: goal, availableSavings: balance, startDate: nil, now: Date())
            let collection = GardenCollection([row.gardenEntry], snapshot: snapshot)
            snapshot = collection.snapshot
            #expect(collection.garden.developmentPoints == (expected ? 1 : 0))
            #expect(row.isAchieved == expected)
            #expect(collection.garden.plants.count == (expected ? 1 : 0))
        }
        checkPlacement(false, balance: -1)
        _ = goal.autoClaimIfCovered(availableSavings: 0)
        checkPlacement(true, balance: 0)
        checkPlacement(true, balance: -1)
        goal.undoClaim()
        checkPlacement(false, balance: 500)
    }

    @Test func timeframeEntersGardenAtDeadline() throws {
        let goal = Goal(name: "Wait", target: .timeframe(days: 1))
        let start = Date()
        let deadline = try #require(Calendar.current.date(byAdding: .day, value: 1, to: start))
        let before = GoalRowModel(goal: goal, availableSavings: 0, startDate: start,
                               now: deadline.addingTimeInterval(-1))
        #expect(!before.isAchieved)
        #expect(before.pendingCompletion == deadline)
        let finished = GoalRowModel(goal: goal, availableSavings: 0, startDate: start, now: deadline)
        #expect(finished.isAchieved)
        #expect(finished.pendingCompletion == nil)
        let completed = GardenCollection([finished.gardenEntry])
        #expect(completed.garden.developmentPoints == 1)
        let pending = GardenCollection([before.gardenEntry], snapshot: completed.snapshot)
        #expect(pending.garden.developmentPoints == 0)
        #expect(!GoalRowModel(goal: goal, availableSavings: 0, startDate: nil, now: deadline).isAchieved)
    }

    @Test func timeframeNeedsStartDate() {
        let goal = Goal(name: "Wait", target: .timeframe(days: 1))
        let now = Date()
        #expect(GoalRowModel(goal: goal, availableSavings: 0, startDate: nil, now: now).progress == 0)
        let start = now.addingTimeInterval(-48 * 3600)
        #expect(GoalRowModel(goal: goal, availableSavings: 0, startDate: start, now: now).progress == 1)
    }
}
