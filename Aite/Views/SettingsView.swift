//
//  SettingsView.swift
//  Aite
//
//  Created by Jose Tlacuilo on 15/12/26.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(GoalWater.preferenceKey) private var goalWaterEnabled = GoalWater.enabledByDefault
    @StateObject private var configuration: SavingsConfigurationViewModel
    @State private var editor: EditorDestination<SavingItem>?
    let onUpdate: () -> Void
    let onDone: () -> Void

    init(
        savingsService: SavingsServiceProtocol,
        onUpdate: @escaping () -> Void,
        onDone: @escaping () -> Void
    ) {
        _configuration = StateObject(
            wrappedValue: SavingsConfigurationViewModel(savingsService: savingsService))
        self.onUpdate = onUpdate
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            List {
                SavingsConfigurationView(
                    vm: configuration,
                    onUpdate: onUpdate,
                    onAddItem: { editor = .add },
                    onEditItem: { editor = .edit($0) }
                )

                Section {
                    Toggle("Water Effect", isOn: $goalWaterEnabled)
                        .accessibilityIdentifier("goalWaterToggle")
                } header: {
                    Text("Effects")
                        .textCase(nil)
                } footer: {
                    Text("Show goal progress as water that moves when you tilt your device.")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: onDone)
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { configuration.loadData() }
        }
        .sheet(item: $editor) { destination in
            SavingItemEditorView(item: destination.item) { description, amount in
                switch destination {
                case .add:
                    try configuration.addSavingItem(description: description, monthlyAmount: amount)
                case .edit(let item):
                    try configuration.updateSavingItem(
                        id: item.id, description: description, monthlyAmount: amount)
                }
                onUpdate()
            }
        }
    }
}

#Preview {
    SettingsView(savingsService: FakeSavingsServiceForUI(), onUpdate: {}, onDone: {})
}
