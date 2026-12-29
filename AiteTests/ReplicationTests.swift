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
