import CloudKit
import CryptoKit
import Foundation
import Observation
#if os(macOS)
import AppKit
import Combine
private typealias PlatformApplication = NSApplication
#else
import UIKit
private typealias PlatformApplication = UIApplication
#endif

/// Each verified account has a separate store, including its pending writes.
/// No stored account name or email is needed.
@MainActor @Observable final class Workspace {
    private(set) var session: AiteSession?
    private(set) var failed = false
    private(set) var paused = false {
        didSet { if !paused { syncProblem = nil } }
    }
    enum SyncProblem { case oversized, missing, quota, unreadable, currency }
    private(set) var syncProblem: SyncProblem?

    func handleSyncFailure(_ error: Error) {
        paused = true
        switch error {
        case ReplicaError.currency: syncProblem = .currency
        case ReplicaError.tooLarge: syncProblem = .oversized
        case ReplicaError.missingRecord: syncProblem = .missing
        case ReplicaError.incompatible, ReplicaError.invalid: syncProblem = .unreadable
        case let error as CKError where error.code == .quotaExceeded: syncProblem = .quota
        default:
            if let delay = (error as? CKError)?.retryAfterSeconds {
                retryAfter = Date().addingTimeInterval(delay)
            }
            retryLater()
        }
    }
    var askingToCombine = false
    private var activeKey: String?
    private var account: CKRecord.ID?
    private var sync: PrivateSync?
    private var manual: Task<Void, Never>?
    private var retryAfter: Date?
    private var lookupAfter: Date?
    var refreshing: Bool { manual != nil }
    var syncInProgress: Bool { refreshing || connecting || sync?.working == true }
    var lastSynced: Date? { sync?.lastSynced }
    var canSync: Bool { supported && enabled && !connecting && !askingToCombine }

    func finishEditing() {
        session?.finishDateEdit()
        sync?.expedite()
    }

    func syncNow() async {
        guard canSync else { return }
        session?.finishDateEdit()
        if let manual { return await manual.value }
        let task = Task {
            guard !Task.isCancelled, canSync else { return }
            #if DEBUG
            if isolated, ProcessInfo.processInfo.arguments.contains("-testPullRefresh") {
                // UI fixture exercises the real merge path without an account or network.
                if let session, session.store.journal.base == nil {
                    let goal = Goal(name: "Refresh fixture", target: .money(50))
                    let snapshot = CloudSnapshot(revision: 1, data: AiteData(goals: [goal]))
                    do { try session.receive(snapshot, metadata: Data()) }
                    catch { handleSyncFailure(error) }
                }
                return
            }
            #endif
            if let sync {
                await sync.catchUp()
                guard self.sync === sync else { return }
            } else {
                await resolve()
            }
            guard !Task.isCancelled, canSync, !paused else { return }
            await sync?.sendPending()
        }
        manual = task
        await task.value
        if !task.isCancelled { manual = nil }
    }
    private var request = UUID()
    private var retry: Task<Void, Never>?
    let defaults: UserDefaults
    private let fixture: Bool
    private let isolated: Bool
    #if DEBUG
    var verifyTestAccount: (() async throws -> CKRecord.ID)?
    #endif
    private let choiceKey = "Aite.iCloudChoice.v1"
    private(set) var enabled = false
    private(set) var connecting = false
    var settingsPresented = false
    var unavailable = false
    var offer = false
    private var retained = "Local"
    private var approvedOwner: String?
    private var registered = false
    #if os(macOS)
    @ObservationIgnored private var accountChanges: AnyCancellable?
    #endif

    var supported: Bool {
        #if AITE_LOCAL_ONLY
        false
        #else
        true
        #endif
    }

    func offerIfNeeded() {
        guard supported, !enabled, !connecting, session != nil, hasLocalData,
              defaults.string(forKey: choiceKey) == nil else { return }
        remember(false, key: localKey)
        offer = true
    }

    private func remember(_ value: Bool, key: String) {
        defaults.set((value ? "on/" : "off/") + key, forKey: choiceKey)
        enabled = value
        retained = key
        approvedOwner = value ? key : nil
    }

    func disable() {
        manual?.cancel()
        manual = nil
        retryAfter = nil
        request = UUID()
        connecting = false
        offer = false
        askingToCombine = false
        retry?.cancel()
        retry = nil
        sync?.stop()
        sync = nil
        if registered { PlatformApplication.shared.unregisterForRemoteNotifications() }
        registered = false
        cloud = nil
        account = nil
        paused = false
        remember(false, key: activeKey ?? localKey)
    }

    func enable() async {
        guard supported, !connecting, !enabled else { return }
        session?.finishDateEdit()
        guard session?.dateDraft == nil else { return }
        remember(false, key: retained)
        unavailable = false
        connecting = true
        defer { connecting = false }
        await resolve(explicit: true)
    }
    private let directory: URL
    private let localKey = "Local"
    private var cloud: CKContainer?
    private var hasLocalData: Bool { session?.dateDraft != nil || session?.data != AiteData() }

    init(directory: URL = .applicationSupportDirectory, defaults: UserDefaults? = nil, fixture: Bool = false) {
        self.fixture = fixture
        #if DEBUG
        isolated = fixture || (defaults == nil && (ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil ||
                    ProcessInfo.processInfo.arguments.contains("-isolatedUI") ||
                    ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"))
        #else
        isolated = false
        #endif
        let defaults = defaults ?? (isolated ? UserDefaults(suiteName: UUID().uuidString)! : .standard)
        self.defaults = defaults
        self.directory = directory
        #if os(macOS)
        // Settings can outlive the main window.
        accountChanges = NotificationCenter.default.publisher(for: .CKAccountChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.resetAccount() }
        #endif
        if !isolated, let raw = defaults.string(forKey: choiceKey) {
            let parts = raw.split(separator: "/")
            if parts.count == 2, parts[1] == "Local" || (parts[1].count == 64 && parts[1].allSatisfy(\.isHexDigit)) {
                retained = String(parts[1])
                enabled = parts[0] == "on" && retained != localKey && supported
                approvedOwner = enabled ? retained : nil
            }
        }
    }

    static func key(_ owner: CKRecord.ID) -> String {
        SHA256.hash(data: Data(owner.recordName.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func open(_ key: String) throws -> AiteSession {
        if let session, activeKey == key { return session }
        #if os(macOS)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #else
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        #endif
        let url = directory.appending(path: "Aite-\(key).store")
        let store = try AiteStore(url: url)
        return try AiteSession(store: store)
    }

    func select(_ key: String) throws {
        if key == activeKey {
            if key == localKey, let binding = session?.store.journal.binding,
               account.map(Self.key) != binding {
                session = nil
                activeKey = nil
                askingToCombine = false
                throw ReplicaError.changedAccount
            }
            return
        }
        sync?.stop()
        sync = nil
        session = nil
        activeKey = nil
        let opened = try open(key)
        if key == localKey, let binding = opened.store.journal.binding,
           account.map(Self.key) != binding { throw ReplicaError.changedAccount }
        session = opened
        activeKey = key
        failed = false
    }

    func resetAccount() {
        guard enabled else {
            if connecting { disable() }
            return
        }
        let wasLocal = activeKey == localKey
        disable()
        remember(false, key: localKey)
        if !wasLocal {
            session = nil
            activeKey = nil
        }
        Task { await resolve() }
    }

    private func retryLater() {
        paused = true
        retry?.cancel()
        let delay = max(60, retryAfter?.timeIntervalSinceNow ?? 0, lookupAfter?.timeIntervalSinceNow ?? 0)
        retry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            self?.retry = nil
            await self?.resolve()
        }
    }

    private func verifiedOwner() async throws -> CKRecord.ID? {
        #if DEBUG
        if let verifyTestAccount { return try await verifyTestAccount() }
        #endif
        let container = cloud ?? CKContainer(identifier: "iCloud.mx.andar.Aite")
        cloud = container
        let status = try await container.accountStatus()
        if status == .noAccount || status == .restricted { return nil }
        guard status == .available, enabled || connecting else { throw ReplicaError.changedAccount }
        return try await container.userRecordID()
    }

    func resolve() async { await resolve(explicit: false) }

    private func resolve(explicit: Bool) async {
        guard !connecting || explicit else { return }
        let token = UUID()
        request = token
        retry?.cancel()
        retry = nil
        do {
            #if DEBUG
            if isolated {
                if explicit { unavailable = true }
                if session == nil {
                    let temporary = try AiteSession(store: AiteStore())
                    #if os(macOS)
                    if ProcessInfo.processInfo.arguments.contains("-testGardenPaging") {
                        let goals = (1...11).map { Goal(name: String($0), target: .money(1), isClaimed: true) }
                        try temporary.replaceGoals(goals)
                    }
                    #endif
                    if ProcessInfo.processInfo.arguments.contains("-testPullRefresh") {
                        enabled = true
                    }
                    session = temporary
                }
                return
            }
            #endif
            guard enabled || (connecting && explicit) else {
                try select(retained)
                return
            }
            #if AITE_LOCAL_ONLY
            try select(localKey)
            #else
            if let lookupAfter, lookupAfter > Date() {
                if explicit { unavailable = true } else { retryLater() }
                return
            }
            lookupAfter = nil
            let verified = try await verifiedOwner()
            guard request == token else { return }
            guard let owner = verified else {
                if explicit { unavailable = true; return }
                account = nil
                askingToCombine = false
                try select(localKey)
                paused = true
                return
            }
            let key = Self.key(owner)
            if let approvedOwner, approvedOwner != key { resetAccount(); return }
            if explicit && retained != localKey && retained != key {
                unavailable = true
                return
            }
            if let account, account != owner { resetAccount(); return }
            if let retryAfter, retryAfter > Date() {
                retryLater()
                return
            }
            retryAfter = nil
            let recovery = session == nil ? try open(localKey) : nil
            if let binding = recovery?.store.journal.binding, binding != key {
                if explicit { unavailable = true } else { resetAccount() }
                return
            }
            if explicit { remember(true, key: key) }
            account = owner
            if let recovery { try prepareLocalData(recovery, for: key) }
            if activeKey == localKey, let binding = session?.store.journal.binding, binding != key {
                try select(key)
            }
            if activeKey == localKey && hasLocalData {
                paused = true
                guard explicit, let local = session else { askingToCombine = true; return }
                try finishAdoption(from: local, into: key)
            }
            try select(key)
            paused = false
            if let sync { await sync.catchUp(); return }
            guard let session, sync == nil, enabled, let container = cloud else { return }
            PlatformApplication.shared.registerForRemoteNotifications()
            registered = true
            let transport = PrivateSync(session: session, container: container, owner: owner)
            sync = transport
            transport.accountChanged = { [weak self] in self?.resetAccount() }
            transport.failed = { [weak self, weak transport] error in
                guard let self, self.sync === transport else { return }
                self.sync = nil
                self.handleSyncFailure(error)
            }
            await transport.start()
            #endif
        } catch {
            guard request == token else { return }
            if case ReplicaError.currency = error { handleSyncFailure(error); return }
            if let delay = (error as? CKError)?.retryAfterSeconds {
                lookupAfter = Date().addingTimeInterval(delay)
            }
            if explicit && !enabled { unavailable = true; return }
            if !enabled { failed = true; return }
            // A lookup failure must never become a deletion or an upload.
            account = nil
            askingToCombine = false
            do { try select(localKey) } catch { failed = true }
            failed = session == nil
            retryLater()
        }
    }

    func stayLocal() {
        disable()
    }

    func combine() async {
        guard enabled, let owner = account, let local = session, activeKey == localKey else { return }
        let token = request
        do {
            let verified = try await verifiedOwner()
            guard request == token else { return }
            guard owner == verified, account == owner else { resetAccount(); return }
            let key = Self.key(owner)
            try finishAdoption(from: local, into: key)
            await resolve(explicit: connecting)
        } catch {
            guard request == token else { return }
            if case ReplicaError.currency = error { handleSyncFailure(error); return }
            if local.store.journal.binding != nil {
                account = nil
                do { try select(localKey) } catch { failed = true }
            }
            retryLater()
        }
    }

    private func prepareLocalData(_ local: AiteSession, for key: String) throws {
        if let binding = local.store.journal.binding {
            // Resume a previously authorized transfer before exposing its source
            // to edits. If already copied, stable identities make this a no-op.
            if binding == key { try finishAdoption(from: local, into: key) }
        } else if local.dateDraft != nil || local.data != AiteData() {
            session = local
            activeKey = localKey
        }
    }

    private func finishAdoption(from local: AiteSession, into key: String) throws {
        guard enabled, approvedOwner == key, account.map(Self.key) == key else {
            throw ReplicaError.changedAccount
        }
        local.finishDateEdit()
        guard local.dateDraft == nil else { throw ReplicaError.invalid }
        var binding = local.store.journal
        guard binding.binding == nil || binding.binding == key else { throw ReplicaError.changedAccount }
        binding.binding = key
        let destination = try open(key)
        let currency = try destination.data.combinedCurrency(with: local.data)
        try local.store.commit(local.data, journal: binding)
        try destination.change(adopting: true) { data in
            data.currencyCode = currency
            let excluded = destination.store.journal.retired
            let ids = Set(data.goals.map(\.id) + data.items.map(\.id)).union(excluded)
            data.goals += local.goals.filter { !ids.contains($0.id) }
            data.items += local.savingItems.filter { !ids.contains($0.id) }
            if data.start == nil { data.start = local.data.start }
            if data.garden == nil { data.garden = local.data.garden }
        }
        // Clear only after the account-scoped store is durable.
        try local.store.commit(AiteData(), journal: Journal())
        session = destination
        activeKey = key
        failed = false
    }
}
