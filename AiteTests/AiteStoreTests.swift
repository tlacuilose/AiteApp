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

extension AiteStoreTests {
    @Test func currencyPersistsAndConflictsFailClosed() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: url) }
        let file = url.appending(path: "amount.store")
        let session = try AiteSession(store: AiteStore(url: file))
        try session.addSavingItem(description: "Work", monthlyAmount: 25)
        let code = try #require(session.data.currencyCode)
        #expect(try AiteStore(url: file).data.currencyCode == code)
        let other = code == "EUR" ? "JPY" : "EUR"
        let remote = CloudSnapshot(revision: 1, data: AiteData(currencyCode: other))
        #expect(throws: ReplicaError.currency) { try session.receive(remote, metadata: Data()) }
        #expect(session.pending && session.monthlySavings == 25)
        let locale = remote.data.displayLocale(Locale(identifier: "en_US"))
        #expect(locale.currency?.identifier == other)
        #expect(MoneyInputFormat(locale: locale).value(for: "1.50") == (other == "JPY" ? nil : 1.5))
    }
}

extension AiteStoreTests {
    @Test func rejectUntaggedMoneyAndChangedDraftCurrency() throws {
        let legacy = AiteData(goals: [Goal(name: "Test", target: .money(100))])
        let code = Locale.current.currency?.identifier ?? "USD"
        let tagged = AiteData(currencyCode: code == "EUR" ? "JPY" : "EUR")
        #expect(throws: ReplicaError.currency) { try tagged.combinedCurrency(with: legacy) }
        #expect(throws: ReplicaError.currency) { try legacy.combinedCurrency(with: tagged) }
        let session = try AiteSession(store: AiteStore())
        try session.checkDraftCurrency(code)
        try session.receive(CloudSnapshot(revision: 1, data: tagged), metadata: Data())
        #expect(throws: AiteSession.DraftError.self) { try session.checkDraftCurrency(code) }
        try session.checkDraftCurrency(tagged.currencyCode)
    }
}
