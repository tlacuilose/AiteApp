import SwiftUI

struct PrivacyView: View {
    var body: some View {
        List {
            Section("On this device") {
                Text("Aite saves your goals, savings, allocations, garden and preferences on this device. On iPhone and iPad, motion data animates the water effect on your device. Aite has no ads, analytics or tracking.")
            }
            Section("Optional iCloud sync") {
                Text("If you turn on sync, Aite stores your goals, savings, allocations and garden in your private iCloud database. Apple provides this service. The developer has no access to that database. Your preferences stay on this device.")
            }
            Section("Your choices") {
                Text("Turn off sync in Settings to keep future changes on this device. Turning it off leaves the existing iCloud copy in place. Device backups may still include app data.")
            }
            Section("Removing data") {
                Text("Deleted items disappear from Aite. Earlier copies can stay on this device until sync finishes or you remove the app’s data. On Mac, removing the app can leave local data behind. Turning off sync keeps a local copy accessible on this device even if you change Apple Accounts. Synced deletions apply when devices reconnect. The iCloud copy remains until removed. Manage iCloud data and backups separately in Apple Account settings.")
            }
            SupportSection()
        }
        .navigationTitle("Privacy Policy")
        #if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
                        #endif
    }
}

struct SupportSection: View {
    private let email = "cuentas.andar@outlook.com"

    var body: some View {
        Section {
            Link(destination: URL(string: "mailto:\(email)")!) {
                Text(verbatim: email)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("supportEmail")
            .contextMenu {
                Button {
                    #if os(iOS)
                    UIPasteboard.general.string = email
                    #else
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(email, forType: .string)
                    #endif
                } label: {
                    Label("Copy Email Address", systemImage: "doc.on.doc")
                }
            }
        } header: {
            Text("Support")
        } footer: {
            Text("Support email is optional. We use your address and what you send to reply. Use sample amounts. Leave out account details and screenshots of your plan. Email us to request deletion of your correspondence.")
        }
    }
}
