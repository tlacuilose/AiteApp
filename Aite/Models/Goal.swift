//
//  Goal.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//

import Foundation

enum GoalTarget: Codable, Equatable {
    case timeframe(days: Int = 0, weeks: Int = 0, months: Int = 0, years: Int = 0)
    case money(Double)
}

enum ResolvedGoalTarget {
    case timeframe(Date)
    case money(Double)
}

enum GoalProgressContext {
    case timeframe(startDate: Date, currentDate: Date)
    case money(availableSavings: Double)
}

enum UnredeemableGoalError: Error, LocalizedError {
    case incorrectTarget
    case incompleteGoal
    case creditGoal
    
    var errorDescription: String? {
        switch self {
        case .incorrectTarget:
            return String(localized: "Only money goals can be claimed")
        case .incompleteGoal:
            return String(localized: "Finish this goal before claiming it")
        case .creditGoal:
            return String(localized: "Credit goals cannot be claimed")
        }
    }
}

struct Goal: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let target: GoalTarget
    private(set) var isRedeemed: Bool
    private(set) var isCredit: Bool

    init(
        id: UUID = UUID(), name: String, target: GoalTarget,
        isRedeemed: Bool = false, isCredit: Bool = false
    ) {
        self.id = id
        self.name = name
        self.target = target
        self.isRedeemed = isRedeemed
        self.isCredit = isCredit
    }

    func resolvedTarget(context: GoalProgressContext) -> ResolvedGoalTarget? {
        switch (target, context) {
        case (.timeframe(let days, let weeks, let months, let years), .timeframe(let startDate, _)):
            var dateComponents = DateComponents()
            dateComponents.day = days
            dateComponents.weekOfMonth = weeks
            dateComponents.month = months
            dateComponents.year = years

            let calendar = Calendar.current
            if let targetDate = calendar.date(byAdding: dateComponents, to: startDate) {
                return .timeframe(targetDate)
            }
            return nil
        case (.money(let amount), .money):
            return .money(amount)
        default:
            return nil
        }
    }

    func progress(context: GoalProgressContext) -> Double? {
        switch (target, context) {
        case (.timeframe, .timeframe(let startDate, let currentDate)):
            guard let target = resolvedTarget(context: context) else { return nil }

            if case .timeframe(let targetDate) = target {
                let totalTimeInterval = targetDate.timeIntervalSince(startDate)
                let currentTimeInterval = currentDate.timeIntervalSince(startDate)
                guard totalTimeInterval > 0 else { return nil }
                return min(1.0, max(0.0, (currentTimeInterval / totalTimeInterval)))
            }
            return nil
        case (.money(let amount), .money(let availableSavings)):
            if isRedeemed {
                return 1.0
            }
            guard amount > 0 else { return nil }
            // Credit has already been deducted from the balance.
            let funded = isCredit ? availableSavings + amount : availableSavings
            return min(1.0, max(0.0, funded / amount))
        default:
            return nil
        }
    }
    
    func canClaim(context: GoalProgressContext) -> Bool {
        guard case .money = target, !isCredit, !isRedeemed else { return false }
        return progress(context: context) == 1
    }

    mutating func autoClaimIfCovered(availableSavings: Double) -> Bool {
        guard case .money(let amount) = target, amount > 0, isCredit, !isRedeemed,
              availableSavings >= 0 else { return false }
        isRedeemed = true
        return true
    }

    mutating func updateRedeemed(context: GoalProgressContext, redeem: Bool) throws {
        guard case .money = target else {
            throw UnredeemableGoalError.incorrectTarget
        }
        
        if !redeem {
            if isRedeemed { isCredit = false }
            isRedeemed = false
            return
        }

        guard !isCredit else { throw UnredeemableGoalError.creditGoal }
        
        guard let progress = progress(context: context), progress == 1.0 else {
            throw UnredeemableGoalError.incompleteGoal
        }
        
        isRedeemed = true
    }

}
