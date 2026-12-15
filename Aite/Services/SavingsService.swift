import Foundation

enum SavingsServiceError: Error, LocalizedError {
    case futureStartDate
    case negativeAmount
    case descriptionTooLong
    case descriptionRequired
    case itemsNotCodable
    case itemNotFound

    var errorDescription: String? {
        switch self {
        case .futureStartDate:
            return String(localized: "The savings start date can't be in the future")
        case .negativeAmount:
            return String(localized: "The amount cannot be negative")
        case .descriptionTooLong:
            return String(localized: "Keep descriptions to 18 characters or fewer")
        case .descriptionRequired:
            return String(localized: "Add a description for the saving item")
        case .itemsNotCodable:
            return String(localized: "Saving items could not be saved")
        case .itemNotFound:
            return String(localized: "Saving item no longer exists")
        }
    }
}

final class SavingsService: SavingsServiceProtocol {
    static let shared = SavingsService()

    private let defaults: UserDefaults

    enum DefaultsKeys {
        static let savingsStartDate = "savingsStartDate"
        static let savingItems = "savingItems"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func getSavingsStartDate() -> Date? {
        defaults.object(forKey: DefaultsKeys.savingsStartDate) as? Date
    }

    func setSavingsStartDate(_ date: Date) throws {
        guard date <= Date() else { throw SavingsServiceError.futureStartDate }
        defaults.set(date, forKey: DefaultsKeys.savingsStartDate)
    }

    func getSavingItems() -> [SavingItem] {
        guard let data = defaults.data(forKey: DefaultsKeys.savingItems) else { return [] }
        return (try? JSONDecoder().decode([SavingItem].self, from: data)) ?? []
    }

    func setSavingItems(_ items: [SavingItem]) throws {
        guard items.allSatisfy({ !$0.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw SavingsServiceError.descriptionRequired
        }
        guard items.allSatisfy({ $0.monthlyAmount.isFinite && $0.monthlyAmount >= 0 }) else {
            throw SavingsServiceError.negativeAmount
        }
        guard items.allSatisfy({ $0.description.count <= SavingItem.maxDescriptionLength }) else {
            throw SavingsServiceError.descriptionTooLong
        }
        do {
            defaults.set(try JSONEncoder().encode(items), forKey: DefaultsKeys.savingItems)
        } catch {
            throw SavingsServiceError.itemsNotCodable
        }
    }
}
