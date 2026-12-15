import Foundation
import Testing

@testable import Aite

@Suite
struct SavingsConfigurationViewModelTests {
    @Test
    func loadsExistingConfiguration() throws {
        let service = FakeSavingsService()
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try service.setSavingsStartDate(date)
        try service.setSavingItems([SavingItem(description: "Coffee", monthlyAmount: 500)])

        let vm = SavingsConfigurationViewModel(savingsService: service)
        #expect(vm.savingsStartDate == date)
        #expect(vm.totalSavingsPerMonth == 500)
        #expect(vm.savingItems.map(\.description) == ["Coffee"])
    }

    @Test
    func savesConfiguration() throws {
        let service = FakeSavingsService()
        let vm = SavingsConfigurationViewModel(savingsService: service)
        let date = Date(timeIntervalSince1970: 1_700_000_000)

        try vm.updateSavingsStartDate(date)
        try vm.addSavingItem(description: "Coffee", monthlyAmount: 500)
        try vm.addSavingItem(description: "Transit", monthlyAmount: 250)

        #expect(service.getSavingsStartDate() == date)
        #expect(service.getSavingItems().map(\.description) == ["Coffee", "Transit"])
        #expect(vm.savingsStartDate == date)
        #expect(vm.totalSavingsPerMonth == 750)
    }

    @Test
    func failedSaveKeepsPreviousValues() throws {
        let service = FakeSavingsService()
        let vm = SavingsConfigurationViewModel(savingsService: service)
        service.enableThrowables()

        #expect(throws: FakeSavingsServiceError.fake) {
            try vm.addSavingItem(description: "Coffee", monthlyAmount: 100)
        }
        #expect(vm.savingItems.isEmpty)
        #expect(service.getSavingItems().isEmpty)
    }

    @Test func editsAndRemovesSavingItems() throws {
        let service = FakeSavingsService()
        let vm = SavingsConfigurationViewModel(savingsService: service)
        try vm.addSavingItem(description: "Coffee", monthlyAmount: 100)
        let id = try #require(vm.savingItems.first?.id)
        try vm.updateSavingItem(id: id, description: "Tea", monthlyAmount: 75)
        #expect(vm.totalSavingsPerMonth == 75)
        #expect(service.getSavingItems().first?.description == "Tea")
        try vm.removeSavingItem(id: id)
        #expect(vm.totalSavingsPerMonth == 0)
        #expect(service.getSavingItems().isEmpty)
    }

    @Test func editingMissingItemReportsFailure() {
        let vm = SavingsConfigurationViewModel(savingsService: FakeSavingsService())
        #expect(throws: SavingsServiceError.itemNotFound) {
            try vm.updateSavingItem(id: UUID(), description: "Coffee", monthlyAmount: 100)
        }
        #expect(throws: SavingsServiceError.itemNotFound) {
            try vm.removeSavingItem(id: UUID())
        }
    }
}
