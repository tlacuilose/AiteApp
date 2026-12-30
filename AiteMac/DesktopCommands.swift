import SwiftUI

extension FocusedValues {
    @Entry var newGoal: (() -> Void)?
    @Entry var showGuide: (() -> Void)?
}

struct DesktopCommands: Commands {
    @FocusedValue(\.newGoal) private var newGoal
    @FocusedValue(\.showGuide) private var showGuide

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add Goal") { newGoal?() }
                .keyboardShortcut("n")
                .disabled(newGoal == nil)
        }
        CommandGroup(after: .help) {
            Button("Garden guide") { showGuide?() }
                .keyboardShortcut("i")
                .disabled(showGuide == nil)
        }
    }
}
