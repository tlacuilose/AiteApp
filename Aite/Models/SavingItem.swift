import Foundation

struct SavingItem: Codable, Equatable, Identifiable {
    static let maxDescriptionLength = 18

    let id: UUID
    var description: String
    var monthlyAmount: Double

    init(id: UUID = UUID(), description: String, monthlyAmount: Double) {
        self.id = id
        self.description = description
        self.monthlyAmount = monthlyAmount
    }
}
