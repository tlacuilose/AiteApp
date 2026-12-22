import SwiftUI

struct GoalEditorView: View {
    let goal: Goal?
    let onSave: (Goal) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var targetType: GoalTargetType
    @State private var amount: Double
    @State private var days: Int
    @State private var weeks: Int
    @State private var months: Int
    @State private var years: Int
    @State private var isCredit: Bool
    @State private var showsEstimatedCompletionDate: Bool
    @State private var errorMessage: String?
    @State private var showingError = false

    private enum GoalTargetType: Hashable {
        case money
        case timeframe
    }

    init(goal: Goal?, onSave: @escaping (Goal) throws -> Void) {
        self.goal = goal
        self.onSave = onSave
        _name = State(initialValue: goal?.name ?? "")
        _isCredit = State(initialValue: goal?.isCredit ?? false)
        _showsEstimatedCompletionDate = State(initialValue: goal?.showsEstimatedCompletionDate ?? false)
        switch goal?.target {
        case .money(let value):
            _targetType = State(initialValue: .money)
            _amount = State(initialValue: value)
            _days = State(initialValue: 0)
            _weeks = State(initialValue: 0)
            _months = State(initialValue: 0)
            _years = State(initialValue: 0)
        case .timeframe(let d, let w, let m, let y):
            _targetType = State(initialValue: .timeframe)
            _amount = State(initialValue: 0)
            _days = State(initialValue: d)
            _weeks = State(initialValue: w)
            _months = State(initialValue: m)
            _years = State(initialValue: y)
        case nil:
            _targetType = State(initialValue: .money)
            _amount = State(initialValue: 0)
            _days = State(initialValue: 0)
            _weeks = State(initialValue: 0)
            _months = State(initialValue: 0)
            _years = State(initialValue: 0)
        }
    }

    private var target: GoalTarget {
        switch targetType {
        case .money: .money(amount)
        case .timeframe: .timeframe(days: days, weeks: weeks, months: months, years: years)
        }
    }

    private var canSave: Bool {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        switch targetType {
        case .money: return amount.isFinite && amount > 0
        case .timeframe: return days + weeks + months + years > 0
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Target Type", selection: $targetType) {
                        Text("Money").tag(GoalTargetType.money)
                        Text("Timeframe").tag(GoalTargetType.timeframe)
                    }
                    .pickerStyle(.segmented)

                    TextField("Goal Name", text: $name)
                        .textInputAutocapitalization(.sentences)
                }

                Section {
                    switch targetType {
                    case .money:
                        MoneyField(label: "Target Amount", amount: $amount)

                        Toggle("Credit", isOn: $isCredit)
                    case .timeframe:
                        Stepper("\(days) Day", value: $days, in: 0...9000)
                        Stepper("\(weeks) Week", value: $weeks, in: 0...9000)
                        Stepper("\(months) Month", value: $months, in: 0...9000)
                        Stepper("\(years) Year", value: $years, in: 0...9000)
                    }
                } footer: {
                    if targetType == .money {
                        Text("Credit reduces available savings immediately. The goal is claimed automatically when available savings reach zero or more.")
                    }
                }

                if targetType == .money {
                    Section {
                        Toggle("Show estimated completion date", isOn: $showsEstimatedCompletionDate)
                    } footer: {
                        Text("Uses available savings and monthly savings to estimate when you’ll reach this goal.")
                    }
                }
            }
            .navigationTitle(goal == nil ? String(localized: "Add Goal") : String(localized: "Edit Goal"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(goal == nil ? String(localized: "Add") : String(localized: "Save"), action: save)
                        .disabled(!canSave)
                }
            }
            .onChange(of: targetType) { _, newType in
                if newType == .timeframe { isCredit = false }
            }
            .alert("Error", isPresented: $showingError) {
                Button("Ok", role: .cancel) {}
            } message: {
                Text(errorMessage ?? String(localized: "Unknown error"))
            }
        }
    }

    private func save() {
        let updatedGoal = Goal(
            id: goal?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            target: target,
            isClaimed: goal?.isClaimed == true && goal?.target == target
                && goal?.isCredit == isCredit,
            isCredit: targetType == .money && isCredit,
            showsEstimatedCompletionDate: targetType == .money && showsEstimatedCompletionDate
        )
        do {
            try onSave(updatedGoal)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}
