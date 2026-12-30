import SwiftUI
import CanopyKit

@main struct Desktop: App {
    var body: some Scene {
        Window("Aite", id: "main") {
            GardenView(Garden())
                .frame(minWidth: 640, minHeight: 420)
        }
        .defaultSize(width: 1024, height: 700)
    }
}
