import SwiftUI

enum GoalOrder {
    case custom, earliest, latest

    var next: Self {
        switch self {
        case .custom: .earliest
        case .earliest: .latest
        case .latest: .custom
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .custom: "Custom"
        case .earliest: "Earliest first"
        case .latest: "Latest first"
        }
    }

    var icon: String {
        switch self {
        case .custom: "arrow.up.arrow.down"
        case .earliest: "arrow.up"
        case .latest: "arrow.down"
        }
    }

    func ordered(_ rows: [GoalRowModel], now: Date) -> [GoalRowModel] {
        guard self != .custom else { return rows }

        // Keep each sequence intact. Its final row includes all preceding reservations.
        let calendar = Calendar.current
        var groups: [(rows: ArraySlice<GoalRowModel>, day: Date?)] = []
        var start = 0
        for index in rows.indices {
            let end = index + 1
            guard end == rows.count || rows[end].goal.follows == nil else { continue }
            let day = rows[index].finishDate(now: now).map { calendar.startOfDay(for: $0) }
            groups.append((rows[start..<end], day))
            start = end
        }

        // Stable sorting keeps Custom order within a day and among undated groups.
        return groups.sorted { lhs, rhs in
            guard let left = lhs.day else { return false }
            guard let right = rhs.day else { return true }
            return self == .earliest ? left < right : left > right
        }.flatMap(\.rows)
    }
}
