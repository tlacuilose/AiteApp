import SwiftUI
import CanopyKit

@main struct Desktop: App {
    @State private var confirmSync = false
    @State private var workspace = Workspace()

    var body: some Scene {
        Window("Aite", id: "main") {
            WorkspaceView(workspace: workspace)
                .frame(minWidth: 640, minHeight: 420)
        }
        .defaultSize(width: 1024, height: 700)
        Settings {
            Form { CloudControls(confirmSync: $confirmSync) }
                .formStyle(.grouped)
                .frame(width: 480, height: 260)
                .modifier(CloudAlerts(confirmSync: $confirmSync))
                .environment(workspace)
                .onAppear { workspace.settingsPresented = true }
                .onDisappear { workspace.settingsPresented = false }
        }
    }
}

struct AiteView: View {
    let session: AiteSession
    var body: some View {
        HSplitView {
            GardenView(session.collection.garden).frame(minWidth: 300)
            DesktopGoals(session: session).frame(minWidth: 300, idealWidth: 390)
        }
    }
}
