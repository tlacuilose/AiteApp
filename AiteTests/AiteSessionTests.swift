import Foundation
import Testing
@testable import Aite

@MainActor struct AiteSessionTests {
    @Test func emptyGardenDoesNotChangeOrQueueAnUpload() throws {
        let session = try AiteSession(store: AiteStore())
        let initial = session.collection.snapshot
        try session.refresh(at: Date().addingTimeInterval(60))
        #expect(session.collection.snapshot == initial)
        #expect(!session.store.journal.pending && session.data.garden == nil)
    }

    @Test func conflictingAmountCannotOverwriteNewerValue() throws {
        let session = try AiteSession(store: AiteStore())
        try session.addSavingItem(description: "Work", monthlyAmount: 100)
        let original = session.savingItems[0]
        try session.updateSavingItem(original: original, description: "Work", monthlyAmount: 150)
        #expect(throws: GoalsServiceError.self) {
            try session.updateSavingItem(original: original, description: "Work", monthlyAmount: 120)
        }
        try session.updateSavingItem(original: original, description: "Salary", monthlyAmount: 100)
        #expect(session.savingItems[0].monthlyAmount == 150 && session.savingItems[0].description == "Salary")
    }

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
