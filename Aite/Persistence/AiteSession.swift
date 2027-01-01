import CanopyKit
import Foundation
import Observation

extension AiteData {
    func validate() throws {
        if let currencyCode, !Locale.Currency(currencyCode).isISOCurrency { throw ReplicaError.invalid }
        try goals.validateSequences()
        for goal in goals {
            switch goal.target {
            case .money(let amount):
                guard amount.isFinite, amount >= 0 else { throw GoalsServiceError.negativeValue }
            case .timeframe(let d, let w, let m, let y):
                guard !goal.isCredit && !goal.isClaimed else { throw GoalsServiceError.invalidCreditTarget }
                guard min(d, w, m, y) >= 0 else { throw GoalsServiceError.negativeValue }
                guard max(d, w, m, y) <= GoalTarget.timeframeComponentRange.upperBound else {
                    throw ReplicaError.invalid
                }
            }
        }
        for item in items {
            guard !item.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw SavingsServiceError.descriptionRequired
            }
            guard item.description.count <= SavingItem.maxDescriptionLength else {
                throw SavingsServiceError.descriptionTooLong
            }
            guard item.monthlyAmount.isFinite, item.monthlyAmount >= 0 else {
                throw SavingsServiceError.negativeAmount
            }
        }
    }
}

@MainActor @Observable final class AiteSession {
    let store: AiteStore
    private(set) var pending = false
    private(set) var data: AiteData
    private(set) var savings: SavingsViewModel
    private(set) var collection: GardenCollection
    private let emptyGarden = GardenCollection([])
    @ObservationIgnored var didCommit: (() -> Void)?
    var goals: [Goal] { data.goals }
    var savingItems: [SavingItem] { data.items }
    var savingsStartDate: Date? { data.start }
    private(set) var dateDraft: Date?
    var dateError: String?
    var allocationFeedback: AllocationFeedback?
    @ObservationIgnored private var dateTask: Task<Void, Never>?

    func editStartDate(_ date: Date) throws {
        guard date <= Date() else { throw SavingsServiceError.futureStartDate }
        var checkpoint = store.journal
        checkpoint.dateDraft = date == data.start ? nil : date
        try store.commit(data, journal: checkpoint)
        dateDraft = checkpoint.dateDraft
        dateTask?.cancel()
        guard dateDraft != nil else { return }
        dateTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            self?.finishDateEdit()
        }
    }

    func finishDateEdit() {
        dateTask?.cancel()
        dateTask = nil
        guard let dateDraft else { return }
        do {
            try updateSavingsStartDate(dateDraft)
            dateError = nil
        } catch { dateError = error.localizedDescription }
    }
    var monthlySavings: Double { savings.monthlySavings }

    init(store: AiteStore, now: Date = Date()) throws {
        self.store = store
        data = store.data
        savings = SavingsViewModel(store.data, at: now)
        collection = emptyGarden
        if let date = store.journal.dateDraft {
            dateDraft = date
            finishDateEdit()
            if dateDraft != nil { try refresh(at: now) }
        } else {
            try refresh(at: now)
        }
    }

    func refresh(at now: Date = Date()) throws {
        try publish(data, checkpoint: store.journal, at: now)
    }

    /// Reconcile only complete states. Display time changes alone never dirty the store.
    func publish(_ input: AiteData, checkpoint: Journal, at now: Date = Date()) throws {
        var next = input
        try next.validate()
        let balance = SavingsViewModel(next, at: now)
        let editingDate = checkpoint.dateDraft != nil && next.start == data.start
        var automatic: [Goal] = []
        if !editingDate && next.start != nil && balance.availableSavings >= 0 {
            for i in next.goals.indices {
                if next.goals[i].autoClaimIfCovered(availableSavings: balance.availableSavings) {
                    automatic.append(next.goals[i])
                }
            }
        }
        let rows = GoalRowModel.rows(next.goals, savings: balance, now: now)
        let garden = rows.isEmpty && next.garden == nil
            ? emptyGarden
            : GardenCollection(rows.map(\.gardenEntry), snapshot: next.garden ?? emptyGarden.snapshot)
        if next.garden != nil || !rows.isEmpty {
            guard let bytes = garden.snapshot else { throw ReplicaError.incompatible }
            next.garden = bytes
        }
        var journal = checkpoint
        // A newer accepted remote date wins a concurrent picker edit.
        if next.start != data.start { journal.dateDraft = nil }
        let previousClaims = Set(data.goals.filter {
            $0.isClaimed && store.journal.generations[$0.id] == journal.generations[$0.id]
        }.map(\.id))
        let acceptedClaims = Set((journal.base?.data.goals ?? []).filter {
            $0.isClaimed && journal.base?.generations[$0.id] == journal.generations[$0.id]
        }.map(\.id))
        let outstanding = Set(next.goals.filter(\.isClaimed).map(\.id)).subtracting(acceptedClaims)
        journal.claims = journal.claims.filter { outstanding.contains($0.key) }
        for id in outstanding.subtracting(previousClaims) {
            journal.claims[id] = ClaimInputs(next, base: journal.base?.data)
        }
        if next != input {
            journal.pending = true
            journal.version = UUID()
        }
        try store.commit(next, journal: journal)
        dateDraft = journal.dateDraft
        pending = journal.pending
        if data != next {
            allocationFeedback = nil
            data = next
        }
        if !automatic.isEmpty {
            allocationFeedback = AllocationFeedback(goal: automatic.count == 1 ? automatic.first : nil, automatic: true)
        }
        savings = balance
        collection = garden
        if journal.pending && journal.version != checkpoint.version { didCommit?() }
    }

    func change(adopting: Bool = false, _ edit: (inout AiteData) throws -> Void) throws {
        var next = data
        try edit(&next)
        guard next != data else { return }
        // A concurrent committed edit must not be evaluated or sent using
        // the previous date. Apply both in the same financial transaction.
        if let dateDraft, next.start == data.start {
            guard dateDraft <= Date() else { throw SavingsServiceError.futureStartDate }
            next.start = dateDraft
        }
        // Only a new workspace has an unambiguous first currency. A legacy
        // balance cannot acquire a currency from an unrelated edit.
        if !adopting, next.currencyCode == nil, !data.hasMoney, next.hasMoney {
            next.currencyCode = Locale.current.currency?.identifier ?? "USD"
        }
        var journal = store.journal
        let ids = Set(next.goals.map(\.id) + next.items.map(\.id))
        journal.retired.formUnion(Set(goals.map(\.id) + savingItems.map(\.id)).subtracting(ids))
        let previous = Dictionary(uniqueKeysWithValues: goals.map { ($0.id, $0) })
        for goal in next.goals {
            let old = previous[goal.id]
            if goal.target != old?.target || goal.isCredit != old?.isCredit ||
                (old?.isClaimed == true && !goal.isClaimed) {
                journal.generations[goal.id] = UUID()
            }
        }
        journal.pending = true
        journal.version = UUID()
        try publish(next, checkpoint: journal)
        if store.journal.version == journal.version { didCommit?() }
    }

    func checkDraftCurrency(_ original: String?) throws {
        guard original == (data.currencyCode ?? Locale.current.currency?.identifier ?? "USD") else {
            throw DraftError.currencyChanged
        }
    }

    enum DraftError: LocalizedError {
        case currencyChanged
        var errorDescription: String? {
            String(localized: "The plan’s currency changed. Reopen the editor and check the amount.")
        }
    }

    func addGoal(_ goal: Goal) throws {
        guard !goals.contains(where: { $0.id == goal.id }) else { throw GoalsServiceError.inconsistentUpdate }
        try replaceGoals(goals.editing(goal))
    }

    func updateGoal(_ draft: Goal, original: Goal, detachHead: Bool) throws {
        let current = try live(original)
        let financial = draft.target != original.target || draft.isCredit != original.isCredit
        if financial, current.target != original.target || current.isCredit != original.isCredit {
            throw GoalsServiceError.inconsistentUpdate
        }
        if draft.name != original.name && current.name != original.name && current.name != draft.name ||
            draft.follows != original.follows && current.follows != original.follows && current.follows != draft.follows {
            throw GoalsServiceError.inconsistentUpdate
        }
        let edited = Goal(id: current.id, name: draft.name == original.name ? current.name : draft.name,
                          target: financial ? draft.target : current.target,
                          isClaimed: financial ? false : current.isClaimed,
                          isCredit: financial ? draft.isCredit : current.isCredit,
                          showsEstimatedCompletionDate: draft.showsEstimatedCompletionDate == original.showsEstimatedCompletionDate
                            ? current.showsEstimatedCompletionDate : draft.showsEstimatedCompletionDate,
                          follows: draft.follows == original.follows ? current.follows : draft.follows)
        try replaceGoals(goals.editing(edited, detachHead: detachHead))
    }

    private func live(_ goal: Goal) throws -> Goal {
        guard let current = goals.first(where: { $0.id == goal.id }) else {
            throw GoalsServiceError.inconsistentUpdate
        }
        return current
    }

    func replaceGoals(_ value: [Goal]) throws { try change { $0.goals = value } }

    func removeGoal(_ goal: Goal) throws {
        guard let index = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        try change { $0.goals.detach(at: index) }
    }

    func claimGoal(_ goal: Goal) throws {
        if let dateDraft { try updateSavingsStartDate(dateDraft) }
        var current = try live(goal)
        let now = Date()
        let rows = GoalRowModel.rows(goals, savings: SavingsViewModel(data, at: now), now: now)
        guard current == goal, let context = rows.first(where: { $0.id == goal.id })?.context else {
            throw GoalsServiceError.inconsistentUpdate
        }
        try current.claim(context: context)
        try replaceGoals(goals.editing(current))
        allocationFeedback = AllocationFeedback(goal: current, automatic: false)
    }

    func undoClaimGoal(_ goal: Goal) throws {
        var current = try live(goal)
        guard current == goal else { throw GoalsServiceError.inconsistentUpdate }
        current.undoClaim()
        try replaceGoals(goals.editing(current))
    }

    func updateSavingsStartDate(_ date: Date) throws {
        guard date <= Date() else { throw SavingsServiceError.futureStartDate }
        try change { $0.start = date }
    }

    func addSavingItem(description: String, monthlyAmount: Double) throws {
        let label = description.trimmingCharacters(in: .whitespacesAndNewlines)
        try change { $0.items.append(SavingItem(description: label, monthlyAmount: monthlyAmount)) }
    }

    func updateSavingItem(original: SavingItem, description: String, monthlyAmount: Double) throws {
        try change { data in
            guard let i = data.items.firstIndex(where: { $0.id == original.id }) else {
                throw SavingsServiceError.itemNotFound
            }
            let item = data.items[i]
            if description != original.description && item.description != original.description && item.description != description ||
                monthlyAmount != original.monthlyAmount && item.monthlyAmount != original.monthlyAmount && item.monthlyAmount != monthlyAmount {
                throw GoalsServiceError.inconsistentUpdate
            }
            if original.description != description { data.items[i].description = description }
            if original.monthlyAmount != monthlyAmount { data.items[i].monthlyAmount = monthlyAmount }
        }
    }

    func removeSavingItem(id: UUID) throws {
        try change { $0.items.removeAll { $0.id == id } }
    }
}
