import SwiftUI

enum GoalOrder: CaseIterable {
    case custom, earliest, latest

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
        var groups: [(rows: ArraySlice<GoalRowModel>, finish: Date?)] = []
        var ready: [(index: Int, amount: Double)] = []
        var start = 0
        for index in rows.indices {
            let end = index + 1
            guard end == rows.count || rows[end].goal.follows == nil else { continue }
            let last = rows[index]
            if start == index, case .money(let amount) = last.goal.target,
               let context = last.context, last.goal.status(context: context) == .ready {
                ready.append((groups.count, amount))
            }
            groups.append((rows[start..<end], last.finishDate(now: now)))
            start = end
        }

        // All standalone Ready goals finish at now. Only permute their slots, so an
        // equal-time sequence or timeframe keeps its place and both sorts stay stable.
        if ready.count > 1 {
            let ranked = ready.sorted { self == .earliest ? $0.amount < $1.amount : $0.amount > $1.amount }
                .map { groups[$0.index] }
            for (slot, group) in zip(ready, ranked) { groups[slot.index] = group }
        }
        return groups.sorted { lhs, rhs in
            guard let left = lhs.finish else { return false }
            guard let right = rhs.finish else { return true }
            return self == .earliest ? left < right : left > right
        }.flatMap(\.rows)
    }
}

struct GoalVisibility {
    var showClaimed = true
    var showCompleted = true

    var showsAll: Bool { showClaimed && showCompleted }

    func includes(_ row: GoalRowModel) -> Bool {
        if row.goal.isClaimed { return showClaimed }
        return showCompleted || !row.isAchieved
    }
}

struct GoalOrderMenu: View {
    @Binding var order: GoalOrder
    @Binding var visibility: GoalVisibility

    var body: some View {
        Menu {
            Section("Sort by finish date") {
                Picker("Sort by finish date", selection: $order) {
                    ForEach(GoalOrder.allCases, id: \.self) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.inline)
            }
            Section("Visibility") {
                Toggle("Show Claimed", isOn: $visibility.showClaimed)
                Toggle("Show Completed", isOn: $visibility.showCompleted)
            }
        } label: {
            Image(systemName: order.icon)
                .symbolVariant(visibility.showsAll ? .none : .circle.fill)
                .font(.title3.weight(.medium))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .buttonStyle(.plain)
        .accessibilityLabel("Sort and filter goals")
        .accessibilityValue(Text(order.title))
        .accessibilityHint("To drag goals, use Custom order and show all goals.")
        .accessibilityIdentifier("goalOrder")
    }
}
