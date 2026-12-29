import SwiftUI

struct PrivacyView: View {
    var body: some View {
        List {
            Section("On this device") {
                Text("Aite saves your goals, savings, claims, garden and preferences on this device. Motion data animates the water effect on your device. Aite has no ads, analytics or tracking.")
            }
            Section("Optional iCloud sync") {
                Text("If you turn on sync, Aite stores your goals, savings, claims and garden in your private iCloud database. Apple provides this service. The developer has no access to that database. Your preferences stay on this device.")
            }
            Section("Your choices") {
                Text("Turn off sync in Settings to keep future changes on this device. Turning it off leaves the existing iCloud copy in place. Device backups may still include app data.")
            }
            Section("Removing data") {
                Text("Delete goals and saving items in Aite. While sync is on, deletions also sync. Deleting the app removes local data. Manage stored iCloud data and backups in your Apple Account settings.")
            }
        }
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
    }
}
