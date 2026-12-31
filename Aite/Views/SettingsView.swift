//
//  SettingsView.swift
//  Aite
//
//  Created by Jose Tlacuilo on 15/12/26.
//

import SwiftUI

struct SettingsView: View {
    @State private var confirmSync = false
    @AppStorage(GoalWater.preferenceKey) private var goalWaterEnabled = GoalWater.enabledByDefault
    let configuration: AiteSession
    @State private var editor: EditorDestination<SavingItem>?
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            List {
                SavingsConfigurationView(
                    vm: configuration,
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
                CloudControls(confirmSync: $confirmSync)
                Section {
                    NavigationLink("Privacy Policy") { PrivacyView() }
                        .accessibilityIdentifier("privacyPolicy")
                }
                SupportSection()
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
        .modifier(CloudAlerts(confirmSync: $confirmSync))
        .sheet(item: $editor) { destination in
            SavingItemEditorView(item: destination.item) { description, amount in
                switch destination {
                case .add:
                    try configuration.addSavingItem(description: description, monthlyAmount: amount)
                case .edit(let item):
                    try configuration.updateSavingItem(
                        original: item, description: description, monthlyAmount: amount)
                }
            }
            .environment(configuration)
        }
    }
}

#Preview {
    SettingsView(configuration: try! AiteSession(store: AiteStore()), onDone: {}).environment(Workspace())
}
