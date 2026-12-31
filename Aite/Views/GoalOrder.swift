import SwiftUI

enum GoalOrder: CaseIterable {
    case custom, earliest, latest

    var title: String {
        switch self {
        case .custom: String(localized: "Custom")
        case .earliest: String(localized: "Earliest")
        case .latest: String(localized: "Latest")
        }
    }

    var icon: String {
        switch self {
        case .custom: "arrow.up.arrow.down"
        case .earliest: "hourglass.bottomhalf.filled"
        case .latest: "hourglass.tophalf.filled"
        }
    }

    func ordered(_ rows: [GoalRowModel], now: Date) -> [GoalRowModel] {
        self == .custom ? rows : byFinish(rows, now: now)
    }

    private func byFinish(_ rows: [GoalRowModel], now: Date) -> [GoalRowModel] {
        var groups: [(rows: ArraySlice<GoalRowModel>, finish: Date?)] = []
        var ready: [(index: Int, amount: Double)] = []
        var start = 0
        for index in rows.indices {
            let end = index + 1
            guard end == rows.count || rows[end].goal.follows == nil else { continue }
            let last = rows[index]
            if start == index, case .money(let amount) = last.goal.target,
               let context = last.context, last.goal.isClaimed || last.goal.canClaim(context: context) {
                ready.append((groups.count, amount))
            }
            let group = rows[start..<end]
            // Rank the intact sequence by its remaining projected finishes.
            // A claimed final member means the whole sequence has been claimed.
            let finish: Date?
            if start == index || last.goal.isClaimed {
                finish = last.finishDate(now: now)
            } else {
                let dates = group.lazy.filter { !$0.goal.isClaimed }.compactMap { $0.finishDate(now: now) }
                finish = self == .earliest ? dates.min() : dates.max()
            }
            groups.append((group, finish))
            start = end
        }

        // Standalone Ready and Claimed goals share the same sort time. Only permute their slots, so an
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
    var inProgressOnly = false

    func includes(_ row: GoalRowModel) -> Bool {
        // A fully funded follower can still be Waiting for its predecessor.
        !inProgressOnly || (!row.goal.isClaimed && row.progress < 1)
    }
}

#if os(iOS)
struct GoalOrderMenu: UIViewRepresentable {
    @Binding var order: GoalOrder
    @Binding var visibility: GoalVisibility
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dynamicTypeSize) private var typeSize

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.showsMenuAsPrimaryAction = true
        button.preferredMenuElementOrder = .fixed
        button.accessibilityIdentifier = "goalOrder"
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        let hint = String(localized: "Drag in Custom with the filter off.")
        let filterTitle = String(localized: "In Progress Only")
        let configuration = UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)
        let image = UIImage(systemName: order.icon, withConfiguration: configuration)
        button.isEnabled = isEnabled
        button.setImage(image, for: .normal)
        button.tintColor = .label
        button.accessibilityLabel = String(localized: "Sort and filter goals")
        button.accessibilityValue = visibility.inProgressOnly ? [order.title, filterTitle].joined(separator: ", ") : order.title
        button.accessibilityHint = hint
        let choices = GoalOrder.allCases.map { choice in
            UIAction(title: choice.title, image: UIImage(systemName: choice.icon),
                     state: choice == order ? .on : .off) { _ in order = choice }
        }
        let sorting = UIMenu(options: [.displayInline, .singleSelection], children: choices)
        sorting.preferredElementSize = typeSize > .xxLarge ? .large : .medium
        let filter = UIAction(title: filterTitle, image: UIImage(systemName: "line.3.horizontal.decrease.circle"),
                              state: visibility.inProgressOnly ? .on : .off) { _ in visibility.inProgressOnly.toggle() }
        let filters = UIMenu(options: .displayInline, children: [filter])
        // UIKit renders a disabled menu item as noninteractive informational text.
        let note = UIAction(title: hint, attributes: .disabled) { _ in }
        let guidance = UIMenu(options: .displayInline, children: [note])
        button.menu = UIMenu(children: [sorting, filters, guidance])
    }
}
#endif
