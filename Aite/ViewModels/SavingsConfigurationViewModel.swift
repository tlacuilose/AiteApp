#if DEBUG
import Foundation

final class SavingsConfigurationViewModel: ObservableObject {
    private let savingsService: SavingsServiceProtocol

    @Published private(set) var savingsStartDate: Date?
    @Published private(set) var savingItems: [SavingItem] = []

    var monthlySavings: Double {
        savingItems.reduce(0) { $0 + $1.monthlyAmount }
    }

    init(savingsService: SavingsServiceProtocol = SavingsService()) {
        self.savingsService = savingsService
        loadData()
    }

    func loadData() {
        savingsStartDate = savingsService.getSavingsStartDate()
        savingItems = savingsService.getSavingItems()
    }

    func updateSavingsStartDate(_ date: Date) throws {
        try savingsService.setSavingsStartDate(date)
        savingsStartDate = date
    }

    func addSavingItem(description: String, monthlyAmount: Double) throws {
        let description = description.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !description.isEmpty else { throw SavingsServiceError.descriptionRequired }
        var updated = savingItems
        updated.append(SavingItem(description: description, monthlyAmount: monthlyAmount))
        try savingsService.setSavingItems(updated)
        savingItems = updated
    }

    func updateSavingItem(
        id: UUID, description: String? = nil, monthlyAmount: Double? = nil
    ) throws {
        guard let index = savingItems.firstIndex(where: { $0.id == id }) else {
            throw SavingsServiceError.itemNotFound
        }
        var updated = savingItems
        if let description { updated[index].description = description }
        if let monthlyAmount { updated[index].monthlyAmount = monthlyAmount }
        try savingsService.setSavingItems(updated)
        savingItems = updated
    }

    func removeSavingItem(id: UUID) throws {
        guard savingItems.contains(where: { $0.id == id }) else {
            throw SavingsServiceError.itemNotFound
        }
        let updated = savingItems.filter { $0.id != id }
        try savingsService.setSavingItems(updated)
        savingItems = updated
    }
}

#endif
