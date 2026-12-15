//
//  Goal.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//

import Foundation

enum GoalConstruction: Codable, Equatable {
    case timeframe(days: Int = 0, weeks: Int = 0, months: Int = 0, years: Int = 0)
    case money(Double)
}

enum GoalTarget {
    case timeframe(Date)
    case money(Double)
}

enum GoalReference {
    case timeframe(from: Date, to: Date)
    case money(from: Double)
}

enum UnredeemableGoalError: Error, LocalizedError {
    case incorrectTarget
    case incompleteGoal
    case aGoalIsBorrowed
    
    var errorDescription: String? {
        switch self {
        case .incorrectTarget:
            return String(localized: "Can't redeem goal on incorrect target")
        case .incompleteGoal:
            return String(localized: "Can't redeem incomplete goal")
        case .aGoalIsBorrowed:
            return String(localized: "Can't redeem a goal while another is borrowed")
        }
    }
}

enum BorrowingError: Error, LocalizedError {
    case incorrectTarget
    case alreadyBorrowed
    case redeemedGoal

    var errorDescription: String? {
        switch self {
        case .incorrectTarget:
            return String(localized: "Can't borrow from a non-money goal")
        case .alreadyBorrowed:
            return String(localized: "This goal has already been borrowed from")
        case .redeemedGoal:
            return String(localized: "Can't borrow from a redeemed goal")
        }
    }
}

struct Goal: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let construction: GoalConstruction
    private(set) var isRedeemed: Bool = false
    private(set) var isBorrowed: Bool = false

    init(name: String, target: GoalConstruction) {
        self.id = UUID()
        self.name = name
        self.construction = target
    }

    func getTarget(reference: GoalReference) -> GoalTarget? {
        switch (construction, reference) {
        case (.timeframe(let days, let weeks, let months, let years), .timeframe(let from, _)):
            var dateComponents = DateComponents()
            dateComponents.day = days
            dateComponents.weekOfMonth = weeks
            dateComponents.month = months
            dateComponents.year = years

            let calendar = Calendar.current
            if let targetDate = calendar.date(byAdding: dateComponents, to: from) {
                return .timeframe(targetDate)
            }
            return nil
        case (.money(let goal), .money):
            return .money(goal)
        default:
            return nil
        }
    }

    func getProgress(reference: GoalReference) -> Double? {
        switch (construction, reference) {
        case (.timeframe, .timeframe(let from, let to)):
            guard let target = getTarget(reference: reference) else { return nil }

            if case .timeframe(let targetDate) = target {
                let totalTimeInterval = targetDate.timeIntervalSince(from)
                let currentTimeInterval = to.timeIntervalSince(from)

                return min(1.0, max(0.0, (currentTimeInterval / totalTimeInterval)))
            }
            return nil
        case (.money(let goal), .money(let current)):
            if (isRedeemed) {
                return 1.0
            }
            return min(1.0, max(0.0, (current / goal)))
        default:
            return nil
        }
    }
    
    mutating func updateRedeemed(reference: GoalReference, redeem: Bool) throws {
        guard case .money = construction else {
            throw UnredeemableGoalError.incorrectTarget
        }
        
        if (!redeem) {
            self.isRedeemed = redeem
            return
        }
        
        guard let progress = getProgress(reference: reference), progress == 1.0 else {
            throw UnredeemableGoalError.incompleteGoal
        }
        
        self.isRedeemed = redeem
    }

    mutating func updateBorrowed(borrow: Bool) throws {
        guard case .money = construction else {
            throw BorrowingError.incorrectTarget
        }

        if !borrow {
            self.isBorrowed = false
            return
        }

        guard !isBorrowed else {
            throw BorrowingError.alreadyBorrowed
        }

        guard !isRedeemed else {
            throw BorrowingError.redeemedGoal
        }

        self.isBorrowed = true
    }
}
