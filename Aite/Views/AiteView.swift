//
//  AiteView.swift
//  Aite
//
//  Created by Jose Tlacuilo on 15/12/26.
//

import SwiftUI

struct AiteView: View {
    @StateObject private var goals: GoalsViewModel
    @StateObject private var savings: SavingsViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingSettings = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let savingsService: SavingsServiceProtocol

    init(
        goalsService: GoalsServiceProtocol = GoalsService.shared,
        savingsService: SavingsServiceProtocol = SavingsService.shared
    ) {
        self.savingsService = savingsService
        let savingsViewModel = SavingsViewModel(
            savingsService: savingsService, goalsService: goalsService)
        _savings = StateObject(wrappedValue: savingsViewModel)
        _goals = StateObject(wrappedValue: GoalsViewModel(
            goalsService: goalsService,
            onGoalsChanged: { [weak savingsViewModel] in savingsViewModel?.loadData() }
        ))
    }

    var body: some View {
        ZStack {
            if showingSettings {
                SettingsView(
                    savingsService: savingsService,
                    onUpdate: { savings.loadData() },
                    onDone: {
                        savings.update(at: Date())
                        showingSettings = false
                    }
                )
                .transition(reduceMotion ? .opacity : .flip(from: 180))
            } else {
                HomeView(openSettings: { showingSettings = true })
                    .environmentObject(goals)
                    .environmentObject(savings)
                    .transition(reduceMotion ? .opacity : .flip(from: -180))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                goals.loadData()
                savings.loadData()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            if scenePhase == .active { savings.update(at: Date()) }
        }
        .animation(.easeInOut(duration: reduceMotion ? 0.18 : 0.5), value: showingSettings)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }
}

private extension AnyTransition {
    static func flip(from angle: Double) -> AnyTransition {
        .modifier(active: FlipFace(angle: angle), identity: FlipFace(angle: 0))
    }
}

private struct FlipFace: ViewModifier, Animatable {
    var angle: Double

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        content
            .background(Color(uiColor: .systemGroupedBackground))
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .opacity(abs(angle) < 90 ? 1 : 0)
            .allowsHitTesting(angle == 0)
            .accessibilityHidden(abs(angle) >= 90)
    }
}

struct ScreenHeader<Action: View>: View {
    let title: Text
    let action: Action

    init(_ title: Text, @ViewBuilder action: () -> Action) {
        self.title = title
        self.action = action()
    }

    var body: some View {
        HStack {
            title
                .font(.title.bold())
                .accessibilityAddTraits(.isHeader)
            Spacer()
            action
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }
}

enum EditorDestination<Item: Identifiable>: Identifiable {
    case add
    case edit(Item)

    var item: Item? {
        if case .edit(let item) = self { return item }
        return nil
    }

    var id: Item.ID? { item?.id }
}
