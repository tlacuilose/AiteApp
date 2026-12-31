import Foundation
import CanopyKit

struct GoalRowModel: Identifiable {
    let goal: Goal
    let context: GoalProgressContext?
    let progress: Double
    let targetDays: Double
    private let fundingDate: Date?

    let waitingFor: String?
    var id: UUID { goal.id }

    private var timeframeDate: Date? {
        guard let context, case .timeframe(let date) = goal.resolvedTarget(context: context) else { return nil }
        return date
    }

    var estimatedCompletionDate: Date? {
        guard goal.showsEstimatedCompletionDate else { return nil }
        return goal.isMoney ? fundingDate : timeframeDate
    }

    var isAchieved: Bool {
        guard let context else { return false }
        switch goal.status(context: context) {
        case .claimed, .completed: return true
        case .inProgress, .ready, .waiting: return false
        }
    }

    func finishDate(now: Date) -> Date? {
        if !goal.isMoney { return timeframeDate }
        // Fully funded money goals sort at now, including claims with no recorded date.
        return progress == 1 ? now : fundingDate
    }

    var pendingCompletion: Date? {
        if let fundingDate { return fundingDate }
        guard case .timeframe(_, let now) = context, let date = timeframeDate, date > now else { return nil }
        return date
    }

    static func rows(_ goals: [Goal], savings: SavingsViewModel, now: Date) -> [GoalRowModel] {
        var reserved = 0.0
        var previous: Goal?
        return goals.map { goal in
            if goal.follows == nil { reserved = 0 }
            let waiting = goal.follows != nil && previous?.isClaimed == false
            let funding = savings.fundingDate(for: goal, reserved: reserved)
            let row = GoalRowModel(
                goal: goal, availableSavings: savings.availableSavings - reserved,
                startDate: savings.savingsStartDate, now: now, monthlySavings: savings.monthlySavings,
                fundingDate: funding,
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
         monthlySavings: Double = 0, fundingDate: Date? = nil, waitingFor: String? = nil) {
        self.waitingFor = waitingFor
        self.fundingDate = fundingDate
        self.goal = goal
        targetDays = Self.durationInDays(for: goal.target, monthlySavings: monthlySavings)
        let context: GoalProgressContext? = switch goal.target {
        case .money: .money(availableSavings: availableSavings, waiting: waitingFor != nil)
        case .timeframe: startDate.map { .timeframe(startDate: $0, currentDate: now) }
        }
        self.context = context

        progress = context.flatMap { goal.progress(context: $0) } ?? 0
    }

    // Use the full target, independent of available savings and sequence reservations.
    static func durationInDays(for target: GoalTarget, monthlySavings: Double) -> Double {
        let daysPerMonth = Utils.secondsInMonth / 86_400
        switch target {
        case .timeframe(let days, let weeks, let months, let years):
            return Double(days) + Double(weeks) * 7
                + (Double(months) + Double(years) * 12) * daysPerMonth
        case .money(let amount):
            guard monthlySavings.isFinite, monthlySavings > 0, amount.isFinite else { return 0 }
            return amount / monthlySavings * daysPerMonth
        }
    }

    var gardenEntry: GardenCollection.Entry {
        .init(id: id, progress: progress, completed: isAchieved, durationInDays: targetDays)
    }
}

struct GoalLinks {
    var followers = Set<UUID>()
    var parents = Set<UUID>()
    var separated: [UUID: String] = [:]

    init(display: [Goal], goals: [Goal]) {
        // Only filtered links need a lookup. Decoded records can predate write validation.
        lazy var names = Dictionary(goals.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        var previous: Goal?
        for goal in display {
            if let parent = goal.follows {
                if previous?.id == parent {
                    followers.insert(goal.id)
                    parents.insert(parent)
                } else {
                    separated[goal.id] = names[parent]
                }
            }
            previous = goal
        }
    }
}
