import CanopyKit
import SwiftUI

struct HomeView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(AiteSession.self) private var goals
    private var savings: SavingsViewModel { goals.savings }
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var failure: String?
    @State private var visibility = GoalVisibility()
    @State private var order = GoalOrder.earliest
    @State private var lift: GoalLift?
    @State private var editor: EditorDestination<Goal>?

    @State private var showingGuide = false

    let openSettings: () -> Void

    var body: some View {
        let goalRows = GoalRowModel.rows(goals.goals, savings: savings, now: savings.balanceDate)
        let collection = goals.collection
        let nextCompletion = goalRows.compactMap(\.pendingCompletion).min()
        let nextUpdate = scenePhase == .active
            ? savings.nextUpdate(currencyUnit: currencyUnit, deadline: nextCompletion) : nil
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let placement = HomeLayout(size: proxy.size, insets: insets,
                                       accessibility: typeSize.isAccessibilitySize,
                                       division: Self.division(in: proxy))
            let columns = placement.columns
            let layout = columns
                ? AnyLayout(HStackLayout(spacing: placement.spacing))
                : AnyLayout(VStackLayout(spacing: placement.spacing))

            layout {
                garden
                    .padding(.leading, insets.leading)
                    .padding(.trailing, columns ? 0 : insets.trailing)
                    .padding(.top, placement.summaryInset)
                    .frame(width: placement.garden.width, height: placement.garden.height)
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 10) {
                            gardenButton("Garden guide", icon: "info.circle") { showingGuide = true }
                            gardenButton("Settings", icon: "gearshape", action: openSettings)
                        }
                            .gardenExclusion()
                            .padding(.top, insets.top + 6)
                            .padding(.trailing, 20 + (columns ? 0 : insets.trailing))
                    }
                    .gardenBackground { viewport in
                        GoalGarden(viewport: viewport, showingGuide: $showingGuide)
                            .mask {
                                LinearGradient(stops: [
                                    .init(color: .black, location: 0.92),
                                    .init(color: columns ? .clear : .black, location: 1)
                                ], startPoint: .leading, endPoint: .trailing)
                            }
                    }

                goalsPanel(goalRows)
                    .padding(.leading, columns ? 10 : insets.leading + 14)
                    .padding(.trailing, insets.trailing + 14)
                    .padding(.top, columns ? max(12, insets.top) : 0)
                    .padding(.bottom, max(12, insets.bottom))
            }
            .frame(width: placement.bounds.width, height: placement.bounds.height)
            .offset(x: -insets.leading, y: -insets.top)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: columns)
            .onChange(of: proxy.size) { lift = nil }
        }
        .background(
            GardenBlend(backgroundTo: Color(red: 0.16, green: 0.33, blue: 0.24))
                .ignoresSafeArea()
        )
        .overlay {
            if let lift {
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .global)
                    GoalRow(item: lift.item, onEdit: {})
                        .padding(.leading, lift.item.goal.follows == nil ? 0 : GoalRowLayout.followerIndent)
                        .padding(.horizontal, 16)
                        .frame(width: lift.bounds.width, height: lift.bounds.height)
                        .background(lift.item.rowBackground)
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.24), radius: 13, y: 5)
                        .opacity(0.82)
                        .position(x: lift.center.x - frame.minX, y: lift.center.y - frame.minY)
                        .transaction { $0.animation = nil }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .environment(\.goalGarden, collection)
        .alert("Error", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("Ok", role: .cancel) {}
        } message: { Text(failure ?? "") }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { lift = nil }
        }
        .task(id: nextUpdate) {
            guard let nextUpdate else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, nextUpdate.timeIntervalSinceNow)))
                try Task.checkCancellation()
            } catch { return }
            do { try goals.refresh() } catch { failure = error.localizedDescription }
        }
        .sheet(item: $editor, onDismiss: { workspace.offerIfNeeded() }) { destination in
            GoalEditorView(goal: destination.item, goals: goals.goals) { goal, detachHead in
                switch destination {
                case .add: try goals.addGoal(goal)
                case .edit(let original): try goals.updateGoal(goal, original: original, detachHead: detachHead)
                }
            }
        }
    }

    // A partially folded display can divide the window along either axis.
    private static func division(in proxy: GeometryProxy) -> CGRect? {
        if #available(iOS 27.1, *) {
            return proxy.reservedRegions(kind: .division).first?.frame
        }
        return nil
    }

    private var currencyUnit: Double {
        let code = locale.currency?.identifier ?? "USD"
        var digits: Int32 = 2
        CFNumberFormatterGetDecimalInfoForCurrencyCode(code as CFString, &digits, nil)
        return pow(10.0, -Double(digits))
    }

    private var garden: some View {
        ZStack {
            EllipticalGradient(
                colors: [Color(red: 0.03, green: 0.16, blue: 0.14).opacity(0.34), .clear],
                startRadiusFraction: 0.16, endRadiusFraction: 0.55
            )
            SavingsSummaryView(
                elapsedTimeText: savings.elapsedTimeText,
                availableSavings: savings.availableSavings, data: goals.data
            )
            .gardenExclusion()
            .padding(.horizontal, 24)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func gardenButton(_ title: LocalizedStringKey, icon: String, action: @escaping () -> Void) -> some View {
        if #available(iOS 26, *) {
            Button(title, systemImage: icon, action: action)
                .labelStyle(.iconOnly)
                .font(.title2)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
        } else {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .gardenGlass(in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(title))
        }
    }

    private func goalsPanel(_ goalRows: [GoalRowModel]) -> some View {
        let panel = RoundedRectangle(cornerRadius: 32, style: .continuous)
        return VStack(spacing: 0) {
            ScreenHeader(Text("Goals")) {
                GoalOrderMenu(order: $order, visibility: $visibility)
                    .frame(width: 44, height: 44)
                    .overlay(alignment: .topTrailing) {
                        if visibility.inProgressOnly {
                            Circle().fill(.primary).frame(width: 7, height: 7)
                                .padding(5)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .disabled(lift != nil)

                Button { editor = .add } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add Goal")
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            AllocationBanner()
            GeometryReader { list in
                List {
                    GoalsSection(
                        goalRows: order.ordered(goalRows, now: savings.balanceDate).filter(visibility.includes),
                        listHeight: list.size.height,
                        allowsDrag: order == .custom && !visibility.inProgressOnly,
                        onEditGoal: { editor = .edit($0) },
                        lift: $lift
                    )
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .scrollDisabled(lift != nil)
                .modifier(GoalRefresh(workspace: workspace, dragging: lift != nil))
            }
        }
        .clipShape(panel)
        .background {
            if reduceTransparency {
                panel.fill(Color(uiColor: .systemBackground))
            } else {
                panel.fill(contrast == .increased ? .regularMaterial : .ultraThinMaterial)
            }
        }
        .overlay {
            panel.strokeBorder(.primary.opacity(contrast == .increased ? 0.5 : 0.16))
                .allowsHitTesting(false)
        }
    }
}

private struct GoalRefresh: ViewModifier {
    let workspace: Workspace
    let dragging: Bool

    func body(content: Content) -> some View {
        if workspace.enabled {
            content.scrollBounceBehavior(.always, axes: .vertical).refreshable {
                guard !dragging else { return }
                await workspace.syncNow()
            }
        } else {
            content
        }
    }
}

struct HomeLayout {
    let columns: Bool
    let spacing: CGFloat
    let bounds: CGSize
    let garden: CGSize
    let summaryInset: CGFloat

    init(size: CGSize, insets: EdgeInsets, accessibility: Bool, division: CGRect?) {
        // Measure the usable window. Each column needs room for the goal row or balance.
        let minimumColumnWidth: CGFloat = accessibility && size.height >= 600 ? 380 : 310
        let verticalFold = division.flatMap { rect in
            rect.height > rect.width && rect.minX > 0 && rect.maxX < size.width ? rect : nil
        }
        let horizontalFold = division.flatMap { rect in
            rect.width > rect.height && rect.minY > 0 && rect.maxY < size.height ? rect : nil
        }
        columns = verticalFold != nil || (horizontalFold == nil && size.width >= 2 * minimumColumnWidth)
        spacing = verticalFold?.width ?? horizontalFold?.height ?? 0
        // Let the artwork reach the screen edges while keeping controls in the safe area.
        bounds = CGSize(width: size.width + insets.leading + insets.trailing,
                        height: size.height + insets.top + insets.bottom)
        if columns {
            garden = CGSize(width: (verticalFold?.minX ?? size.width / 2) + insets.leading,
                            height: bounds.height)
        } else {
            garden = CGSize(width: bounds.width,
                            height: horizontalFold.map { $0.minY + insets.top } ?? bounds.height / 2)
        }
        // Reserve the controls' row when centered text would run into it.
        summaryInset = accessibility || garden.height < 300 ? insets.top + 54 : 0
    }
}

private extension View {
    func gardenGlass(in shape: some InsettableShape) -> some View {
        clipShape(shape)
            .background {
                if #available(iOS 26, *) {
                    Color.clear.glassEffect(.regular, in: shape)
                } else {
                    shape.fill(.ultraThinMaterial)
                        .overlay(shape.strokeBorder(.white.opacity(0.3), lineWidth: 1))
                }
            }
    }
}

#Preview {
    AiteView(session: try! AiteSession(store: AiteStore())).environment(Workspace())
}
