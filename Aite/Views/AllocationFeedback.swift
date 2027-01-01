import SwiftUI

/// A short-lived receipt. Keep the committed goal snapshot for the session’s stale-edit check.
struct AllocationFeedback: Identifiable {
    let id = UUID()
    let goal: Goal?
    let automatic: Bool
}

struct AllocationBanner: View {
    @Environment(AiteSession.self) private var session
    @Environment(\.locale) private var locale
    @State private var failure: String?

    var body: some View {
        if let receipt = session.allocationFeedback {
            let format = PlanAmounts(session.data, locale: locale)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    if receipt.automatic {
                        if let goal = receipt.goal {
                            Text("\(goal.name) allocated automatically. The amount was already counted.")
                                .lineLimit(3)
                        } else {
                            Text("Reservations allocated automatically. The amounts were already counted.")
                        }
                    } else if let goal = receipt.goal, case .money(let amount) = goal.target {
                        Text("\(format.amount(amount)) allocated to \(goal.name)")
                            .lineLimit(2)
                    }
                    Text(verbatim: format.balance(session.savings.availableSavings))
                        .fontWeight(.semibold)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("allocationFeedback")
                Spacer(minLength: 0)
                if let goal = receipt.goal {
                    Button("Undo") {
                        do { try session.undoClaimGoal(goal) }
                        catch { failure = error.localizedDescription }
                    }
                    .accessibilityIdentifier("undoLastAllocation")
                    .accessibilityHint(goal.isCredit ? Text("Undo also removes the reservation.") : Text(""))
                    .buttonStyle(.bordered)
                }
                Button("Dismiss", systemImage: "xmark") { session.allocationFeedback = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .font(.subheadline)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(.regularMaterial)
            .task(id: receipt.id) {
                do { try await Task.sleep(for: .seconds(12)) } catch { return }
                if session.allocationFeedback?.id == receipt.id { session.allocationFeedback = nil }
            }
            .alert("Error", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("Ok", role: .cancel) {}
            } message: { Text(failure ?? "") }
        }
    }
}
