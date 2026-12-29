//
//  SettingsView.swift
//  Aite
//
//  Created by Jose Tlacuilo on 15/12/26.
//

import SwiftUI

struct SettingsView: View {
    @Environment(Workspace.self) private var workspace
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
                Section {
                    Toggle("Sync with iCloud", isOn: Binding(
                        get: { workspace.enabled },
                        set: { _ in confirmSync = true }
                    ))
                    .accessibilityIdentifier("cloudSync")
                    .disabled(!workspace.supported || workspace.connecting)
                } header: {
                    Text("iCloud").textCase(nil)
                } footer: {
                    if !workspace.supported {
                        Text("This build saves data on this device only.")
                    } else if workspace.paused {
                        Text("iCloud sync is paused. Changes are saved on this device.")
                    } else {
                        Text("Keep your goals, savings and garden up to date across your devices.")
                    }
                }
                Section {
                    NavigationLink("Privacy Policy") { PrivacyView() }
                        .accessibilityIdentifier("privacyPolicy")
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
        .alert(workspace.enabled ? Text("Turn Off iCloud Sync?") : Text("Sync with iCloud?"),
               isPresented: $confirmSync) {
            Button("Cancel", role: .cancel) {}
            if workspace.enabled {
                Button("Turn Off Sync") { workspace.disable() }
            } else {
                Button("Sync with iCloud") { Task { await workspace.enable() } }
            }
        } message: {
            if workspace.enabled {
                Text("Keep your data on this device. Future edits won’t sync. The existing copy in iCloud will remain there.")
            } else {
                Text("Sync your goals, savings and garden with your private iCloud account. Changes and deletions appear on your other devices. You can change this in Settings.")
            }
        }
        .alert("iCloud unavailable", isPresented: Binding(get: { workspace.unavailable }, set: { workspace.unavailable = $0 })) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text("Your data stays on this device. Check your iCloud account and try again in Settings.")
        }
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
        }
    }
}

#Preview {
    SettingsView(configuration: try! AiteSession(store: AiteStore()), onDone: {}).environment(Workspace())
}
