import SwiftUI

struct SavingItemEditorView: View {
    let item: SavingItem?
    let onSave: (String, Double) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var description: String
    @State private var monthlyAmount: Double
    @State private var errorMessage: String?
    @Environment(AiteSession.self) private var session
    @Environment(\.locale) private var locale
    @State private var originalCurrency: String?
    @State private var showingError = false

    init(item: SavingItem?, onSave: @escaping (String, Double) throws -> Void) {
        self.item = item
        self.onSave = onSave
        _description = State(initialValue: item?.description ?? "")
        _monthlyAmount = State(initialValue: item?.monthlyAmount ?? 0)
    }

    private var canSave: Bool {
        !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && monthlyAmount.isFinite && monthlyAmount > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(
                        "Description",
                        text: Binding(
                            get: { description },
                            set: {
                                description = String($0.prefix(SavingItem.maxDescriptionLength))
                            }
                        )
                    )
                    .lineLimit(1)
                    #if os(iOS)
                        .textInputAutocapitalization(.sentences)
                        #endif

                    MoneyField(label: "Planned per month", amount: $monthlyAmount)
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Description limit · 18 characters")
                        if item == nil || session.data.currencyCode == nil {
                            PlanExplanation(data: session.data)
                        }
                    }
                }
                if let change = MonthlyChange(session.data, draftStart: session.dateDraft,
                                              original: item, amount: monthlyAmount, at: Date()) {
                    MonthlyChangeView(change: change, format: PlanAmounts(session.data, locale: locale))
                }
            }
            .navigationTitle(item == nil
                ? String(localized: "Add Saving Item")
                : String(localized: "Edit Saving Item"))
            #if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
                        #endif
            .onAppear {
                if originalCurrency == nil { originalCurrency = locale.currency?.identifier ?? "USD" }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if item == nil {
                        Button("Add", action: save)
                            .disabled(!canSave)
                    } else {
                        Button("Save", action: save)
                            .disabled(!canSave)
                    }
                }
            }
            .alert("Error", isPresented: $showingError) {
                Button("Ok", role: .cancel) {}
            } message: {
                Text(errorMessage ?? String(localized: "Unknown error"))
            }
        }
    }

    private func save() {
        do {
            try session.checkDraftCurrency(originalCurrency)
            try onSave(description.trimmingCharacters(in: .whitespacesAndNewlines), monthlyAmount)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}
