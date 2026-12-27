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
        HomeView(openSettings: { showingSettings = true })
            .environmentObject(goals)
            .environmentObject(savings)
            .sheet(isPresented: $showingSettings, onDismiss: {
                savings.update(at: Date())
            }) {
                SettingsView(
                    savingsService: savingsService,
                    onUpdate: { savings.loadData() },
                    onDone: { showingSettings = false }
                )
                .presentationDragIndicator(.visible)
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
