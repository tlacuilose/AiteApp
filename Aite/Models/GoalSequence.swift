//
//  GoalSequence.swift
//  Aite
//
//  Created by Jose Tlacuilo on 21/12/26.
//

import Foundation

enum GoalPlacement: Equatable {
    case follows(UUID)
    case beforeGroup(UUID)
    case afterGroup(UUID)
}

enum SequenceError: LocalizedError {
    case invalidLink, committed

    var errorDescription: String? {
        switch self {
        case .invalidLink:
            String(localized: "Only money goals can follow another money goal.")
        case .committed:
            String(localized: "A claimed or Credit goal can only follow a claimed goal. Remove the link first.")
        }
    }
}

extension Goal {
    var isMoney: Bool {
        if case .money = target { return true }
        return false
    }
}

extension Array where Element == Goal {
    // Each link points to the immediately preceding row. This excludes cycles and branches.
    func validateSequences() throws {
        var seen = Set<UUID>()
        var previous: Goal?
        for goal in self {
            guard seen.insert(goal.id).inserted else { throw GoalsServiceError.inconsistentUpdate }
            if let id = goal.follows {
                guard let previous, previous.id == id, previous.isMoney, goal.isMoney else {
                    throw SequenceError.invalidLink
                }
                if (goal.isCredit || goal.isClaimed) && !previous.isClaimed {
                    throw SequenceError.committed
                }
            }
            previous = goal
        }
    }

    func groupRange(at index: Int) -> Range<Int> {
        var start = index
        var end = index + 1
        while start > 0 && self[start].follows != nil { start -= 1 }
        while end < count && self[end].follows != nil { end += 1 }
        return start..<end
    }

    mutating func detach(at index: Int) {
        let removed = remove(at: index)
        if index < count, self[index].follows == removed.id {
            self[index].follows = removed.follows
        }
    }

    func placing(_ goal: Goal, at placement: GoalPlacement) throws -> [Goal] {
        var result = self
        var moved = goal
        moved.follows = nil
        if let old = result.firstIndex(where: { $0.id == moved.id }) {
            result.detach(at: old)
        }
        let target: UUID
        switch placement {
        case .follows(let id), .beforeGroup(let id), .afterGroup(let id): target = id
        }
        guard let index = result.firstIndex(where: { $0.id == target }) else {
            throw SequenceError.invalidLink
        }
        switch placement {
        case .follows:
            moved.follows = target
            if index + 1 < result.count, result[index + 1].follows == target {
                result[index + 1].follows = moved.id
            }
            result.insert(moved, at: index + 1)
        case .beforeGroup:
            result.insert(moved, at: result.groupRange(at: index).lowerBound)
        case .afterGroup:
            result.insert(moved, at: result.groupRange(at: index).upperBound)
        }
        try result.validateSequences()
        return result
    }

    func editing(_ goal: Goal, detachHead: Bool = false) throws -> [Goal] {
        let index = firstIndex { $0.id == goal.id }
        if let id = goal.follows, goal.isMoney, index.flatMap({ self[$0].follows }) != id {
            return try placing(goal, at: .follows(id))
        }
        var result = self
        if let index {
            let range = groupRange(at: index)
            if range.count > 1 && (detachHead || !goal.isMoney || goal.follows != self[index].follows) {
                result.detach(at: index)
                var separate = goal
                separate.follows = nil
                result.insert(separate, at: range.upperBound - 1)
            } else {
                result[index] = goal
            }
        } else {
            result.append(goal)
        }
        try result.validateSequences()
        return result
    }
}
