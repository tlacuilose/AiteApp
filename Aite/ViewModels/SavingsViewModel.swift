import Foundation

final class SavingsViewModel: ObservableObject {
    private let savingsService: SavingsServiceProtocol
    private let goalsService: GoalsServiceProtocol

    @Published private(set) var savingsStartDate: Date?
    @Published private(set) var savingsPerMonth: Double = 0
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
        savingsPerMonth = savingsService.getSavingItems().reduce(0) { $0 + $1.monthlyAmount }

        guard let savingsStartDate else {
            elapsedTimeText = String(localized: "Set a savings start date")
            availableSavings = 0
            return
        }

        let now = Date()
        elapsedTimeText = Utils.timeIntervalToString(from: savingsStartDate, to: now)
        let goals = goalsService.getAllGoals()
        let redeemed = totalAmount(in: goals.filter(\.isRedeemed))
        let borrowed = totalAmount(in: goals.filter(\.isBorrowed))
        availableSavings = Utils.calculateSavings(
            from: savingsStartDate, to: now, savingsPerMonth: savingsPerMonth
        ) - redeemed - borrowed
    }

    private func totalAmount(in goals: [Goal]) -> Double {
        goals.compactMap {
            if case .money(let amount) = $0.construction { amount } else { nil }
        }.reduce(0, +)
    }
}
