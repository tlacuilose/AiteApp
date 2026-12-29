import CloudKit
import CryptoKit
import Foundation
import Observation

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
    private var declined = false
    private let directory: URL
    private let defaults: UserDefaults
    private let localKey = "Local"
    private var cloud: CKContainer?
    private var hasLocalData: Bool { session?.data != AiteData() }

    init(directory: URL = .applicationSupportDirectory, defaults: UserDefaults = .standard) {
        self.directory = directory
        self.defaults = defaults
    }

    static func key(_ owner: CKRecord.ID) -> String {
        SHA256.hash(data: Data(owner.recordName.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private var identity: Data? {
        guard let token = FileManager.default.ubiquityIdentityToken else { return nil }
        return try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true)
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
        guard key != activeKey else { return }
        sync?.stop()
        sync = nil
        session = nil
        activeKey = nil
        let opened = try open(key)
        session = opened
        activeKey = key
        failed = false
    }

    func resetAccount() {
        request = UUID()
        sync?.stop()
        sync = nil
        session = nil
        activeKey = nil
        account = nil
        declined = false
        askingToCombine = false
        defaults.removeObject(forKey: "verifiedIdentity")
        defaults.removeObject(forKey: "verifiedWorkspace")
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

    func resolve() async {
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
            #if AITE_LOCAL_ONLY
            try select(localKey)
            #else
            if let activeKey, activeKey != localKey,
               let previous = defaults.data(forKey: "verifiedIdentity"), previous != identity {
                resetAccount()
                return
            }
            let container = cloud ?? CKContainer(identifier: "iCloud.mx.andar.Aite")
            cloud = container
            if session == nil {
                if let identity, identity == defaults.data(forKey: "verifiedIdentity"),
                   let cached = defaults.string(forKey: "verifiedWorkspace") {
                    try select(cached)
                } else {
                    try select(localKey)
                }
            }
            let status = try await container.accountStatus()
            guard request == token else { return }
            if status == .noAccount || status == .restricted {
                defaults.removeObject(forKey: "verifiedIdentity")
                defaults.removeObject(forKey: "verifiedWorkspace")
                account = nil
                try select(localKey)
                paused = true
                return
            }
            guard status == .available else { retryLater(); return }
            let owner = try await container.userRecordID()
            guard request == token else { return }
            let key = Self.key(owner)
            if let account, account != owner { resetAccount(); return }
            account = owner
            if activeKey == localKey, let binding = session?.store.journal.binding, binding != key {
                try select(key)
            }
            if activeKey == localKey && hasLocalData {
                if !declined { askingToCombine = true }
                paused = true
                return
            }
            try select(key)
            defaults.set(identity, forKey: "verifiedIdentity")
            defaults.set(key, forKey: "verifiedWorkspace")
            guard let session, sync == nil else { return }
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
            failed = session == nil
            retryLater()
        }
    }

    func stayLocal() {
        declined = true
        askingToCombine = false
    }

    func combine() async {
        guard let owner = account, let cloud, let local = session, activeKey == localKey else { return }
        let token = request
        do {
            let verified = try await cloud.userRecordID()
            guard request == token, owner == verified, account == owner else { return }
            let key = Self.key(owner)
            var binding = local.store.journal
            guard binding.binding == nil || binding.binding == key else { throw ReplicaError.changedAccount }
            binding.binding = key
            try local.store.commit(local.data, journal: binding)
            let destination = try open(key)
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
            await resolve()
        } catch { retryLater() }
    }
}
