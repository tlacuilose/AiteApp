#if DEBUG
import Foundation

protocol SavingsServiceProtocol {
    func getSavingsStartDate() -> Date?
    func setSavingsStartDate(_ date: Date) throws
    func getSavingItems() -> [SavingItem]
    func setSavingItems(_ items: [SavingItem]) throws
}

#endif
