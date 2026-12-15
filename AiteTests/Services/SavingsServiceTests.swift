import Foundation
import Testing

@testable import Aite

@Suite
struct SavingsServiceTests {
    let defaults = FakeUserDefaults()
    let service: SavingsService

    init() {
        service = SavingsService(defaults: defaults)
    }

    @Test func storesSavingsStartDate() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try service.setSavingsStartDate(date)
        #expect(service.getSavingsStartDate() == date)
        #expect(defaults.object(forKey: SavingsService.DefaultsKeys.savingsStartDate) as? Date == date)
    }

    @Test func rejectsFutureStartDate() {
        #expect(throws: SavingsServiceError.futureStartDate) {
            try service.setSavingsStartDate(Date().addingTimeInterval(3600))
        }
    }

    @Test func storesSavingItemsInOrder() throws {
        let items = [
            SavingItem(description: "Coffee", monthlyAmount: 250),
            SavingItem(description: "Transit", monthlyAmount: 500)
        ]
        try service.setSavingItems(items)
        #expect(service.getSavingItems() == items)
        #expect(defaults.data(forKey: SavingsService.DefaultsKeys.savingItems) != nil)
    }

    @Test func rejectsNegativeSavingItemAmount() {
        #expect(throws: SavingsServiceError.negativeAmount) {
            try service.setSavingItems([SavingItem(description: "Coffee", monthlyAmount: -1)])
        }
    }

    @Test func rejectsLongDescription() {
        #expect(throws: SavingsServiceError.descriptionTooLong) {
            try service.setSavingItems([
                SavingItem(description: String(repeating: "a", count: 19), monthlyAmount: 1)
            ])
        }
    }

    @Test func rejectsBlankDescription() {
        #expect(throws: SavingsServiceError.descriptionRequired) {
            try service.setSavingItems([SavingItem(description: "   ", monthlyAmount: 1)])
        }
    }
}
