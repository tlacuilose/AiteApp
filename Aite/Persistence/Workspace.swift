import CloudKit
import CryptoKit
import Foundation
import Observation
import UIKit

/// Each verified account has a separate store, including its pending writes.
/// No stored account name or email is needed.
@MainActor @Observable final class Workspace {
    private(set) var session: AiteSession?
    private(set) var failed = false
    private(set) var paused = false
    var askingToCombine = false
    private var activeKey: String?
    private var account: CKRecord.ID?
    private var sync: PrivateSync?
    private var request = UUID()
    private var retry: Task<Void, Never>?
    private let defaults: UserDefaults
    private let choiceKey = "Aite.iCloudChoice.v1"
    private(set) var enabled = false
    private(set) var connecting = false
    var unavailable = false
    var offer = false
    private var retained = "Local"
    private var approvedOwner: String?
    private var registered = false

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
        request = UUID()
        connecting = false
        askingToCombine = false
        retry?.cancel()
        retry = nil
        sync?.stop()
        sync = nil
        if registered { UIApplication.shared.unregisterForRemoteNotifications() }
        registered = false
        cloud = nil
        account = nil
        paused = false
        remember(false, key: activeKey ?? localKey)
    }

    func enable() async {
        guard supported, !connecting, !enabled else { return }
        connecting = true
        defer { connecting = false }
        await resolve(explicit: true)
    }
    private let directory: URL
    private let localKey = "Local"
    private var cloud: CKContainer?
    private var hasLocalData: Bool { session?.data != AiteData() }

    init(directory: URL = .applicationSupportDirectory, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.directory = directory
        if let raw = defaults.string(forKey: choiceKey) {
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
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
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
        guard enabled || connecting else { return }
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
        retry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(60)) } catch { return }
            self?.retry = nil
            await self?.resolve()
        }
    }

    func resolve(explicit: Bool = false) async {
        guard !connecting || explicit else { return }
        let token = UUID()
        request = token
        retry?.cancel()
        retry = nil
        do {
            #if DEBUG
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil ||
                ProcessInfo.processInfo.arguments.contains("-isolatedUI") {
                if session == nil { session = try AiteSession(store: AiteStore()) }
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
            let container = cloud ?? CKContainer(identifier: "iCloud.mx.andar.Aite")
            cloud = container
            let status = try await container.accountStatus()
            guard request == token else { return }
            if status == .noAccount || status == .restricted {
                if explicit { unavailable = true; return }
                account = nil
                askingToCombine = false
                try select(localKey)
                paused = true
                return
            }
            guard status == .available else { throw ReplicaError.changedAccount }
            let owner = try await container.userRecordID()
            guard request == token else { return }
            let key = Self.key(owner)
            if let approvedOwner, approvedOwner != key { resetAccount(); return }
            if explicit && retained != localKey && retained != key {
                unavailable = true
                return
            }
            if let account, account != owner { resetAccount(); return }
            if explicit { remember(true, key: key) }
            account = owner
            if session == nil {
                let local = try open(localKey)
                if local.data != AiteData() && (local.store.journal.binding == nil || local.store.journal.binding == key) {
                    session = local
                    activeKey = localKey
                }
            }
            if activeKey == localKey, let binding = session?.store.journal.binding, binding != key {
                try select(key)
            }
            if activeKey == localKey && hasLocalData {
                paused = true
                if explicit { await combine() }
                else { askingToCombine = true }
                return
            }
            try select(key)
            guard let session, sync == nil, enabled else { return }
            UIApplication.shared.registerForRemoteNotifications()
            registered = true
            let transport = PrivateSync(session: session, container: container, owner: owner)
            sync = transport
            transport.accountChanged = { [weak self] in self?.resetAccount() }
            transport.failed = { [weak self, weak transport] _ in
                guard let self, self.sync === transport else { return }
                self.sync = nil
                self.retryLater()
            }
            paused = false
            await transport.start()
            #endif
        } catch {
            guard request == token else { return }
            if explicit && !enabled { unavailable = true; return }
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
        guard enabled, let owner = account, let cloud, let local = session, activeKey == localKey else { return }
        let token = request
        do {
            let verified = try await cloud.userRecordID()
            guard request == token, owner == verified, account == owner else { return }
            let key = Self.key(owner)
            var binding = local.store.journal
            guard binding.binding == nil || binding.binding == key else { throw ReplicaError.changedAccount }
            binding.binding = key
            let destination = try open(key)
            try local.store.commit(local.data, journal: binding)
            try destination.change { data in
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
            await resolve(explicit: connecting)
        } catch {
            guard request == token else { return }
            if local.store.journal.binding != nil {
                account = nil
                do { try select(localKey) } catch { failed = true }
            }
            retryLater()
        }
    }
}
