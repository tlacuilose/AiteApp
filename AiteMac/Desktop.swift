import SwiftUI
import CanopyKit

@main struct Desktop: App {
    @State private var workspace = Workspace()

    var body: some Scene {
        Window("Aite", id: "main") {
            WorkspaceView(workspace: workspace)
                .frame(minWidth: 640, minHeight: 420)
        }
        .defaultSize(width: 1024, height: 700)
        Settings {
            Form { CloudControls() }
                .formStyle(.grouped)
                .frame(width: 480, height: 260)
                .environment(workspace)
                .onAppear { workspace.settingsPresented = true }
                .onDisappear { workspace.settingsPresented = false }
        }
    }
}

struct AiteView: View {
    let session: AiteSession
    var body: some View {
        GardenView(session.collection.garden)
            .toolbar { SettingsLink { Label("Settings", systemImage: "gearshape") } }
    }
}
