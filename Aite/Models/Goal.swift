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
            return String(localized: "Can't redeem goal on incorrect target")
        case .incompleteGoal:
            return String(localized: "Can't redeem incomplete goal")
        case .creditGoal:
            return String(localized: "Credit goals cannot be redeemed")
        }
    }
}

struct Goal: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let target: GoalTarget
    private(set) var isRedeemed: Bool
    let isCredit: Bool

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
            return min(1.0, max(0.0, availableSavings / amount))
        default:
            return nil
        }
    }
    
    mutating func updateRedeemed(context: GoalProgressContext, redeem: Bool) throws {
        guard case .money = target else {
            throw UnredeemableGoalError.incorrectTarget
        }
        
        if !redeem {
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
