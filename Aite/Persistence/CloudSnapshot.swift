import CloudKit
import Foundation

struct AiteData: Codable, Equatable, Sendable {
    var goals: [Goal] = []
    var items: [SavingItem] = []
    var start: Date?
    var garden: Data?
    var currencyCode: String?

    var hasMoney: Bool { !items.isEmpty || goals.contains(where: \.isMoney) }

    func combinedCurrency(with other: AiteData) throws -> String? {
        if currencyCode != other.currencyCode,
           (currencyCode != nil || hasMoney) && (other.currencyCode != nil || other.hasMoney) {
            throw ReplicaError.currency
        }
        return currencyCode ?? other.currencyCode
    }

    func displayLocale(_ locale: Locale) -> Locale {
        guard let currencyCode, locale.currency?.identifier != currencyCode else { return locale }
        var parts = Locale.Components(identifier: locale.identifier)
        parts.currency = Locale.Currency(currencyCode)
        return Locale(components: parts)
    }
}

enum ReplicaError: Error {
    case incompatible, invalid, tooLarge, changedAccount, missingRecord, currency
}

/// Each record is a complete revision. Never publish partially decoded fields.
struct CloudSnapshot: Codable, Equatable, Sendable {
    var format = 1
    var epoch = UUID()
    var revision: Int64 = 0
    var writeID = UUID()
    var receipts = Set<UUID>()
    var data = AiteData()
    var retired = Set<UUID>()
    var generations: [UUID: UUID] = [:]

    static let zone = CKRecordZone.ID(zoneName: "Aite", ownerName: CKCurrentUserDefaultName)
    static let id = CKRecord.ID(recordName: "state", zoneID: zone)

    func validate() throws {
        guard format == 1 else { throw ReplicaError.incompatible }
        let ids = data.goals.map(\.id) + data.items.map(\.id)
        guard revision >= 0, ids.count == Set(ids).count, retired.isDisjoint(with: ids)
        else { throw ReplicaError.invalid }
        try data.validate()
    }

    func record(metadata: Data?) throws -> CKRecord {
        try validate()
        let record: CKRecord
        if let metadata {
            let decoder = try NSKeyedUnarchiver(forReadingFrom: metadata)
            defer { decoder.finishDecoding() }
            guard let existing = CKRecord(coder: decoder), existing.recordID == Self.id,
                  existing.recordType == "AiteState" else { throw ReplicaError.invalid }
            record = existing
        } else {
            record = CKRecord(recordType: "AiteState", recordID: Self.id)
        }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let bytes = try encoder.encode(self)
        // Reserve room for system fields. Keep oversized work durable for recovery.
        guard bytes.count < 900_000 else { throw ReplicaError.tooLarge }
        record.encryptedValues["payload"] = bytes as NSData
        return record
    }

    static func read(_ record: CKRecord) throws -> Self {
        guard record.recordID == id, record.recordType == "AiteState",
              let bytes = record.encryptedValues["payload"] as? Data
        else { throw ReplicaError.invalid }
        do {
            let snapshot = try PropertyListDecoder().decode(Self.self, from: bytes)
            try snapshot.validate()
            return snapshot
        } catch let error as ReplicaError {
            throw error
        } catch {
            // Retrying the same malformed payload cannot repair it.
            throw ReplicaError.invalid
        }
    }

    static func metadata(_ record: CKRecord) -> Data {
        let encoder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: encoder)
        encoder.finishEncoding()
        return encoder.encodedData
    }
}
