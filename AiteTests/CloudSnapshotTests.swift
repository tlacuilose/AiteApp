import CloudKit
import SwiftData
import Testing
@testable import Aite

@Model final class ReplicaProbe {
    var bytes: Data
    init(_ bytes: Data) { self.bytes = bytes }
}

struct CloudSnapshotTests {
    @Test func isolatedStoresTransferCompleteRevisions() throws {
        func context() throws -> ModelContext {
            let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            return try ModelContext(ModelContainer(for: ReplicaProbe.self, configurations: config))
        }
        let first = try context()
        let second = try context()
        var value = CloudSnapshot()
        value.data.start = Date()
        value.data.goals = (1...1000).map { Goal(name: "Goal \($0)", target: .money(100), isCredit: true) }
        let record = try value.record(metadata: nil)
        let bytes = try #require(record.encryptedValues["payload"] as? Data)
        first.insert(ReplicaProbe(bytes))
        try first.save()
        #expect(try second.fetchCount(FetchDescriptor<ReplicaProbe>()) == 0)
        second.insert(ReplicaProbe(try first.fetch(FetchDescriptor<ReplicaProbe>())[0].bytes))
        try second.save()
        let copy = try value.record(metadata: CloudSnapshot.metadata(record))
        copy.encryptedValues["payload"] = try second.fetch(FetchDescriptor<ReplicaProbe>())[0].bytes as NSData
        #expect(try CloudSnapshot.read(copy) == value)
        copy.encryptedValues["payload"] = Data([0]) as NSData
        #expect(throws: (any Error).self) { try CloudSnapshot.read(copy) }
    }

    @Test func refusesUnknownSchemaAndPartialGraphs() {
        var value = CloudSnapshot()
        value.format = 2
        #expect(throws: ReplicaError.self) { try value.record(metadata: nil) }
        value.format = 1
        value.data.goals = [Goal(name: "Child", target: .money(10), follows: UUID())]
        #expect(throws: SequenceError.self) { try value.record(metadata: nil) }
    }
}

extension CloudSnapshotTests {
    @Test func rejectsOutOfRangeTimeframesBeforeOpeningEditor() throws {
        let goal = Goal(name: "Invalid", target: .timeframe(days: .max, weeks: 1))
        let snapshot = CloudSnapshot(data: AiteData(goals: [goal]))
        let record = CKRecord(recordType: "AiteState", recordID: CloudSnapshot.id)
        record.encryptedValues["payload"] = try PropertyListEncoder().encode(snapshot) as NSData
        #expect(throws: ReplicaError.self) { try CloudSnapshot.read(record) }
        #expect(throws: ReplicaError.self) { try snapshot.validate() }
    }
}
