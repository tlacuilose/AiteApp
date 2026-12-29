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
                Text("Aite keeps data locally until you delete it or delete the app. Turning off sync keeps a local copy accessible on this device even if you change Apple Accounts. Synced deletions apply when devices reconnect. The iCloud copy remains until removed. Manage iCloud data and backups separately in Apple Account settings.")
            }
            SupportSection()
        }
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SupportSection: View {
    var body: some View {
        Section {
            Link(destination: URL(string: "mailto:cuentas.andar@outlook.com")!) {
                Text(verbatim: "cuentas.andar@outlook.com")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("supportEmail")
            .contextMenu {
                Button {
                    UIPasteboard.general.string = "cuentas.andar@outlook.com"
                } label: {
                    Label("Copy Email Address", systemImage: "doc.on.doc")
                }
            }
        } header: {
            Text("Support")
        } footer: {
            Text("Support email is optional. Only what you send and your email address reach support. We use them to answer your request. Don’t include personal savings details. To request deletion of your correspondence, email us.")
        }
    }
}
