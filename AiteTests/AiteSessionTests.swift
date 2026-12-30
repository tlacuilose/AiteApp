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

extension AiteSessionTests {
    @Test func dateDraftProtectsCreditAndDebounces() async throws {
        let s = try AiteSession(store: AiteStore())
        try s.addSavingItem(description: "Work", monthlyAmount: 100)
        try s.addGoal(Goal(name: "Test", target: .money(70), isCredit: true))
        let initial = Date().addingTimeInterval(-120)
        try s.updateSavingsStartDate(initial)
        var commits = 0
        s.didCommit = { commits += 1 }
        try s.editStartDate(Date().addingTimeInterval(-2 * Utils.secondsInMonth))
        #expect(try s.outgoing().data.start == initial)
        #expect(!s.goals[0].isClaimed && s.store.journal.dateDraft != nil)
        let final = initial.addingTimeInterval(-60)
        try s.editStartDate(final)
        #expect(commits == 0)
        try await Task.sleep(for: .milliseconds(1300))
        #expect(commits == 1 && s.data.start == final)
        #expect(!s.goals[0].isClaimed && s.store.journal.dateDraft == nil)
    }

    @Test func interruptedDateDraftRecoversAndDismissalCommitsOnce() throws {
        let store = try AiteStore()
        let date = Date().addingTimeInterval(-3600)
        do {
            let first = try AiteSession(store: store)
            try first.editStartDate(date)
        }
        let reopened = try AiteSession(store: store)
        #expect(reopened.data.start == date && reopened.pending)
        var commits = 0
        reopened.didCommit = { commits += 1 }
        try reopened.editStartDate(date.addingTimeInterval(-60))
        reopened.finishDateEdit()
        reopened.finishDateEdit()
        #expect(commits == 1 && reopened.dateDraft == nil)
    }
}

extension AiteSessionTests {
    @Test func concurrentSavingsEditUsesNewDateBeforeClaimingCredit() throws {
        let s = try AiteSession(store: AiteStore())
        try s.updateSavingsStartDate(Date().addingTimeInterval(-2 * Utils.secondsInMonth))
        try s.addGoal(Goal(name: "Test", target: .money(50), isCredit: true))
        let recent = Date().addingTimeInterval(-120)
        try s.editStartDate(recent)
        try s.addSavingItem(description: "Work", monthlyAmount: 100)
        #expect(s.data.start == recent && s.dateDraft == nil)
        #expect(!s.goals[0].isClaimed)
    }
}
