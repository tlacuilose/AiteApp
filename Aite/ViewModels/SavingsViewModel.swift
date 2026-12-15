import Foundation

final class SavingsViewModel: ObservableObject {
    private let savingsService: SavingsServiceProtocol
    private let goalsService: GoalsServiceProtocol

    @Published private(set) var savingsStartDate: Date?
    @Published private(set) var monthlySavings: Double = 0
    @Published private(set) var elapsedTimeText = ""
    @Published private(set) var availableSavings: Double = 0

    init(
        savingsService: SavingsServiceProtocol = SavingsService.shared,
        goalsService: GoalsServiceProtocol = GoalsService.shared
    ) {
        self.savingsService = savingsService
        self.goalsService = goalsService
        loadData()
    }

    func loadData() {
        savingsStartDate = savingsService.getSavingsStartDate()
        monthlySavings = savingsService.getSavingItems().reduce(0) { $0 + $1.monthlyAmount }

        guard let savingsStartDate else {
            elapsedTimeText = String(localized: "Set a savings start date")
            availableSavings = 0
            return
        }

        let now = Date()
        elapsedTimeText = Utils.timeIntervalToString(from: savingsStartDate, to: now)
        let deductions = goalsService.getAllGoals().reduce(0.0) { total, goal in
            guard case .money(let amount) = goal.target, goal.isClaimed || goal.isCredit else {
                return total
            }
            return total + amount
        }
        availableSavings = Utils.calculateAccruedSavings(
            from: savingsStartDate, to: now, monthlySavings: monthlySavings
        ) - deductions
    }
}
