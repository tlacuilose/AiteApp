import CloudKit
import Foundation
import Testing
@testable import Aite

@MainActor struct PrivacyTests {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let suite = UUID().uuidString

    func workspace() -> Workspace {
        Workspace(directory: directory, defaults: UserDefaults(suiteName: suite)!)
    }

    func cleanup() {
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: directory)
    }

    @Test func defaultOffDeclineIsDurable() async throws {
        defer { cleanup() }
        let first = workspace()
        await first.resolve()
        #expect(!first.enabled && !first.paused)
        first.offerIfNeeded()
        #expect(!first.offer)
        try first.session?.addSavingItem(description: "Work", monthlyAmount: 30)
        first.offerIfNeeded()
        #expect(first.offer)
        first.stayLocal()
        let second = workspace()
        await second.resolve()
        second.offerIfNeeded()
        #expect(!second.enabled && !second.offer)
        #expect(second.session?.savingItems.first?.monthlyAmount == 30)
    }

    @Test func disableKeepsAccountCopyAndPendingEdits() async throws {
        defer { cleanup() }
        let owner = Workspace.key(CKRecord.ID(recordName: "test"))
        let first = workspace()
        try first.select(owner)
        try first.session?.addSavingItem(description: "Bus", monthlyAmount: 25)
        first.disable()
        try first.session?.addGoal(Goal(name: "Trip", target: .money(40)))
        let second = workspace()
        await second.resolve()
        second.resetAccount()
        #expect(!second.enabled && !second.paused)
        #expect(second.session?.savingItems.first?.description == "Bus")
        #expect(second.session?.goals.first?.name == "Trip")
    }

    @Test func disabledWhileVerifyingDoesNotResume() async throws {
        defer { cleanup() }
        let w = workspace()
        var checks = 0
        w.verifyTestAccount = {
            checks += 1
            w.disable()
            return CKRecord.ID(recordName: "test")
        }
        await w.resolve()
        #expect(checks == 0)
        await w.enable()
        #expect(checks == 1 && !w.enabled && !w.connecting)
        await w.resolve()
        #expect(checks == 1 && !workspace().enabled)
    }
}

extension PrivacyTests {
    @Test func optInDisableAndReenableRespectOriginalOwner() async throws {
        defer { cleanup() }
        let owner = CKRecord.ID(recordName: "owner")
        let w = workspace()
        await w.resolve()
        try w.session?.addSavingItem(description: "Work", monthlyAmount: 100)
        w.verifyTestAccount = { owner }
        await w.enable()
        #expect(w.enabled && w.session?.monthlySavings == 100)
        w.disable()
        try w.session?.addSavingItem(description: "Extra", monthlyAmount: 10)
        let reopened = workspace()
        await reopened.resolve()
        #expect(!reopened.enabled && reopened.session?.monthlySavings == 110)
        reopened.verifyTestAccount = { CKRecord.ID(recordName: "other") }
        await reopened.enable()
        #expect(!reopened.enabled && reopened.unavailable)
        reopened.verifyTestAccount = { owner }
        await reopened.enable()
        #expect(reopened.enabled && reopened.session?.monthlySavings == 110)
    }

    @Test func interruptedAdoptionCompletesBeforeEditing() async throws {
        defer { cleanup() }
        let owner = CKRecord.ID(recordName: "original")
        let first = workspace()
        await first.resolve()
        let local = try #require(first.session)
        try local.addGoal(Goal(name: "Bike", target: .money(250)))
        var binding = local.store.journal
        binding.binding = Workspace.key(owner)
        try local.store.commit(local.data, journal: binding)
        let recovering = workspace()
        await recovering.resolve()
        #expect(recovering.failed && recovering.session == nil)
        recovering.verifyTestAccount = { CKRecord.ID(recordName: "other") }
        await recovering.enable()
        #expect(!recovering.enabled && recovering.unavailable && recovering.session == nil)
        #expect(!workspace().enabled && local.goals.count == 1)
        recovering.verifyTestAccount = { owner }
        await recovering.enable()
        #expect(recovering.enabled && !recovering.unavailable && !recovering.failed)
        #expect(recovering.session?.goals.count == 1)
        #expect(recovering.session?.goals.first?.id == local.goals.first?.id)
        let relaunched = workspace()
        relaunched.verifyTestAccount = { owner }
        await relaunched.resolve()
        #expect(relaunched.session?.goals.count == 1 && !relaunched.askingToCombine)
    }
}

extension PrivacyTests {
    @Test func syncFailuresRetainLocalWorkAndGiveSpecificGuidance() async throws {
        defer { cleanup() }
        let w = workspace()
        await w.resolve()
        try w.session?.addSavingItem(description: "Work", monthlyAmount: 30)
        w.verifyTestAccount = { CKRecord.ID(recordName: "test") }
        await w.enable()
        for (error, expected) in [(ReplicaError.tooLarge, Workspace.SyncProblem.oversized),
                                  (.missingRecord, .missing), (.invalid, .unreadable),
                                  (.incompatible, .unreadable)] {
            w.handleSyncFailure(error)
            #expect(w.paused && w.syncProblem == expected)
            #expect(w.session?.monthlySavings == 30)
        }
        w.handleSyncFailure(CKError(.quotaExceeded))
        #expect(w.syncProblem == .quota)
        let malformed = CKRecord(recordType: "AiteState", recordID: CloudSnapshot.id)
        malformed.encryptedValues["payload"] = Data([0xff]) as NSData
        do {
            _ = try CloudSnapshot.read(malformed)
            Issue.record("Accepted a malformed snapshot")
        } catch {
            w.handleSyncFailure(error)
            #expect(w.syncProblem == .unreadable && w.session?.monthlySavings == 30)
        }
        w.disable()
        #expect(!w.paused && w.syncProblem == nil && w.session?.monthlySavings == 30)
    }
}

extension PrivacyTests {
    @Test func onlyVerifiedOwnerSignInCanContinueSync() {
        let owner = CKRecord.ID(recordName: "owner")
        let other = CKRecord.ID(recordName: "other")
        #expect(PrivateSync.matchesSignIn(.signIn(currentUser: owner), owner: owner))
        #expect(!PrivateSync.matchesSignIn(.signIn(currentUser: other), owner: owner))
        #expect(!PrivateSync.matchesSignIn(.signOut(previousUser: owner), owner: owner))
        #expect(!PrivateSync.matchesSignIn(.switchAccounts(previousUser: owner, currentUser: other), owner: owner))
        #expect(!PrivateSync.matchesSignIn(.switchAccounts(previousUser: other, currentUser: owner), owner: owner))
    }
}

extension PrivacyTests {
    @Test func adoptingLegacyAmountsDoesNotGuessCurrency() async throws {
        defer { cleanup() }
        let w = workspace()
        await w.resolve()
        let local = try #require(w.session)
        let legacy = AiteData(items: [SavingItem(description: "Work", monthlyAmount: 90)])
        try local.publish(legacy, checkpoint: Journal())
        w.verifyTestAccount = { CKRecord.ID(recordName: "owner") }
        await w.enable()
        let adopted = try #require(w.session)
        #expect(local !== adopted && adopted.data == legacy)
        #expect(adopted.pending)
    }
}

extension PrivacyTests {
    @Test func manualRefreshNeverEnablesCloudOrDrainsLocalEdits() async throws {
        defer { cleanup() }
        let w = workspace()
        await w.resolve()
        try w.session?.addSavingItem(description: "Test", monthlyAmount: 10)
        var checks = 0
        w.verifyTestAccount = { checks += 1; return CKRecord.ID(recordName: "unused") }
        await w.syncNow()
        #expect(checks == 0 && !w.enabled && !w.refreshing)
        #expect(w.session?.pending == true && w.session?.monthlySavings == 10)
    }
}

extension PrivacyTests {
    @Test func backoffStillVerifiesOwner() async throws {
        defer { cleanup() }
        let w = workspace()
        await w.resolve()
        w.verifyTestAccount = { CKRecord.ID(recordName: "first") }
        await w.enable()
        try w.session?.addSavingItem(description: "Test", monthlyAmount: 90)
        w.handleSyncFailure(CKError(.requestRateLimited, userInfo: [CKErrorRetryAfterKey: 120.0]))
        w.verifyTestAccount = { CKRecord.ID(recordName: "second") }
        await w.syncNow()
        #expect(!w.enabled && w.session?.monthlySavings != 90)
    }
}

extension PrivacyTests {
    @Test func throttledLookupHidesBoundDataAndPreventsManualRetry() async throws {
        defer { cleanup() }
        let w = workspace()
        await w.resolve()
        w.verifyTestAccount = { CKRecord.ID(recordName: "first") }
        await w.enable()
        try w.session?.addSavingItem(description: "Test", monthlyAmount: 90)
        var checks = 0
        w.verifyTestAccount = {
            checks += 1
            throw CKError(.requestRateLimited, userInfo: [CKErrorRetryAfterKey: 120.0])
        }
        await w.resolve()
        await w.syncNow()
        #expect(w.paused && checks == 1 && w.session?.monthlySavings != 90)
    }
}

extension PrivacyTests {
    @Test func draftAloneRequiresAdoptionConsent() async throws {
        defer { cleanup() }
        let w = workspace()
        await w.resolve()
        let owner = CKRecord.ID(recordName: "first")
        w.verifyTestAccount = { owner }
        await w.enable()
        w.verifyTestAccount = { throw CKError(.networkUnavailable) }
        await w.resolve()
        let local = try #require(w.session)
        try local.editStartDate(Date().addingTimeInterval(-300))
        w.verifyTestAccount = { owner }
        await w.resolve()
        #expect(w.askingToCombine && w.session === local)
    }
}

extension PrivacyTests {
    @Test func combiningDoesNotDeductAClaimBasedOnRejectedLocalDate() async throws {
        defer { cleanup() }
        let w = workspace()
        let owner = CKRecord.ID(recordName: "original")
        await w.resolve()
        w.verifyTestAccount = { owner }
        await w.enable()
        let start = Date()
        try w.session?.updateSavingsStartDate(start)
        w.verifyTestAccount = { throw CKError(.networkUnavailable) }
        await w.resolve()
        let local = try #require(w.session)
        try local.updateSavingsStartDate(start.addingTimeInterval(-2 * Utils.secondsInMonth))
        try local.addSavingItem(description: "Work", monthlyAmount: 100)
        let bike = Goal(name: "Bike", target: .money(100))
        try local.addGoal(bike)
        try local.claimGoal(bike)
        #expect(local.goals.first?.isClaimed == true)
        w.verifyTestAccount = { owner }
        await w.resolve()
        #expect(w.askingToCombine)
        w.askingToCombine = false
        await w.combine()
        let result = try #require(w.session)
        #expect(result !== local && result.savingsStartDate == start)
        #expect(result.goals == [bike] && result.monthlySavings == 100)
        #expect(result.savings.availableSavings >= 0 && result.pending)
    }
}
