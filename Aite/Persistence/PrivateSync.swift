import CloudKit
import Observation
import Foundation

extension AiteSession {
    func outgoing() throws -> CloudSnapshot {
        let journal = store.journal
        let revision = journal.base?.revision ?? 0
        guard revision < Int64.max else { throw ReplicaError.incompatible }
        var receipts = journal.base?.receipts ?? []
        if let previous = journal.lastReceipt { receipts.remove(previous) }
        receipts.insert(journal.version)
        return CloudSnapshot(epoch: journal.epoch, revision: revision + 1,
                             writeID: journal.version, receipts: receipts, data: data,
                             retired: journal.retired, generations: journal.generations)
    }

    /// Keep the exact attempt until a newer server revision resolves it.
    /// Replacing it on retry would lose the ancestor for edits made after a lost acknowledgment.
    func prepareAttempt() throws -> (CloudSnapshot, CKRecord) {
        var journal = store.journal
        let snapshot = try journal.inFlight ?? outgoing()
        let record = try snapshot.record(metadata: journal.metadata)
        if journal.inFlight == nil {
            journal.inFlight = snapshot
            try store.commit(data, journal: journal)
        }
        return (snapshot, record)
    }

    func receive(_ remote: CloudSnapshot, metadata: Data, sent: CloudSnapshot? = nil) throws {
        var journal = store.journal
        try remote.validate()
        if let base = journal.base {
            guard base.epoch == remote.epoch else { throw ReplicaError.missingRecord }
            if remote.revision <= base.revision { return }
        }
        // A peer may already have committed the next revision before our
        // acknowledgment arrives. Only the issuing writer retires its receipt.
        let accepted = journal.inFlight.flatMap { remote.receipts.contains($0.writeID) ? $0 : nil } ?? sent
        if let accepted { journal.lastReceipt = accepted.writeID }
        journal.inFlight = nil
        let local = try outgoing()
        let merged: CloudSnapshot
        if journal.pending {
            merged = try remote.merging(local, since: accepted ?? journal.base, claims: journal.claims)
        } else { merged = remote }
        journal.base = remote
        journal.metadata = metadata
        journal.epoch = remote.epoch
        journal.retired = merged.retired
        journal.generations = merged.generations
        journal.pending = merged != remote
        journal.version = UUID()
        var incoming = merged.data
        incoming.currencyCode = try data.combinedCurrency(with: incoming)
        try publish(incoming, checkpoint: journal)
    }
}

@MainActor @Observable final class PrivateSync: CKSyncEngineDelegate {
    private let session: AiteSession
    private let container: CKContainer
    private let owner: CKRecord.ID
    private var engine: CKSyncEngine?
    private var ready = false
    private(set) var lastSynced: Date?
    var working: Bool { startup != nil || sending != nil || reading != nil }
    private var sent: CloudSnapshot?
    private var startup: Task<Void, Never>?
    private var stopped = false

    // A new engine can announce the account that Workspace already verified.
    static func matchesSignIn(_ change: CKSyncEngine.Event.AccountChange.ChangeType,
                              owner: CKRecord.ID) -> Bool {
        guard case .signIn(let current) = change else { return false }
        return current == owner
    }

    private func verifyOwner() async throws {
        guard !stopped, try await container.userRecordID() == owner, !stopped else {
            throw ReplicaError.changedAccount
        }
    }

    private func halt(_ error: Error) {
        stop()
        if case ReplicaError.changedAccount = error { accountChanged?() }
        else { failed?(error) }
    }
    var accountChanged: (() -> Void)?
    var failed: ((Error) -> Void)?

    init(session: AiteSession, container: CKContainer, owner: CKRecord.ID) {
        self.session = session
        self.container = container
        self.owner = owner
    }

    func stop() {
        stopped = true
        ready = false
        session.didCommit = nil
        sending?.cancel()
        reading?.cancel()
        let previous = engine
        engine = nil
        Task { await previous?.cancelOperations() }
    }

    func start() async {
        if let startup { return await startup.value }
        guard !stopped, engine == nil else { return }
        let task = Task { await self.connect() }
        startup = task
        await task.value
    }

    private func connect() async {
        defer { startup = nil }
        do { try await verifyOwner() }
        catch { if !stopped { halt(error) }; return }
        let journal = session.store.journal
        let state = journal.engine.flatMap { try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0) }
        let database = container.privateCloudDatabase
        let sync = CKSyncEngine(.init(database: database, stateSerialization: state, delegate: self))
        engine = sync
        do {
            do {
                let record = try await database.record(for: CloudSnapshot.id)
                guard engine === sync else { return }
                try await verifyOwner()
                try accept(record)
            } catch let error as CKError where error.code == .unknownItem || error.code == .zoneNotFound {
                guard engine === sync else { return }
                try await verifyOwner()
                // A push can establish the base while the startup read is in flight.
                switch Self.missingResult(zoneMissing: error.code == .zoneNotFound,
                                          before: journal.base?.revision,
                                          current: session.store.journal.base?.revision,
                                          starting: true) {
                case .superseded: break
                case .missing: throw ReplicaError.missingRecord
                case .empty:
                    if error.code == .zoneNotFound {
                        _ = try await database.save(CKRecordZone(zoneID: CloudSnapshot.zone))
                    }
                    guard engine === sync else { return }
                    try await verifyOwner()
                    if !session.pending && session.store.journal.base == nil { lastSynced = Date() }
                }
            }
            guard engine === sync else { return }
            ready = true
            session.didCommit = { [weak self] in self?.expedite() }
            expedite()
        } catch {
            guard engine === sync else { return }
            halt(error)
        }
    }

    private var reading: Task<Void, Never>?
    private var sending: Task<Void, Never>?

    func catchUp() async {
        if let startup { await startup.value }
        if let reading { return await reading.value }
        guard ready else { return }
        let task = Task { await self.readLatest() }
        reading = task
        await task.value
    }

    func sendPending() async {
        if let startup { await startup.value }
        if let sending { return await sending.value }
        guard ready, let engine, session.pending else { return }
        let task = Task {
            defer { sending = nil }
            guard self.engine === engine, session.pending else { return }
            do {
                try await verifyOwner()
                enqueue()
                try await engine.sendChanges()
            } catch {
                if self.engine === engine { halt(error) }
            }
        }
        sending = task
        await task.value
    }

    enum MissingResult { case superseded, empty, missing }

    static func missingResult(zoneMissing: Bool, before: Int64?, current: Int64?, starting: Bool = false) -> MissingResult {
        // A send or push may advance the base during the request or owner check.
        if before != current { return .superseded }
        return (starting || !zoneMissing) && current == nil ? .empty : .missing
    }

    private func readLatest() async {
        defer { reading = nil }
        guard ready, let engine else { return }
        let revision = session.store.journal.base?.revision
        do {
            try await verifyOwner()
            // A change-token fetch can finish before a peer's recent write is
            // visible in the change feed. Read our one known record on resume.
            let record = try await container.privateCloudDatabase.record(for: CloudSnapshot.id)
            guard self.engine === engine else { return }
            try await verifyOwner()
            try accept(record)
        } catch let error as CKError where error.code == .unknownItem || error.code == .zoneNotFound {
            guard self.engine === engine else { return }
            do { try await verifyOwner() }
            catch {
                if self.engine === engine { halt(error) }
                return
            }
            switch Self.missingResult(zoneMissing: error.code == .zoneNotFound, before: revision,
                                      current: session.store.journal.base?.revision) {
            case .superseded: return
            case .empty:
                if !session.pending { lastSynced = Date() }
                enqueue()
            case .missing:
                halt(ReplicaError.missingRecord)
            }
        } catch {
            if self.engine === engine { halt(error) }
        }
    }

    // Keep the engine's durable scheduling and request a prompt send as well.
    func expedite() {
        guard ready, session.pending else { return }
        enqueue()
        Task { [weak self] in await self?.sendPending() }
    }

    private func enqueue() {
        guard ready, session.store.journal.pending else { return }
        engine?.state.add(pendingRecordZoneChanges: [.saveRecord(CloudSnapshot.id)])
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext,
                                   syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        guard ready, engine === syncEngine, context.options.scope.contains(CloudSnapshot.id),
              session.store.journal.pending else { return nil }
        do {
            try await verifyOwner()
            // A fetch may have acknowledged our write during the owner lookup.
            guard engine === syncEngine, ready, session.pending else { return nil }
            let (snapshot, record) = try session.prepareAttempt()
            sent = snapshot
            return .init(recordsToSave: [record], atomicByZone: true)
        } catch {
            if engine === syncEngine { halt(error) }
            return nil
        }
    }

    private func accept(_ record: CKRecord, acknowledged: Bool = false) throws {
        let snapshot = try CloudSnapshot.read(record)
        try session.receive(snapshot, metadata: CloudSnapshot.metadata(record),
                            sent: acknowledged && sent == snapshot ? sent : nil)
        if !session.pending && session.store.journal.base?.revision == snapshot.revision {
            lastSynced = Date()
        }
        enqueue()
    }

    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        guard engine === syncEngine else { return }
        do {
            switch event {
            case .accountChange(let event):
                if Self.matchesSignIn(event.changeType, owner: owner) {
                    try await verifyOwner()
                    // Account events reset the engine queue. Restore any durable pending save.
                    enqueue()
                    return
                }
                stop()
                accountChanged?()
            case .stateUpdate(let update):
                var journal = session.store.journal
                journal.engine = try JSONEncoder().encode(update.stateSerialization)
                try session.store.commit(session.data, journal: journal)
            case .fetchedDatabaseChanges(let changes):
                if changes.deletions.contains(where: { $0.zoneID == CloudSnapshot.zone }) {
                    throw ReplicaError.missingRecord
                }
            case .fetchedRecordZoneChanges(let changes):
                try await verifyOwner()
                if changes.deletions.contains(where: { $0.recordID == CloudSnapshot.id }) {
                    throw ReplicaError.missingRecord
                }
                for change in changes.modifications where change.record.recordID == CloudSnapshot.id {
                    try accept(change.record)
                }
            case .sentRecordZoneChanges(let changes):
                try await verifyOwner()
                for record in changes.savedRecords where record.recordID == CloudSnapshot.id {
                    try accept(record, acknowledged: true)
                }
                sent = nil
                for failure in changes.failedRecordSaves {
                    guard failure.error.code == .serverRecordChanged, let server = failure.error.serverRecord
                    else { throw failure.error }
                    try accept(server)
                }
                enqueue()
            default: break
            }
        } catch {
            guard engine === syncEngine else { return }
            halt(error)
        }
    }
}
