import SwiftUI

struct SavingsConfigurationView: View {
    let vm: AiteSession
    let onAddItem: () -> Void
    let onEditItem: (SavingItem) -> Void

    @Environment(\.locale) private var locale
    @State private var errorMessage: String?
    @State private var deletion: SavingItem?
    @State private var showingError = false

    private func startDate(at now: Date) -> Binding<Date> {
        Binding(
            get: { vm.dateDraft ?? vm.savingsStartDate ?? now },
            set: { date in
                perform { try vm.editStartDate(date) }
            }
        )
    }

    var body: some View {
        Section {
            Text("Starting from")
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .listRowSeparator(.hidden, edges: .bottom)

            TimelineView(.everyMinute) { context in
                DatePicker("Date", selection: startDate(at: context.date),
                           in: ...context.date, displayedComponents: .date)
                    .datePickerStyle(.compact)
            }
            TimelineView(.everyMinute) { context in
                DatePicker("Time", selection: startDate(at: context.date),
                           in: ...context.date, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.compact)
            }

            HStack {
                Text("Saving by")
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: onAddItem) {
                    Image(systemName: "plus")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .accessibilityLabel("Add Saving Item")
            }
            .font(.subheadline.weight(.semibold))
            .listRowSeparator(.hidden, edges: .bottom)

            ForEach(vm.savingItems) { item in
                Button {
                    onEditItem(item)
                } label: {
                    let name = Text(item.description.isEmpty
                        ? String(localized: "Untitled saving item")
                        : item.description)
                    let amount = CoinAmount(amount: item.monthlyAmount)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) {
                                name
                                Spacer(minLength: 0)
                                amount
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                name
                                amount
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .multilineTextAlignment(.leading)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .foregroundStyle(.primary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Edit Saving Item")
                #if os(macOS)
                .contextMenu {
                    Button("Delete", role: .destructive) { deletion = item }
                }
                #else
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Delete", role: .destructive) {
                        perform { try vm.removeSavingItem(id: item.id) }
                    }
                }
                #endif
            }

            if vm.savingItems.isEmpty {
                Text("No saving items yet")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Savings")
                .textCase(nil)
        } footer: {
            let amount = MoneyInputFormat(locale: locale).display(vm.monthlySavings)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    PlanningCoin()
                    Text("Monthly plan · \(amount)")
                }
                CoinExplanation()
                Text("Estimates use your current monthly plan from the start date (30.44 days per month). Claim deducts coins once, even with Credit. A lower balance doesn’t undo claims. Existing amounts keep their original numbers without conversion.")
                    .accessibilityIdentifier("savingsExplanation")
            }
        }
        #if os(macOS)
        .confirmationDialog("Delete", isPresented: Binding(
            get: { deletion != nil }, set: { if !$0 { deletion = nil } }
        ), presenting: deletion) { item in
            Button("Delete", role: .destructive) { perform { try vm.removeSavingItem(id: item.id) } }
        } message: { item in Text(verbatim: item.description) }
        #endif
        .onChange(of: vm.dateError, initial: true) { _, message in
            if let message {
                errorMessage = message
                showingError = true
                vm.dateError = nil
            }
        }
        .alert("Error", isPresented: $showingError) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Unknown error"))
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}

#Preview {
    List {
        SavingsConfigurationView(
            vm: try! AiteSession(store: AiteStore()), onAddItem: {}, onEditItem: { _ in })
    }
}
