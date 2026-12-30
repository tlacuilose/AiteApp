import Foundation
import SwiftData

enum AiteSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [GoalRow.self, ItemRow.self, Workspace.self] }

    @Model final class GoalRow {
        @Attribute(.unique) var id: UUID
        var position: Int
        var name: String
        var amount: Double?
        var days: Int = 0
        var weeks: Int = 0
        var months: Int = 0
        var years: Int = 0
        var claimed: Bool
        var credit: Bool
        var estimate: Bool
        var follows: UUID?
        init(_ goal: Goal, at index: Int) {
            id = goal.id
            name = goal.name
            position = index
            claimed = goal.isClaimed
            credit = goal.isCredit
            estimate = goal.showsEstimatedCompletionDate
            follows = goal.follows
            switch goal.target {
            case .money(let value): amount = value
            case .timeframe(let d, let w, let m, let y):
                days = d
                weeks = w
                months = m
                years = y
            }
        }
        var value: Goal {
            Goal(id: id, name: name, target: amount.map(GoalTarget.money)
                ?? .timeframe(days: days, weeks: weeks, months: months, years: years),
                 isClaimed: claimed, isCredit: credit,
                 showsEstimatedCompletionDate: estimate, follows: follows)
        }
    }

    @Model final class ItemRow {
        @Attribute(.unique) var id: UUID
        var position: Int
        var label: String
        var amount: Double
        init(_ item: SavingItem, at index: Int) {
            id = item.id
            position = index
            label = item.description
            amount = item.monthlyAmount
        }
        var value: SavingItem { SavingItem(id: id, description: label, monthlyAmount: amount) }
    }

    @Model final class Workspace {
        @Attribute(.unique) var key: String = "primary"
        var start: Date?
        var garden: Data?
        var journal: Data
        init(journal: Data) { self.journal = journal }
    }
}

/// The delta from the accepted base to the typed rows is the durable, coalesced outbox.
struct Journal: Codable, Equatable, Sendable {
    var claims: [UUID: ClaimInputs] = [:]
    // A durable, device-local picker draft. Never encoded into CloudSnapshot.
    var dateDraft: Date?
    var currencyCode: String?
    var binding: String?
    var lastReceipt: UUID?
    var inFlight: CloudSnapshot?
    var base: CloudSnapshot?
    var metadata: Data?
    var engine: Data?
    var pending = false
    var version = UUID()
    var generations: [UUID: UUID] = [:]
    var retired = Set<UUID>()
    var epoch = UUID()
}

/// One context per active workspace. Synchronous editor saves return only after
/// committing. No network awaits or live model objects cross this boundary.
@MainActor final class AiteStore {
    private typealias V1 = AiteSchemaV1
    private let context: ModelContext
    #if DEBUG
    var beforeSave: (() throws -> Void)?
    #endif
    private(set) var data: AiteData
    private(set) var journal: Journal

    init(url: URL? = nil) throws {
        let schema = Schema(versionedSchema: V1.self)
        let config: ModelConfiguration
        if let url {
            config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        }
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)
        context.autosaveEnabled = false
        self.context = context
        let goals = try context.fetch(FetchDescriptor<V1.GoalRow>(sortBy: [SortDescriptor(\.position)]))
        let items = try context.fetch(FetchDescriptor<V1.ItemRow>(sortBy: [SortDescriptor(\.position)]))
        let roots = try context.fetch(FetchDescriptor<V1.Workspace>())
        guard roots.count <= 1, !roots.isEmpty || (goals.isEmpty && items.isEmpty) else {
            throw ReplicaError.invalid
        }
        let root = roots.first
        journal = try root.map { try PropertyListDecoder().decode(Journal.self, from: $0.journal) } ?? Journal()
        data = AiteData(goals: goals.map(\.value), items: items.map(\.value),
                        start: root?.start, garden: root?.garden, currencyCode: journal.currencyCode)
        try CloudSnapshot(data: data, retired: journal.retired).validate()
    }

    func commit(_ next: AiteData, journal checkpoint: Journal) throws {
        var checkpoint = checkpoint
        checkpoint.currencyCode = next.currencyCode
        guard next != data || checkpoint != journal else { return }
        try CloudSnapshot(data: next, retired: checkpoint.retired).validate()
        let bytes = try PropertyListEncoder().encode(checkpoint)
        do {
            if next.goals != data.goals {
                let rows = try context.fetch(FetchDescriptor<V1.GoalRow>())
                let ids = Set(next.goals.map(\.id))
                for row in rows where !ids.contains(row.id) { context.delete(row) }
                let existing = Dictionary(uniqueKeysWithValues: rows.filter { ids.contains($0.id) }.map { ($0.id, $0) })
                for (index, goal) in next.goals.enumerated() {
                    if let row = existing[goal.id] {
                        if row.position != index { row.position = index }
                        guard row.value != goal else { continue }
                        let replacement = V1.GoalRow(goal, at: index)
                        row.name = goal.name
                        row.amount = replacement.amount
                        row.days = replacement.days
                        row.weeks = replacement.weeks
                        row.months = replacement.months
                        row.years = replacement.years
                        row.credit = goal.isCredit
                        row.claimed = goal.isClaimed
                        row.follows = goal.follows
                        row.estimate = goal.showsEstimatedCompletionDate
                    } else { context.insert(V1.GoalRow(goal, at: index)) }
                }
            }
            if next.items != data.items {
                let rows = try context.fetch(FetchDescriptor<V1.ItemRow>())
                let ids = Set(next.items.map(\.id))
                let existing = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
                for row in rows where !ids.contains(row.id) { context.delete(row) }
                for (index, item) in next.items.enumerated() {
                    if let row = existing[item.id] {
                        if row.position != index { row.position = index }
                        if row.value != item {
                            row.label = item.description
                            row.amount = item.monthlyAmount
                        }
                    } else { context.insert(V1.ItemRow(item, at: index)) }
                }
            }
            let root: V1.Workspace
            if let current = try context.fetch(FetchDescriptor<V1.Workspace>()).first {
                root = current
            } else {
                root = V1.Workspace(journal: bytes)
                context.insert(root)
            }
            root.start = next.start
            root.garden = next.garden
            root.journal = bytes
            #if DEBUG
            try beforeSave?()
            #endif
            try context.save()
            data = next
            journal = checkpoint
        } catch {
            context.rollback()
            throw error
        }
    }
}
