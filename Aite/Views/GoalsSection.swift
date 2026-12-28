import SwiftUI

struct GoalsSection: View {
    @EnvironmentObject private var vm: GoalsViewModel
    @EnvironmentObject private var savings: SavingsViewModel

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme

    private var pendingCredits: [Goal] {
        vm.goals.filter { $0.isCredit && !$0.isClaimed }
    }

    let goalRows: [GoalRowModel]
    let allowsDrag: Bool
    let onEditGoal: (Goal) -> Void

    @State private var errorMessage: String?
    @State private var showingError = false

    @Binding var lift: GoalLift?
    @State private var frames: [UUID: CGRect] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var preview: [Goal]? {
        guard let lift, let placement = lift.placement else { return nil }
        // Highlight a parent in place. Only reordering opens a new gap.
        if case .follows = placement { return nil }
        return try? vm.goals.placing(lift.item.goal, at: placement)
    }

    var body: some View {
        // A drag preview can re-link the remaining goals. Keep the original funding values.
        let preview = preview
        let display = preview?.claimedFirst
        let rows = display.map { goals in
            let byID = Dictionary(uniqueKeysWithValues: goalRows.map { ($0.id, $0) })
            return goals.compactMap { byID[$0.id] }
        } ?? goalRows
        let links = GoalLinks(display: display ?? rows.map(\.goal), goals: vm.goals)
        Section {
            if goalRows.isEmpty {
                (vm.goals.isEmpty ? Text("No goals yet") : Text("No goals in progress. Turn off In Progress Only to see all goals."))
                    .foregroundStyle(.primary)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(rows) { item in
                row(item, follower: links.followers.contains(item.id), continues: links.parents.contains(item.id),
                    separatedParent: links.separated[item.id], draggable: allowsDrag && !links.split.contains(item.id))
            }
        }
        .onChange(of: vm.goals) { lift = nil }
        .sensoryFeedback(.impact(weight: .light), trigger: lift != nil) { _, lifted in lifted }
        .onChange(of: pendingCredits, initial: true) { _, _ in
            claimCoveredCredits()
        }
        .onChange(of: savings.availableSavings) { _, _ in
            claimCoveredCredits()
        }
        .alert("Error", isPresented: $showingError) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Unknown error"))
        }
    }

    private func row(_ item: GoalRowModel, follower: Bool, continues: Bool,
                     separatedParent: String?, draggable: Bool) -> some View {
        let goal = item.goal
        let lifted = lift?.item.id == goal.id
        let parent = lift?.placement == .follows(goal.id)
        return GoalRow(item: item, separatedParent: separatedParent, onEdit: { onEditGoal(goal) })
            .padding(.leading, follower ? GoalRowLayout.followerIndent : 0)
            .padding(.vertical, 11)
            .overlay(alignment: .leading) {
                if follower || continues {
                    SequenceConnector(follower: follower, continues: continues)
                        .stroke(.primary.opacity(contrast == .increased ? 1 : 0.7), lineWidth: 2)
                        .shadow(color: (scheme == .dark ? Color.black : .white).opacity(0.35),
                                radius: 0, x: 0.75, y: 0.75)
                        .clipped()
                        .frame(width: GoalRowLayout.followerIndent)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16)
            .disabled(lifted)
            .opacity(lifted ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                frames[goal.id] = $0
            }
            .onDisappear { frames.removeValue(forKey: goal.id) }
            .contentShape(Rectangle())
            .gesture(GoalDrag(isEnabled: draggable) { point, translation in
                if lift == nil, let bounds = frames[goal.id] {
                    lift = GoalLift(item: item, bounds: bounds, frames: frames)
                }
                guard let lift, lift.item.id == goal.id else { return }
                lift.update(at: point, translation: translation, goals: vm.goals,
                            animation: reduceMotion ? nil : .easeOut(duration: 0.16))
            } ended: { commit in
                guard lift?.item.id == goal.id else { return }
                defer { lift = nil }
                guard commit, draggable, let placement = lift?.placement,
                      let current = vm.goals.first(where: { $0.id == goal.id }) else { return }
                perform {
                    try vm.replaceGoals(vm.goals.placing(current, at: placement))
                }
            })
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                if !lifted {
                    Button("Delete", role: .destructive) {
                        perform { try vm.removeGoal(goal) }
                    }
                    if goal.isClaimed {
                        Button("Undo Claim") {
                            perform { try vm.undoClaimGoal(goal) }
                        }
                        .tint(.blue)
                    }
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(
                item.rowBackground
                    .overlay { if parent { Color.primary.opacity(0.12) } }
                    .opacity(lifted ? 0 : 1)
            )
            .listRowSeparator(lifted ? .hidden : .automatic)
    }

    private func claimCoveredCredits() {
        guard savings.savingsStartDate != nil, !pendingCredits.isEmpty else { return }
        perform { try vm.autoClaimCredits(availableSavings: savings.availableSavings) }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}

// Connect only adjacent rows in the same section. Pinning or filtering may
// separate a real pair, in which case the child names its actual predecessor.
struct GoalLinks {
    var followers = Set<UUID>()
    var parents = Set<UUID>()
    var separated: [UUID: String] = [:]
    var split = Set<UUID>()

    init(display: [Goal], goals: [Goal]) {
        let names = Dictionary(uniqueKeysWithValues: goals.map { ($0.id, $0.name) })
        var previous: Goal?
        for goal in display {
            if let parent = goal.follows {
                if previous?.id == parent && previous?.isClaimed == goal.isClaimed {
                    followers.insert(goal.id)
                    parents.insert(parent)
                } else {
                    separated[goal.id] = names[parent]
                }
            }
            previous = goal
        }
        for i in goals.indices.dropFirst() where goals[i].follows != nil && goals[i - 1].isClaimed != goals[i].isClaimed {
            split.formUnion(goals[goals.groupRange(at: i)].map(\.id))
        }
    }
}

struct SequenceConnector: Shape {
    let follower: Bool
    let continues: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let halfTile = GoalRowLayout.tileSize / 2
        let x = rect.minX + halfTile
        let edge = CGPoint(x: rect.maxX, y: rect.midY)
        path.move(to: CGPoint(x: x, y: follower ? rect.minY : rect.midY + halfTile))
        if continues {
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
            if follower {
                path.move(to: CGPoint(x: x, y: rect.midY))
                path.addLine(to: edge)
            }
        } else {
            let radius = edge.x - x
            path.addLine(to: CGPoint(x: x, y: rect.midY - radius))
            path.addQuadCurve(to: edge, control: CGPoint(x: x, y: rect.midY))
        }
        return path
    }
}

#Preview {
    AiteView()
}
