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
    private let localKey = "Local"
    private var cloud: CKContainer?
    private var hasLocalData: Bool { session?.data != AiteData() }

    init(directory: URL = .applicationSupportDirectory) {
        self.directory = directory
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
        request = UUID()
        sync?.stop()
        sync = nil
        session = nil
        activeKey = nil
        account = nil
        declined = false
        askingToCombine = false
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
            let container = cloud ?? CKContainer(identifier: "iCloud.mx.andar.Aite")
            cloud = container
            let status = try await container.accountStatus()
            guard request == token else { return }
            if status == .noAccount || status == .restricted {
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
            if let account, account != owner { resetAccount(); return }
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
                if !declined { askingToCombine = true }
                paused = true
                return
            }
            try select(key)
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
            // A lookup failure must never become a deletion or an upload.
            account = nil
            askingToCombine = false
            do { try select(localKey) } catch { failed = true }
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
            await resolve()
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
