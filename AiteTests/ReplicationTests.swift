import CloudKit
import Foundation
import Testing
@testable import Aite

@MainActor struct ReplicationTests {
    @Test func lateAcknowledgmentAndDisconnectedClaims() throws {
        let a = try AiteSession(store: AiteStore())
        let b = try AiteSession(store: AiteStore())
        let start = Date().addingTimeInterval(-Utils.secondsInMonth)
        try a.updateSavingsStartDate(start)
        try a.addSavingItem(description: "Work", monthlyAmount: 100)
        try a.addGoal(Goal(name: "A", target: .money(80)))
        try a.addGoal(Goal(name: "B", target: .money(80)))
        let base = try a.outgoing()
        try a.receive(base, metadata: Data(), sent: base)
        try b.receive(base, metadata: Data())
        try a.claimGoal(a.goals[0])
        try b.claimGoal(b.goals[1])
        let first = try a.outgoing()
        try a.addGoal(Goal(name: "C", target: .money(5)))
        try a.receive(first, metadata: Data(), sent: first)
        #expect(a.store.journal.pending && a.goals.count == 3)
        try b.receive(first, metadata: Data())
        let both = try b.outgoing()
        try a.receive(both, metadata: Data())
        #expect(a.goals.filter(\.isClaimed).count == 2)
        #expect(abs(a.savings.availableSavings + 60) < 0.01)
        try a.receive(first, metadata: Data())
        #expect(a.store.journal.base == both)
        #expect(a.goals.count == 3)
    }

    @Test func staleClaimCannotResurrectUndoOrDeletion() throws {
        let goal = Goal(name: "A", target: .money(50))
        let base = CloudSnapshot(data: AiteData(goals: [goal]))
        var undone = base
        undone.generations[goal.id] = UUID()
        var claimed = base
        claimed.data.goals[0] = Goal(id: goal.id, name: "A", target: goal.target, isClaimed: true)
        #expect(try undone.merging(claimed, since: base).data.goals == [goal])
        #expect(try claimed.merging(undone, since: base).data.goals == [goal])
        var deleted = base
        deleted.data.goals = []
        deleted.retired.insert(goal.id)
        #expect(try claimed.merging(deleted, since: base).data.goals.isEmpty)
        #expect(try deleted.merging(claimed, since: base).data.goals.isEmpty)
    }
}

extension ReplicationTests {
    @Test func acceptedSequenceAndRemoteRateDoNotEraseIndependentWork() throws {
        let p = Goal(name: "P", target: .money(10))
        let q = Goal(name: "Q", target: .money(10))
        let x = Goal(name: "X", target: .money(1), follows: p.id)
        let y = Goal(name: "Y", target: .money(2))
        let base = CloudSnapshot(data: AiteData(goals: [p, q], items: [SavingItem(description: "W", monthlyAmount: 100)]))
        var server = base
        server.data.goals.insert(x, at: 1)
        server.data.items[0].monthlyAmount = 120
        var local = base
        try local.data.goals[1].claim(context: .money(availableSavings: 100))
        local.data.goals.append(y)
        let merged = try server.merging(local, since: base)
        #expect(merged.data.goals.map(\.id) == [p.id, x.id, q.id, y.id])
        #expect(merged.data.goals[1].follows == p.id)
        #expect(merged.data.goals[2].isClaimed)
        let first = ClaimInputs(local.data, base: base.data)
        local.data.items[0].monthlyAmount = 200
        try local.data.goals[2].claim(context: .money(availableSavings: 100))
        let inputs = [q.id: first, y.id: ClaimInputs(local.data, base: base.data)]
        let after = try server.merging(local, since: base, claims: inputs)
        #expect(after.data.goals.filter(\.isClaimed).map(\.id) == [q.id])
    }

    @Test func fetchedOwnWriteAfterLostAcknowledgmentPreservesLaterRename() throws {
        let session = try AiteSession(store: AiteStore())
        try session.addSavingItem(description: "A", monthlyAmount: 100)
        let sent = try session.outgoing()
        var journal = session.store.journal
        journal.inFlight = sent
        try session.store.commit(session.data, journal: journal)
        try session.updateSavingItem(original: session.savingItems[0], description: "B", monthlyAmount: 100)
        var later = sent
        later.revision += 1
        later.writeID = UUID()
        later.receipts.insert(later.writeID)
        later.data.items[0].monthlyAmount = 200
        try session.receive(later, metadata: Data())
        #expect(session.savingItems[0].monthlyAmount == 200)
        #expect(session.savingItems[0].description == "B")
        #expect(session.store.journal.pending)
    }
}

extension ReplicationTests {
    @Test func reclaimedNewTargetDoesNotInheritOldCoverage() throws {
        let session = try AiteSession(store: AiteStore())
        let goal = Goal(name: "A", target: .money(10), isClaimed: true)
        let item = SavingItem(description: "W", monthlyAmount: 100)
        var server = CloudSnapshot(data: AiteData(goals: [goal], items: [item],
                                                start: Date().addingTimeInterval(-Utils.secondsInMonth)))
        try session.receive(server, metadata: Data())
        try session.updateGoal(Goal(id: goal.id, name: "A", target: .money(180)), original: goal, detachHead: false)
        try session.updateSavingItem(original: item, description: "W", monthlyAmount: 200)
        try session.claimGoal(session.goals[0])
        #expect(session.goals[0].isClaimed)
        #expect(session.data.currencyCode == nil)
        server.revision += 1
        server.data.items[0].monthlyAmount = 120
        try session.receive(server, metadata: Data())
        #expect(!session.goals[0].isClaimed)
    }
}

extension ReplicationTests {
    @Test func repeatedConcurrentWritesConverge() throws {
        let a = try AiteSession(store: AiteStore())
        let b = try AiteSession(store: AiteStore())
        try a.addSavingItem(description: "Base", monthlyAmount: 100)
        let first = try a.outgoing()
        try a.receive(first, metadata: Data(), sent: first)
        try b.receive(first, metadata: Data())
        for round in 1...24 {
            let (left, right) = round.isMultiple(of: 2) ? (a, b) : (b, a)
            try left.addGoal(Goal(name: "L\(round)", target: .money(30)))
            try right.addGoal(Goal(name: "R\(round)", target: .money(20)))
            if round.isMultiple(of: 3) { try left.removeGoal(left.goals[0]) }
            let accepted = try left.outgoing()
            try left.receive(accepted, metadata: Data(), sent: accepted)
            try right.receive(accepted, metadata: Data())
            let merged = try right.outgoing()
            try right.receive(merged, metadata: Data(), sent: merged)
            try left.receive(merged, metadata: Data())
            try left.receive(accepted, metadata: Data())
            #expect(left.data == right.data)
            #expect(!left.store.journal.pending && !right.store.journal.pending)
            #expect(left.goals.count == round * 2 - round / 3)
        }
    }
}

extension ReplicationTests {
    @Test func missingReadCannotOverrideNewerAcknowledgment() {
        #expect(PrivateSync.missingResult(zoneMissing: false, before: nil, current: 1) == .superseded)
        #expect(PrivateSync.missingResult(zoneMissing: true, before: 1, current: 2) == .superseded)
        #expect(PrivateSync.missingResult(zoneMissing: false, before: nil, current: nil) == .empty)
        #expect(PrivateSync.missingResult(zoneMissing: false, before: 1, current: 1) == .missing)
        #expect(PrivateSync.missingResult(zoneMissing: true, before: nil, current: nil) == .missing)
    }
}

extension ReplicationTests {
    @Test func concurrentLinkAndReorderRespectAcceptedReservation() throws {
        let p = Goal(name: "P", target: .money(100))
        let q = Goal(name: "Q", target: .money(50))
        let base = CloudSnapshot(data: AiteData(goals: [p, q]))
        var linked = base
        linked.data.goals[1].follows = p.id
        var moved = base
        moved.data.goals = [q, p]
        #expect(try linked.merging(moved, since: base).data.goals == linked.data.goals)
        #expect(try moved.merging(linked, since: base).data.goals == moved.data.goals)
    }
}

extension ReplicationTests {
    @Test func acceptedNewChildKeepsItsSlotDuringCompetingMove() throws {
        let p = Goal(name: "P", target: .money(100))
        let r = Goal(name: "R", target: .money(10))
        let q = Goal(name: "Q", target: .money(50))
        let x = Goal(name: "X", target: .money(25), follows: p.id)
        let base = CloudSnapshot(data: AiteData(goals: [p, r, q]))
        var server = base
        server.data.goals.insert(x, at: 1)
        var local = base
        local.data.goals = try base.data.goals.placing(q, at: .follows(p.id))
        let merged = try server.merging(local, since: base)
        #expect(merged.data.goals == [p, x, q, r])
    }
}

extension ReplicationTests {
    @Test func startupCreatesOnlyANewZoneAndIgnoresSupersededMissingResults() {
        for absentZone in [true, false] {
            #expect(PrivateSync.missingResult(zoneMissing: absentZone, before: nil, current: 1, starting: true) == .superseded)
            #expect(PrivateSync.missingResult(zoneMissing: absentZone, before: 1, current: 2, starting: true) == .superseded)
            #expect(PrivateSync.missingResult(zoneMissing: absentZone, before: 1, current: 1, starting: true) == .missing)
            #expect(PrivateSync.missingResult(zoneMissing: absentZone, before: nil, current: nil, starting: true) == .empty)
        }
    }
}

extension ReplicationTests {
    @Test func retryBeforeFetchKeepsTheAncestorForLaterEdits() throws {
        let session = try AiteSession(store: AiteStore())
        try session.addSavingItem(description: "Original", monthlyAmount: 100)
        let base = try session.outgoing()
        try session.receive(base, metadata: CloudSnapshot.metadata(base.record(metadata: nil)), sent: base)
        try session.updateSavingItem(original: session.savingItems[0], description: "First", monthlyAmount: 100)
        let (first, record) = try session.prepareAttempt()
        try session.updateSavingItem(original: session.savingItems[0], description: "Second", monthlyAmount: 100)
        let (retry, _) = try session.prepareAttempt()
        #expect(retry == first)
        try session.receive(first, metadata: CloudSnapshot.metadata(record))
        #expect(session.savingItems[0].description == "Second" && session.pending)
        let (latest, nextRecord) = try session.prepareAttempt()
        #expect(latest.data.items[0].description == "Second" && latest.revision == first.revision + 1)
        try session.receive(latest, metadata: CloudSnapshot.metadata(nextRecord), sent: latest)
        #expect(!session.pending && session.store.journal.inFlight == nil)
    }
}

extension ReplicationTests {
    @Test func visibleMacChecksBackOffAndStopWhenHidden() {
        var cadence = VisibleSyncCadence()
        #expect(cadence.handle(.visibility, visible: true) == .schedule(6))
        #expect(cadence.handle(.visibility, visible: true) == .keep)
        for delay in [12, 24, 48, 96, 192, 300, 300] {
            #expect(cadence.handle(.completed, visible: true) == .schedule(delay))
        }
        #expect(cadence.handle(.revision, visible: true) == .schedule(6))
        for _ in 1..<10 {
            #expect(cadence.handle(.completed, visible: true) == .schedule(6))
        }
        #expect(cadence.handle(.completed, visible: true) == .schedule(12))
        #expect(cadence.handle(.visibility, visible: false) == .cancel)
        #expect(cadence.handle(.push, visible: false) == .cancel)
        #expect(cadence.handle(.visibility, visible: true) == .schedule(6))
    }

    @Test func pushBurstsShareOneTrailingReadEvenAcrossAnOlderRevision() {
        var cadence = VisibleSyncCadence()
        #expect(cadence.handle(.visibility, visible: true) == .schedule(6))
        #expect(cadence.handle(.completed, visible: true) == .schedule(12))
        #expect(cadence.handle(.push, visible: true) == .schedule(1))
        #expect(cadence.handle(.push, visible: true) == .keep)
        #expect(cadence.handle(.revision, visible: true) == .keep)
        #expect(cadence.pendingPush)
        #expect(cadence.handle(.completed, visible: true) == .schedule(6))
        #expect(!cadence.pendingPush)
        #expect(cadence.handle(.push, visible: true) == .schedule(1))
        #expect(cadence.handle(.visibility, visible: false) == .cancel)
        #expect(!cadence.pendingPush)
    }
}

extension ReplicationTests {
    @Test func boundedFollowUpRequiresAnAdvancedBaseAndPendingEdits() {
        #expect(PrivateSync.needsFollowUp(attempt: 0, before: nil, after: 1, pending: true))
        #expect(PrivateSync.needsFollowUp(attempt: 0, before: 1, after: 2, pending: true))
        #expect(!PrivateSync.needsFollowUp(attempt: 1, before: 1, after: 2, pending: true))
        #expect(!PrivateSync.needsFollowUp(attempt: 0, before: 1, after: 1, pending: true))
        #expect(!PrivateSync.needsFollowUp(attempt: 0, before: 1, after: 2, pending: false))
    }

    @Test func conflictRecognitionNeverHidesOtherErrors() {
        let state = CloudSnapshot.id
        let other = CKRecord.ID(recordName: "other", zoneID: CloudSnapshot.zone)
        let record = CKRecord(recordType: "AiteState", recordID: state)
        let conflict = CKError(.serverRecordChanged, userInfo: [CKRecordChangedErrorServerRecordKey: record])
        func partial(_ failures: [AnyHashable: Error]) -> CKError {
            CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: failures])
        }
        #expect(PrivateSync.onlyStateConflict(conflict))
        // The baseline is captured before sending even if a read wins the race.
        #expect(PrivateSync.resolvedConflict(conflict, before: 1, acceptedConflict: 2))
        #expect(!PrivateSync.resolvedConflict(conflict, before: 2, acceptedConflict: 2))
        #expect(!PrivateSync.resolvedConflict(conflict, before: 1, acceptedConflict: nil))
        #expect(PrivateSync.onlyStateConflict(partial([CloudSnapshot.zone: partial([state: conflict])])))
        #expect(!PrivateSync.onlyStateConflict(partial([state: conflict, other: CKError(.quotaExceeded)])))
        #expect(!PrivateSync.onlyStateConflict(partial([other: conflict])))
        #expect(!PrivateSync.onlyStateConflict(partial([:])))
        #expect(!PrivateSync.onlyStateConflict(CKError(.networkUnavailable)))
        let delayed = CKError(.serverRecordChanged, userInfo: [
            CKErrorRetryAfterKey: 90.0, CKRecordChangedErrorServerRecordKey: record
        ])
        #expect(!PrivateSync.onlyStateConflict(delayed))
        #expect(!PrivateSync.onlyStateConflict(partial([state: delayed])))
    }
}
