import Foundation

final class SavingsViewModel: ObservableObject {
    private let savingsService: SavingsServiceProtocol
    private let goalsService: GoalsServiceProtocol

    private(set) var savingsStartDate: Date?
    private(set) var monthlySavings: Double = 0
    private var deductions = 0.0
    @Published private(set) var balanceDate = Date()
    private(set) var elapsedTimeText = ""
    private(set) var availableSavings: Double = 0

    init(
        savingsService: SavingsServiceProtocol = SavingsService.shared,
        goalsService: GoalsServiceProtocol = GoalsService.shared
    ) {
        self.savingsService = savingsService
        self.goalsService = goalsService
        loadData()
    }

    func estimatedCompletionDate(for goal: Goal, reserved: Double = 0) -> Date? {
        guard goal.showsEstimatedCompletionDate else { return nil }
        return fundingDate(for: goal, reserved: reserved)
    }

    func fundingDate(for goal: Goal, reserved: Double) -> Date? {
        guard !goal.isClaimed,
              case .money(let amount) = goal.target, savingsStartDate != nil,
              monthlySavings.isFinite, monthlySavings > 0 else { return nil }

        // Credit is already deducted. It becomes covered when the net balance reaches zero.
        let remaining = (goal.isCredit ? 0 : amount + reserved) - availableSavings
        guard remaining > 0 else { return nil }
        let seconds = remaining / monthlySavings * Utils.secondsInMonth
        let date = balanceDate.addingTimeInterval(seconds)
        guard date > balanceDate, date < .distantFuture else { return nil }
        return date
    }

    func nextUpdate(currencyUnit: Double, deadline: Date?) -> Date? {
        guard let start = savingsStartDate else { return nil }
        // Keep elapsed hours aligned with the start time, even at a zero rate.
        let elapsed = balanceDate.timeIntervalSince(start)
        let nextHour = start.addingTimeInterval((floor(elapsed / 3600) + 1) * 3600)
        var next = min(nextHour, balanceDate.addingTimeInterval(60))
        if monthlySavings > 0 {
            // Currency rounds at half a minor unit. Limit high rates to one tick per second.
            let units = availableSavings / currencyUnit
            let remaining = (floor(units + 0.5) + 0.5 - units) * currencyUnit
            let delay = remaining * Utils.secondsInMonth / monthlySavings
            next = min(next, balanceDate.addingTimeInterval(max(1, delay + 0.001)))
        }
        return min(next, deadline ?? next)
    }

    func loadData() {
        savingsStartDate = savingsService.getSavingsStartDate()
        monthlySavings = savingsService.getSavingItems().reduce(0) { $0 + $1.monthlyAmount }

        deductions = goalsService.getAllGoals().reduce(0.0) { total, goal in
            guard case .money(let amount) = goal.target, goal.isClaimed || goal.isCredit else {
                return total
            }
            return total + amount
        }
        update(at: Date())
    }

    // Publish once per tick, without reading the services or changing stored savings.
    func update(at now: Date) {
        balanceDate = now
        guard let savingsStartDate else {
            elapsedTimeText = String(localized: "Set a savings start date")
            availableSavings = 0
            return
        }
        elapsedTimeText = Utils.timeIntervalToString(from: savingsStartDate, to: now)
        availableSavings = Utils.calculateAccruedSavings(
            from: savingsStartDate, to: now, monthlySavings: monthlySavings
        ) - deductions
    }
}
