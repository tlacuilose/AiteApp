#if DEBUG
import Foundation

final class FakeSavingsServiceForUI: SavingsServiceProtocol {
    private var savingsStartDate: Date?
    private var savingItems: [SavingItem]

    init(savingsStartDate: Date? = nil, savingItems: [SavingItem] = []) {
        self.savingsStartDate = savingsStartDate
        self.savingItems = savingItems
    }

    func getSavingsStartDate() -> Date? { savingsStartDate }
    func setSavingsStartDate(_ date: Date) throws { savingsStartDate = date }
    func getSavingItems() -> [SavingItem] { savingItems }
    func setSavingItems(_ items: [SavingItem]) throws { savingItems = items }
}

#endif
