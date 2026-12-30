import SwiftUI
import CanopyKit

@main struct Desktop: App {
    @State private var workspace = Workspace()

    var body: some Scene {
        Window("Aite", id: "main") {
            Group {
                if let session = workspace.session {
                    GardenView(session.collection.garden)
                } else if workspace.failed {
                    Button("Retry") { Task { await workspace.resolve() } }
                } else {
                    ProgressView()
                }
            }
            .task { await workspace.resolve() }
                .frame(minWidth: 640, minHeight: 420)
        }
        .defaultSize(width: 1024, height: 700)
    }
}
