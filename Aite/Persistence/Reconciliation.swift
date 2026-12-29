import Foundation

extension CloudSnapshot {
    /// Replay local edits over the accepted revision. Missing ancestors are
    /// creations only when they were never deleted. Resolve conflicts by field.
    func merging(_ local: CloudSnapshot, since base: CloudSnapshot?) throws -> CloudSnapshot {
        try validate()
        try local.validate()
        try base?.validate()
        guard base == nil || base?.epoch == epoch else { throw ReplicaError.missingRecord }
        let old = base?.data ?? AiteData()
        var result = self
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
        let inputsSurvived = result.data.start == local.data.start &&
            local.data.items.allSatisfy { item in items.contains { $0.id == item.id && $0.monthlyAmount == item.monthlyAmount } }
        let originals = Dictionary(uniqueKeysWithValues: old.goals.map { ($0.id, $0) })
        var live = Dictionary(uniqueKeysWithValues: data.goals.filter { !deleted.contains($0.id) }.map { ($0.id, $0) })
        for edit in local.data.goals where !deleted.contains(edit.id) {
            let id = edit.id
            guard let server = live[id], let before = originals[id] else {
                if live[id] == nil && originals[id] == nil {
                    live[id] = edit
                    result.generations[id] = local.generations[id]
                }
                continue
            }
            let generation = base?.generations[id]
            let localChanged = local.generations[id] != generation
            let remoteChanged = generations[id] != generation
            let useLocal = localChanged && !remoteChanged
            let financial = useLocal ? edit : server
            let sameTarget = !localChanged && !remoteChanged
            let preserveClaim = sameTarget && edit.isClaimed && (inputsSurvived || before.isClaimed)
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
        let preferLocal = accepted.filter(common.contains) == originalOrder && proposed != old.goals.map(\.id)
        let order = preferLocal ? proposed + accepted : accepted + proposed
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
