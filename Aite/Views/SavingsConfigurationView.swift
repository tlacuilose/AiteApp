import SwiftUI

struct SavingsConfigurationView: View {
    @ObservedObject var vm: SavingsConfigurationViewModel
    let onUpdate: () -> Void
    let onAddItem: () -> Void
    let onEditItem: (SavingItem) -> Void

    @State private var errorMessage: String?
    @State private var showingError = false

    private var currencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    private func startDate(at now: Date) -> Binding<Date> {
        Binding(
            get: { vm.savingsStartDate ?? now },
            set: { date in
                perform { try vm.updateSavingsStartDate(date) }
            }
        )
    }

    var body: some View {
        Group {
            Section {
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
            } header: {
                Text("Savings Start Date")
            }

            Section {
                ForEach(vm.savingItems) { item in
                    Button {
                        onEditItem(item)
                    } label: {
                        HStack(spacing: 12) {
                            Text(item.description.isEmpty
                                ? String(localized: "Untitled saving item")
                                : item.description)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(item.monthlyAmount, format: .currency(code: currencyCode))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .foregroundStyle(.primary)
                        .contentShape(Rectangle())
                    }
                    .accessibilityHint("Edit Saving Item")
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete", role: .destructive) {
                            perform { try vm.removeSavingItem(id: item.id) }
                        }
                    }
                }

                if vm.savingItems.isEmpty {
                    Text("No saving items yet")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Saving Items")
            } footer: {
                VStack(spacing: 18) {
                    addSavingItemButton

                    HStack(alignment: .firstTextBaseline) {
                        Text("Monthly Savings")
                        Spacer(minLength: 8)
                        Text(vm.monthlySavings, format: .currency(code: currencyCode))
                            .lineLimit(1)
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                }
                .padding(.top, 8)
            }
        }
        .alert("Error", isPresented: $showingError) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Unknown error"))
        }
    }

    @ViewBuilder
    private var addSavingItemButton: some View {
        let button = Button {
            onAddItem()
        } label: {
            Label("Add Saving Item", systemImage: "plus")
                .frame(maxWidth: .infinity, minHeight: 44)
        }

        if #available(iOS 26.0, *) {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.borderedProminent)
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
            onUpdate()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}

#Preview {
    List {
        SavingsConfigurationView(
            vm: SavingsConfigurationViewModel(), onUpdate: {}, onAddItem: {}, onEditItem: { _ in })
    }
}
