import CloudKit
import Foundation
import Testing
@testable import Aite

@MainActor struct WorkspaceTests {
    @Test func isolatedAccountStoresAndGardenSurviveReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let workspace = Workspace(directory: directory)
        let a = Workspace.key(CKRecord.ID(recordName: "first"))
        let b = Workspace.key(CKRecord.ID(recordName: "second"))
        try workspace.select(a)
        let session = try #require(workspace.session)
        try session.addGoal(Goal(name: "A", target: .money(20), isClaimed: true))
        let snapshot = try #require(session.data.garden)
        try workspace.select(b)
        #expect(workspace.session?.goals.isEmpty == true)
        #expect(workspace.session?.store.journal.pending == false)
        try workspace.session?.addSavingItem(description: "B", monthlyAmount: 87)
        try workspace.select(a)
        let reopened = try #require(workspace.session)
        #expect(reopened.savingItems.isEmpty)
        #expect(reopened.data.garden == snapshot)
        #expect(reopened.store.journal.pending)
        try reopened.undoClaimGoal(reopened.goals[0])
        let reversed = reopened.data.garden
        try workspace.select(b)
        #expect(workspace.session?.savingItems.first?.monthlyAmount == 87)
        try workspace.select(a)
        #expect(workspace.session?.data.garden == reversed)
        #expect(workspace.session?.goals.first?.isClaimed == false)
    }

    @Test func oversizeRetainsEditableLocalData() throws {
        let session = try AiteSession(store: AiteStore())
        try session.addGoal(Goal(name: String(repeating: "g", count: 905_000), target: .money(1)))
        #expect(throws: ReplicaError.self) { try session.prepareAttempt() }
        #expect(session.store.journal.inFlight == nil)
        #expect(session.store.journal.pending)
        let original = session.goals[0]
        try session.updateGoal(Goal(id: original.id, name: "Short", target: original.target),
                               original: original, detachHead: false)
        _ = try session.outgoing().record(metadata: nil)
    }
}

extension WorkspaceTests {
    @Test func interruptedAdoptionHidesBoundLocalStore() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let workspace = Workspace(directory: directory)
        try workspace.select("Local")
        let session = try #require(workspace.session)
        try session.addSavingItem(description: "Private", monthlyAmount: 20)
        var journal = session.store.journal
        journal.binding = Workspace.key(CKRecord.ID(recordName: "owner"))
        try session.store.commit(session.data, journal: journal)
        workspace.askingToCombine = true
        #expect(throws: ReplicaError.self) { try workspace.select("Local") }
        #expect(workspace.session == nil && !workspace.askingToCombine)
        #expect(throws: ReplicaError.self) { try workspace.select("Local") }
        #expect(workspace.session == nil)
    }
}
