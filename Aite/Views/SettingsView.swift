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
                        VStack(alignment: .leading, spacing: 5) {
                            switch workspace.syncProblem {
                            case .oversized: Text("Your data is too large to sync. Keep this local copy and contact support before deleting anything.")
                            case .quota: Text("iCloud storage is full. Free up space in iCloud, then retry. Your changes are saved on this device.")
                            case .missing: Text("The original iCloud copy is missing. Keep this local copy and contact support before reinstalling.")
                            case .unreadable: Text("Aite can’t read the iCloud copy. Check for an app update or contact support. Keep this local copy.")
                            case nil: Text("iCloud sync is paused. Changes are saved on this device.")
                            }
                            Button("Retry") { Task { await workspace.resolve() } }
                                .disabled(workspace.connecting)
                        }
                    } else {
                        Text("Keep your goals, savings and garden up to date across your devices.")
                    }
                }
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
                Text("The local copy will stay on this device even if you switch Apple Accounts. Future edits won’t sync. The iCloud copy will remain.")
            } else {
                Text("Sync goals, savings and garden with your private iCloud account. Changes and deletions sync across devices. Use the same currency on every device. Aite doesn’t convert amounts. You can turn sync off in Settings.")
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
