//
//  GoalTests.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//

import Foundation
import Testing

@testable import Aite

@Suite
struct GoalTests {
    @Test func estimatePreferencePersistsAndDefaultsOffForExistingGoals() throws {
        let goal = Goal(name: "Trip", target: .money(500), isClaimed: true,
                        showsEstimatedCompletionDate: true)
        let data = try JSONEncoder().encode(goal)
        let saved = try JSONDecoder().decode(Goal.self, from: data)
        #expect(saved == goal)
        var fields = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        fields.removeValue(forKey: "showsEstimatedCompletionDate")
        let existing = try JSONDecoder().decode(Goal.self, from: JSONSerialization.data(withJSONObject: fields))
        #expect(!existing.showsEstimatedCompletionDate)
        #expect(existing.isClaimed)
        #expect(existing.id == goal.id)
    }


    @Test
    func claimAvailabilityTracksSavingsAndClaimState() throws {
        var goal = Goal(name: "Trip", target: .money(100))
        let ready = GoalProgressContext.money(availableSavings: 100)
        #expect(!goal.canClaim(context: .money(availableSavings: 99.99)))
        #expect(goal.canClaim(context: ready))
        #expect(goal.canClaim(context: .money(availableSavings: 101)))
        try goal.claim(context: ready)
        #expect(!goal.canClaim(context: ready))
        goal.undoClaim()
        #expect(goal.canClaim(context: ready))

        let credit = Goal(name: "Credit", target: .money(100), isCredit: true)
        #expect(!credit.canClaim(context: ready))
        let timed = Goal(name: "Time", target: .timeframe(days: 1))
        #expect(!timed.canClaim(context: .timeframe(startDate: .distantPast, currentDate: .now)))
    }

    @Test
    func initializeGoal_whenMoneyType_setsCorrectProperties() throws {
        let targetAmount = 1000.0
        let goal = Goal(name: "Save money", target: .money(targetAmount))

        #expect(goal.name == "Save money")
        if case .money(let amount) = goal.target {
            #expect(amount == targetAmount)
        } else {
            Issue.record("Goals target should be money type")
        }
        #expect(!goal.isClaimed)
    }

    @Test
    func initializeGoal_whenTimeframeType_setsCorrectProperties() throws {
        let goal = Goal(name: "Exercise daily", target: .timeframe(days: 30, weeks: 2))

        #expect(goal.name == "Exercise daily")
        if case .timeframe(let days, let weeks, let months, let years) = goal.target {
            #expect(days == 30)
            #expect(weeks == 2)
            #expect(months == 0)
            #expect(years == 0)
        } else {
            Issue.record("Goal target should be timeframe type")
        }
    }

    @Test
    func compareGoals_whenSameInstance_returnsEqual() throws {
        let goal = Goal(name: "Exercise", target: .timeframe(weeks: 4))
        let sameGoal = goal  // Same instance should be equal

        #expect(goal == sameGoal)
    }

    @Test
    func compareGoals_whenDifferentInstances_returnsNotEqual() throws {
        let goal1 = Goal(name: "Save money", target: .money(1000.0))
        let goal2 = Goal(name: "Save money", target: .money(1000.0))

        // Even with same properties, goals should be different due to unique IDs
        #expect(goal1 != goal2)
    }

    @Test
    func encodeAndDecodeGoal_whenValidGoal_maintainsProperties() throws {
        let goal = Goal(name: "Long term saving", target: .timeframe(months: 6, years: 1))

        // Test encoding and decoding
        let encodedData = try JSONEncoder().encode(goal)
        let decodedGoal = try JSONDecoder().decode(Goal.self, from: encodedData)

        #expect(goal == decodedGoal)
    }

    @Test
    func claimedCreditUsesClaimedStorageKey() throws {
        let goal = Goal(name: "Trip", target: .money(500), isClaimed: true, isCredit: true)
        let data = try JSONEncoder().encode(goal)
        let fields = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(fields["isClaimed"] as? Bool == true)
        #expect(try JSONDecoder().decode(Goal.self, from: data) == goal)
    }

    @Test
    func statusDistinguishesReadyAndClaimedFromCompleted() throws {
        let context = GoalProgressContext.money(availableSavings: 500)
        var goal = Goal(name: "Trip", target: .money(500))
        #expect(goal.status(context: .money(availableSavings: 499)) == .inProgress)
        #expect(goal.status(context: context) == .ready)
        try goal.claim(context: context)
        #expect(goal.status(context: context) == .claimed)
        goal.undoClaim()
        #expect(goal.status(context: context) == .ready)
        let timed = Goal(name: "Time", target: .timeframe(days: 1))
        let dates = GoalProgressContext.timeframe(startDate: .distantPast, currentDate: .now)
        #expect(timed.status(context: dates) == .completed)
    }

    @Test
    func resolvedTarget_whenTimeframeDays_returnsCorrectDate() throws {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!

        let goal = Goal(name: "Complete project", target: .timeframe(days: 10))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: startDate)

        guard let target = goal.resolvedTarget(context: context) else {
            Issue.record("Target should not be nil")
            return
        }

        if case .timeframe(let targetDate) = target {
            let targetDateString = dateFormatter.string(from: targetDate)
            #expect(targetDateString == "2025-01-11")
        } else {
            Issue.record("Target should be timeframe type")
        }
    }

    @Test
    func resolvedTarget_whenTimeframeWeeks_returnsCorrectDate() throws {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!

        let goal = Goal(name: "Complete project", target: .timeframe(weeks: 2))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: startDate)

        guard let target = goal.resolvedTarget(context: context) else {
            Issue.record("Target should not be nil")
            return
        }

        if case .timeframe(let targetDate) = target {
            let targetDateString = dateFormatter.string(from: targetDate)
            #expect(targetDateString == "2025-01-15")  // 2 weeks = 14 days, so Jan 1 + 14 = Jan 15
        } else {
            Issue.record("Target should be timeframe type")
        }
    }

    @Test
    func resolvedTarget_whenTimeframeMonths_returnsCorrectDate() throws {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!

        let goal = Goal(name: "Complete project", target: .timeframe(months: 1))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: startDate)

        guard let target = goal.resolvedTarget(context: context) else {
            Issue.record("Target should not be nil")
            return
        }

        if case .timeframe(let targetDate) = target {
            let targetDateString = dateFormatter.string(from: targetDate)
            #expect(targetDateString == "2025-02-01")
        } else {
            Issue.record("Target should be timeframe type")
        }
    }

    @Test
    func resolvedTarget_whenTimeframeYears_returnsCorrectDate() throws {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!

        let goal = Goal(name: "Complete project", target: .timeframe(years: 1))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: startDate)

        guard let target = goal.resolvedTarget(context: context) else {
            Issue.record("Target should not be nil")
            return
        }

        if case .timeframe(let targetDate) = target {
            let targetDateString = dateFormatter.string(from: targetDate)
            #expect(targetDateString == "2026-01-01")
        } else {
            Issue.record("Target should be timeframe type")
        }
    }

    @Test
    func resolvedTarget_whenTimeframeCombined_returnsCorrectDate() throws {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!

        let goal = Goal(
            name: "Complete project", target: .timeframe(days: 10, weeks: 2, months: 1, years: 1))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: startDate)

        guard let target = goal.resolvedTarget(context: context) else {
            Issue.record("Target should not be nil")
            return
        }

        if case .timeframe(let targetDate) = target {
            let targetDateString = dateFormatter.string(from: targetDate)
            // 1 year + 1 month + 2 weeks + 10 days = 2026-02-25
            #expect(targetDateString == "2026-02-25")
        } else {
            Issue.record("Target should be timeframe type")
        }
    }

    @Test
    func resolvedTarget_whenMoneyType_returnsCorrectAmount() throws {
        let targetAmount = 5000.0
        let goal = Goal(name: "Save money", target: .money(targetAmount))
        let context = GoalProgressContext.money(availableSavings: 1000.0)

        guard let target = goal.resolvedTarget(context: context) else {
            Issue.record("Target should not be nil")
            return
        }

        if case .money(let amount) = target {
            #expect(amount == targetAmount)
        } else {
            Issue.record("Target should be money type")
        }
    }

    @Test
    func resolvedTarget_whenTypeMismatch_returnsNil() throws {
        let goal = Goal(name: "Save money", target: .money(1000.0))
        let context = GoalProgressContext.timeframe(startDate: Date(), currentDate: Date())

        let target = goal.resolvedTarget(context: context)
        #expect(target == nil)
    }

    @Test
    func progress_whenTimeframeHalfway_returnsCorrectPercentage() throws {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!
        let middleDate = dateFormatter.date(from: "2025-01-06")!

        let goal = Goal(name: "Complete project", target: .timeframe(days: 10))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: middleDate)

        guard let progress = goal.progress(context: context) else {
            Issue.record("Progress should not be nil")
            return
        }

        // With 5 days passed out of 10, progress should be 50%
        #expect(progress >= 0.49 && progress <= 0.51)
    }

    @Test
    func progress_whenMoneyHalfway_returnsCorrectPercentage() throws {
        let goal = Goal(name: "Save money", target: .money(1000.0))
        let context = GoalProgressContext.money(availableSavings: 500.0)

        guard let progress = goal.progress(context: context) else {
            Issue.record("Progress should not be nil")
            return
        }

        #expect(progress == 0.5)
    }

    @Test
    func progress_whenTypeMismatch_returnsNil() throws {
        let goal = Goal(name: "Save money", target: .money(1000.0))
        let context = GoalProgressContext.timeframe(startDate: Date(), currentDate: Date())

        let progress = goal.progress(context: context)
        #expect(progress == nil)
    }

    @Test
    func progress_whenTimeframeExceeded_returnsMaxProgress() throws {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!
        let overDate = dateFormatter.date(from: "2025-01-15")!  // 15 days

        let goal = Goal(name: "Complete project", target: .timeframe(days: 10))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: overDate)

        guard let progress = goal.progress(context: context) else {
            Issue.record("Progress should not be nil")
            return
        }

        // Even though we've gone past the target date, progress should be capped at 100%
        #expect(progress == 1.0)
    }

    @Test
    func progress_whenMoneyExceeded_returnsMaxProgress() throws {
        let goal = Goal(name: "Save money", target: .money(1000.0))
        let context = GoalProgressContext.money(availableSavings: 1500.0)  // Exceeded target by 500

        guard let progress = goal.progress(context: context) else {
            Issue.record("Progress should not be nil")
            return
        }

        // Even though we've exceeded the target amount, progress should be capped at 100%
        #expect(progress == 1.0)
    }

    @Test
    func progress_whenTimeframeBeforeStart_returnsZeroProgress() throws {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!
        let beforeDate = dateFormatter.date(from: "2024-12-25")!  // Before start date

        let goal = Goal(name: "Complete project", target: .timeframe(days: 10))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: beforeDate)

        guard let progress = goal.progress(context: context) else {
            Issue.record("Progress should not be nil")
            return
        }

        // When current date is before start date, progress should be 0%
        #expect(progress == 0.0)
    }

    @Test
    func progress_whenMoneyNegative_returnsZeroProgress() throws {
        let goal = Goal(name: "Save money", target: .money(1000.0))
        let context = GoalProgressContext.money(availableSavings: -500.0)  // Negative amount

        guard let progress = goal.progress(context: context) else {
            Issue.record("Progress should not be nil")
            return
        }

        // When current amount is negative, progress should be 0%
        #expect(progress == 0.0)
    }
    
    @Test
    func claim_whenReady_marksGoalClaimed() {
        var goal = Goal(name: "Save money", target: .money(1000.0))
        let context = GoalProgressContext.money(availableSavings: 1000.0)
        
        try! goal.claim(context: context)
        
        #expect(goal.isClaimed)
    }
    
    @Test
    func undoClaim_whenClaimed_clearsClaim() {
        var goal = Goal(name: "Save money", target: .money(1000.0))
        let context = GoalProgressContext.money(availableSavings: 1000.0)
        
        try! goal.claim(context: context)
        
        #expect(goal.isClaimed)

        goal.undoClaim()

        #expect(!goal.isClaimed)
    }

    @Test
    func claim_whenInProgress_throws() {
        var goal = Goal(name: "Save money", target: .money(1000.0))
        let context = GoalProgressContext.money(availableSavings: 500.0)
        
        #expect(throws: GoalClaimError.targetNotReached) {
            try goal.claim(context: context)
        }
    }
    
    @Test
    func claim_whenTimeframeGoal_throws() {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startDate = dateFormatter.date(from: "2025-01-01")!
        let beforeDate = dateFormatter.date(from: "2024-12-25")!  // Before start date

        var goal = Goal(name: "Complete project", target: .timeframe(days: 10))
        let context = GoalProgressContext.timeframe(startDate: startDate, currentDate: beforeDate)
        
        #expect(throws: GoalClaimError.incorrectTarget) {
            try goal.claim(context: context)
        }
    }

    @Test
    func creditProgressIncludesItsOwnDeduction() {
        var goal = Goal(name: "Trip", target: .money(500), isCredit: true)
        #expect(goal.progress(context: .money(availableSavings: -600)) == 0)
        #expect(goal.progress(context: .money(availableSavings: -100)) == 0.8)
        let early = goal.autoClaimIfCovered(availableSavings: -0.01)
        #expect(!early)
        let covered = goal.autoClaimIfCovered(availableSavings: 0)
        #expect(covered)
        #expect(goal.progress(context: .money(availableSavings: -100)) == 1)
        let duplicate = goal.autoClaimIfCovered(availableSavings: 50)
        #expect(!duplicate)
    }

    @Test
    func creditGoalCannotBeClaimedManually() {
        var goal = Goal(name: "Credit", target: .money(100), isCredit: true)
        #expect(throws: GoalClaimError.automaticClaimOnly) {
            try goal.claim(context: .money(availableSavings: 100))
        }
        #expect(goal.isCredit)
        #expect(!goal.isClaimed)
    }
}
