//
//  Goal.swift
//  Aite
//
//  Created by Jose Tlacuilo on 23/03/25.
//

import Foundation

enum GoalTarget: Codable, Equatable {
    static let timeframeComponentRange = 0...9000

    case timeframe(days: Int = 0, weeks: Int = 0, months: Int = 0, years: Int = 0)
    case money(Double)

    // Keep the selected units intact for both display and calendar arithmetic.
    var timeframeComponents: DateComponents? {
        guard case .timeframe(let days, let weeks, let months, let years) = self else { return nil }
        return DateComponents(year: years, month: months, day: days, weekOfMonth: weeks)
    }
}

enum ResolvedGoalTarget {
    case timeframe(Date)
    case money(Double)
}

enum GoalProgressContext {
    case timeframe(startDate: Date, currentDate: Date)
    case money(availableSavings: Double, waiting: Bool = false)
}

enum GoalStatus {
    case inProgress
    case waiting
    case ready
    case claimed
    case completed
}

enum GoalClaimError: Error, LocalizedError {
    case incorrectTarget
    case targetNotReached
    case automaticClaimOnly
    
    var errorDescription: String? {
        switch self {
        case .incorrectTarget:
            return String(localized: "Only goals with an amount can receive an allocation")
        case .targetNotReached:
            return String(localized: "Reach the goal amount before allocating it")
        case .automaticClaimOnly:
            return String(localized: "Reserved amounts are allocated automatically")
        }
    }
}

struct Goal: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let target: GoalTarget
    private(set) var isClaimed: Bool
    private(set) var isCredit: Bool
    let showsEstimatedCompletionDate: Bool
    var follows: UUID?

    init(
        id: UUID = UUID(), name: String, target: GoalTarget,
        isClaimed: Bool = false, isCredit: Bool = false,
        showsEstimatedCompletionDate: Bool = true, follows: UUID? = nil
    ) {
        self.follows = follows
        self.id = id
        self.name = name
        self.target = target
        self.isClaimed = isClaimed
        self.isCredit = isCredit
        self.showsEstimatedCompletionDate = showsEstimatedCompletionDate
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try values.decode(UUID.self, forKey: .id),
            name: try values.decode(String.self, forKey: .name),
            target: try values.decode(GoalTarget.self, forKey: .target),
            isClaimed: try values.decode(Bool.self, forKey: .isClaimed),
            isCredit: try values.decode(Bool.self, forKey: .isCredit),
            showsEstimatedCompletionDate: try values.decodeIfPresent(
                Bool.self, forKey: .showsEstimatedCompletionDate) ?? false,
            follows: try values.decodeIfPresent(UUID.self, forKey: .follows)
        )
    }

    func resolvedTarget(context: GoalProgressContext) -> ResolvedGoalTarget? {
        switch (target, context) {
        case (.timeframe, .timeframe(let startDate, _)):
            if let components = target.timeframeComponents,
               let targetDate = Calendar.current.date(byAdding: components, to: startDate) {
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
        case (.money(let amount), .money(let availableSavings, _)):
            if isClaimed {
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
    
    func status(context: GoalProgressContext) -> GoalStatus {
        if isClaimed { return .claimed }
        guard progress(context: context) == 1 else { return .inProgress }
        switch target {
        case .timeframe: return .completed
        case .money:
            if case .money(_, true) = context { return .waiting }
            return isCredit ? .inProgress : .ready
        }
    }

    func canClaim(context: GoalProgressContext) -> Bool {
        status(context: context) == .ready
    }

    mutating func autoClaimIfCovered(availableSavings: Double) -> Bool {
        guard case .money(let amount) = target, amount > 0, isCredit, !isClaimed,
              availableSavings >= 0 else { return false }
        isClaimed = true
        return true
    }

    mutating func claim(context: GoalProgressContext) throws {
        guard case .money = target else { throw GoalClaimError.incorrectTarget }
        guard !isCredit else { throw GoalClaimError.automaticClaimOnly }
        guard !isClaimed else { return }
        guard canClaim(context: context) else { throw GoalClaimError.targetNotReached }
        isClaimed = true
    }

    mutating func undoClaim() {
        guard isClaimed else { return }
        isClaimed = false
        isCredit = false
    }
}
