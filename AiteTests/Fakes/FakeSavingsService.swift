import Foundation

@testable import Aite

final class FakeSavingsService: SavingsServiceProtocol {
    private var savingsStartDate: Date?
    private var savingItems: [SavingItem] = []
    private var shouldThrow = false

    func getSavingsStartDate() -> Date? { savingsStartDate }
    func getSavingItems() -> [SavingItem] { savingItems }

    func setSavingsStartDate(_ date: Date) throws {
        if shouldThrow { throw FakeSavingsServiceError.fake }
        savingsStartDate = date
    }

    func setSavingItems(_ items: [SavingItem]) throws {
        if shouldThrow { throw FakeSavingsServiceError.fake }
        savingItems = items
    }

    func enableThrowables() { shouldThrow = true }
}

enum FakeSavingsServiceError: Error {
    case fake
}
