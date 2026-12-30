import SwiftUI

extension FocusedValues {
    @Entry var newGoal: Binding<EditorDestination<Goal>?>?
    @Entry var showGuide: Binding<Bool>?
}

struct DesktopCommands: Commands {
    let workspace: Workspace
    @FocusedValue(\.newGoal) private var newGoal
    @FocusedValue(\.showGuide) private var showGuide

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add Goal") { newGoal?.wrappedValue = .add }
                .keyboardShortcut("n")
                .disabled(newGoal == nil || newGoal?.wrappedValue != nil || showGuide?.wrappedValue == true)
        }
        CommandGroup(after: .toolbar) {
            Button("Refresh") {
                Task { await workspace.syncNow() }
            }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(!workspace.canSync || workspace.refreshing)
        }
        CommandGroup(after: .help) {
            Button("Garden guide") { showGuide?.wrappedValue = true }
                .keyboardShortcut("i")
                .disabled(showGuide?.wrappedValue != false || newGoal?.wrappedValue != nil)
        }
    }
}
