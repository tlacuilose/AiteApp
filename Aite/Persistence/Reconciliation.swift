import Foundation

/// Only unaccepted changes already in force when this claim was made can
/// invalidate it. Later rate changes must not reverse an earlier claim.
struct ClaimInputs: Codable, Equatable, Sendable {
    let start: Date?
    let amounts: [UUID: Double]

    init(_ data: AiteData, base: AiteData?) {
        start = data.start == base?.start ? nil : data.start
        let old = Dictionary(uniqueKeysWithValues: (base?.items ?? []).map { ($0.id, $0.monthlyAmount) })
        amounts = Dictionary(uniqueKeysWithValues: data.items.filter { $0.monthlyAmount != old[$0.id] }
            .map { ($0.id, $0.monthlyAmount) })
    }
}

extension CloudSnapshot {
    /// Replay local edits over the accepted revision. Missing ancestors are
    /// creations only when they were never deleted. Resolve conflicts by field.
    func merging(_ local: CloudSnapshot, since base: CloudSnapshot?, claims: [UUID: ClaimInputs] = [:]) throws -> CloudSnapshot {
        try validate()
        try local.validate()
        try base?.validate()
        guard base == nil || base?.epoch == epoch else { throw ReplicaError.missingRecord }
        let old = base?.data ?? AiteData()
        var result = self
        result.data.currencyCode = try data.combinedCurrency(with: local.data)
        result.retired.formUnion(local.retired)
        let deleted = result.retired
        let previous = Dictionary(uniqueKeysWithValues: old.items.map { ($0.id, $0) })
        var items = data.items.filter { !deleted.contains($0.id) }
        for edit in local.data.items where !deleted.contains(edit.id) {
            if let index = items.firstIndex(where: { $0.id == edit.id }) {
                if items[index].description == previous[edit.id]?.description {
                    items[index].description = edit.description
                }
                if items[index].monthlyAmount == previous[edit.id]?.monthlyAmount {
                    items[index].monthlyAmount = edit.monthlyAmount
                }
            } else if previous[edit.id] == nil { items.append(edit) }
        }
        result.data.items = items
        if data.start == old.start { result.data.start = local.data.start }
        // A change made only on the other device does not invalidate an
        // already valid offline claim. A rejected local prerequisite does.
        let mergedStart = result.data.start
        func inputsSurvived(_ id: UUID) -> Bool {
            guard let inputs = claims[id] else { return true }
            if let start = inputs.start, start == local.data.start && old.start != start && mergedStart != start {
                return false
            }
            return inputs.amounts.allSatisfy { id, amount in
                previous[id]?.monthlyAmount == amount ||
                    !local.data.items.contains { $0.id == id && $0.monthlyAmount == amount } ||
                    items.contains { $0.id == id && $0.monthlyAmount == amount }
            }
        }
        func contingent(_ goal: Goal) -> Goal {
            guard goal.isClaimed && !inputsSurvived(goal.id) else { return goal }
            return Goal(id: goal.id, name: goal.name, target: goal.target, isCredit: goal.isCredit,
                        showsEstimatedCompletionDate: goal.showsEstimatedCompletionDate, follows: goal.follows)
        }
        let originals = Dictionary(uniqueKeysWithValues: old.goals.map { ($0.id, $0) })
        var live = Dictionary(uniqueKeysWithValues: data.goals.filter { !deleted.contains($0.id) }.map { ($0.id, $0) })
        for edit in local.data.goals where !deleted.contains(edit.id) {
            let id = edit.id
            guard let server = live[id], let before = originals[id] else {
                if live[id] == nil && originals[id] == nil {
                    live[id] = contingent(edit)
                    result.generations[id] = local.generations[id]
                }
                continue
            }
            let generation = base?.generations[id]
            let localChanged = local.generations[id] != generation
            let remoteChanged = generations[id] != generation
            let useLocal = localChanged && !remoteChanged
            let financial = useLocal ? contingent(edit) : server
            let sameTarget = !localChanged && !remoteChanged
            let preserveClaim = sameTarget && edit.isClaimed && (inputsSurvived(id) || before.isClaimed)
            let claimed = financial.isClaimed || preserveClaim
            if useLocal { result.generations[id] = local.generations[id] }
            live[id] = Goal(id: id, name: before.name == server.name ? edit.name : server.name,
                            target: financial.target, isClaimed: claimed, isCredit: financial.isCredit,
                            showsEstimatedCompletionDate: before.showsEstimatedCompletionDate == server.showsEstimatedCompletionDate
                                ? edit.showsEstimatedCompletionDate : server.showsEstimatedCompletionDate,
                            follows: server.follows == before.follows ? edit.follows : server.follows)
        }
        result.generations = result.generations.filter { live[$0.key] != nil }
        let common = Set(old.goals.map(\.id)).intersection(live.keys)
        let originalOrder = old.goals.map(\.id).filter(common.contains)
        let accepted = data.goals.map(\.id)
        let proposed = local.data.goals.map(\.id)
        let moved = proposed.filter(common.contains) != originalOrder
        let preferLocal = moved && accepted.filter(common.contains) == originalOrder
        let secondary = preferLocal ? accepted : proposed
        var order = (preferLocal ? proposed : accepted).filter { live[$0] != nil }
        for id in secondary where live[id] != nil && !order.contains(id) {
            // Concurrent children of one parent cannot both occupy the immediate
            // successor slot. Preserve the accepted link, then detach invalid edges.
            if let parent = live[id]?.follows, let index = order.firstIndex(of: parent),
               index + 1 == order.count || live[order[index + 1]]?.follows != parent {
                order.insert(id, at: index + 1)
            } else {
                order.append(id)
            }
        }
        // An accepted link can change a reservation without changing row order.
        // Rebuild surviving accepted chains as units, even when the accepted
        // child is new and a competing move already occupies its slot.
        if preferLocal {
            var successor: [UUID: UUID] = [:]
            for goal in data.goals {
                if let parent = goal.follows, live[parent] != nil, live[goal.id]?.follows == parent {
                    successor[parent] = goal.id
                }
            }
            let children = Set(successor.values)
            var grouped: [UUID] = []
            for id in order where !children.contains(id) {
                grouped.append(id)
                var current = id
                while let child = successor[current] {
                    grouped.append(child)
                    current = child
                }
            }
            order = grouped
        }
        var goals: [Goal] = []
        for id in order {
            guard var goal = live.removeValue(forKey: id) else { continue }
            if let parent = goal.follows {
                let previous = goals.last
                if previous?.id != parent || previous?.isMoney != true || !goal.isMoney ||
                    ((goal.isClaimed || goal.isCredit) && previous?.isClaimed != true) {
                    goal.follows = nil
                }
            }
            goals.append(goal)
        }
        result.data.goals = goals
        // CanopyKit reconciles all surviving IDs against the accepted history on publication.
        if data.garden == old.garden || data.garden == nil { result.data.garden = local.data.garden }
        try result.validate()
        return result
    }
}
