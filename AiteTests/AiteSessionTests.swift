import Foundation
import Testing
@testable import Aite

@MainActor struct AiteSessionTests {
    @Test func exactZeroAndStaleRename() throws {
        let store = try AiteStore()
        let original = Goal(name: "A", target: .money(100), isCredit: true)
        let data = AiteData(goals: [original], items: [SavingItem(description: "Work", monthlyAmount: 100)],
                            start: Date(timeIntervalSinceReferenceDate: 0))
        try store.commit(data, journal: Journal())
        let session = try AiteSession(store: store, now: Date(timeIntervalSinceReferenceDate: Utils.secondsInMonth))
        #expect(session.savings.availableSavings == 0)
        #expect(session.goals[0].isClaimed)
        let renamed = Goal(id: original.id, name: "B", target: original.target, isCredit: true)
        try session.updateGoal(renamed, original: original, detachHead: false)
        #expect(session.goals[0].name == "B" && session.goals[0].isClaimed)
        try session.undoClaimGoal(session.goals[0])
        #expect(!session.goals[0].isClaimed && !session.goals[0].isCredit)
        let journal = store.journal
        try session.refresh()
        #expect(journal == store.journal)
        #expect(throws: SavingsServiceError.self) { try session.addSavingItem(description: "", monthlyAmount: 1) }
        #expect(session.data == store.data && journal == store.journal)
    }
}
