import Foundation
import Testing
@testable import Aite

@MainActor struct AiteStoreTests {
    @Test func reopenAndRejectInvalidWrite() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appending(path: "test.store")
        let store = try AiteStore(url: url)
        let head = Goal(name: "A", target: .money(40), isClaimed: true, isCredit: true)
        let child = Goal(name: "B", target: .money(10), follows: head.id)
        let data = AiteData(goals: [head, child, Goal(name: "C", target: .timeframe(weeks: 2, years: 1))],
                            items: [SavingItem(description: "Work", monthlyAmount: 100)],
                            start: Date(), garden: Data([1, 2]))
        let journal = Journal(pending: true)
        try store.commit(data, journal: journal)
        var invalid = data
        invalid.goals.removeFirst()
        #expect(throws: SequenceError.self) { try store.commit(invalid, journal: Journal()) }
        #expect(store.data == data)
        let reopened = try AiteStore(url: url)
        #expect(reopened.data == data)
        #expect(reopened.journal == journal)
        try reopened.commit(AiteData(), journal: Journal())
        #expect(try AiteStore(url: url).data == AiteData())
    }
}

extension AiteStoreTests {
    @Test func failedSaveRollsBackRowsAndPendingMetadata() throws {
        let store = try AiteStore()
        let session = try AiteSession(store: store)
        try session.addGoal(Goal(name: "A", target: .money(5)))
        let before = session.data
        let checkpoint = store.journal
        store.beforeSave = { throw CocoaError(.fileWriteOutOfSpace) }
        #expect(throws: CocoaError.self) { try session.removeGoal(session.goals[0]) }
        #expect(session.data == before && store.data == before)
        #expect(store.journal == checkpoint)
        store.beforeSave = nil
        try session.addGoal(Goal(name: "B", target: .money(6)))
        #expect(store.data.goals.map(\.name) == ["A", "B"])
    }
}
