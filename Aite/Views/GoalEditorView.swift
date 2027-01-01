import SwiftUI

struct GoalEditorView: View {
    let goal: Goal?
    let goals: [Goal]
    let onSave: (Goal, Bool) throws -> Void
    @State private var follows: UUID?
    @State private var detachHead = false
    @State private var newID = UUID()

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
    @Environment(AiteSession.self) private var session
    @Environment(\.locale) private var locale
    @State private var originalCurrency: String?
    @State private var showingError = false

    private enum GoalTargetType: Hashable {
        case money
        case timeframe
    }

    init(goal: Goal?, goals: [Goal], onSave: @escaping (Goal, Bool) throws -> Void) {
        self.goals = goals
        _follows = State(initialValue: goal?.follows)
        self.goal = goal
        self.onSave = onSave
        _name = State(initialValue: goal?.name ?? "")
        _isCredit = State(initialValue: goal?.isCredit ?? false)
        _showsEstimatedCompletionDate = State(initialValue: goal?.showsEstimatedCompletionDate ?? true)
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
        case .timeframe: return max(days, weeks, months, years) > 0
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Target Type", selection: $targetType) {
                        Text("Amount").tag(GoalTargetType.money)
                        Text("Timeframe").tag(GoalTargetType.timeframe)
                    }
                    .pickerStyle(.segmented)

                    TextField("Goal Name", text: $name)
                        #if os(iOS)
                        .textInputAutocapitalization(.sentences)
                        #endif
                }

                Section {
                    switch targetType {
                    case .money:
                        MoneyField(label: "Goal amount", amount: $amount)

                        Toggle("Reserve early", isOn: $isCredit)
                    case .timeframe:
                        Stepper("\(days) Day", value: $days, in: GoalTarget.timeframeComponentRange)
                        Stepper("\(weeks) Week", value: $weeks, in: GoalTarget.timeframeComponentRange)
                        Stepper("\(months) Month", value: $months, in: GoalTarget.timeframeComponentRange)
                        Stepper("\(years) Year", value: $years, in: GoalTarget.timeframeComponentRange)
                    }
                } footer: {
                    if targetType == .money {
                        VStack(alignment: .leading, spacing: 6) {
                            if !session.data.hasMoney || session.data.currencyCode == nil {
                                PlanExplanation(data: session.data)
                            }
                            Text("Subtract this amount now, even if the plan falls short. When the estimate reaches zero or more, pending reservations are allocated automatically. Each amount counts once.")
                            if isCredit {
                                Text("Undo also removes the reservation.")
                            } else if goals.contains(where: { $0.isMoney && !$0.isClaimed && $0.id != goal?.id }) {
                                Text("These goals share one estimate. Allocating to one leaves less for the others.")
                            }
                            if goal?.isClaimed == true && !draft.isClaimed {
                                Text("Changing the amount or reservation resets this allocation.")
                            }
                        }
                    }
                }

                if targetType == .money {
                    sequenceSection
                }

                Section {
                    Toggle("Show estimated completion date", isOn: $showsEstimatedCompletionDate)
                } footer: {
                    if targetType == .money {
                        Text("The estimate uses the amount left in your plan and your monthly savings.")
                    } else {
                        Text("Adds the timeframe to your savings start date.")
                    }
                }
            }
            .navigationTitle(goal == nil ? String(localized: "Add Goal") : String(localized: "Edit Goal"))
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

    private var draft: Goal {
        Goal(
            id: goal?.id ?? newID,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            target: target,
            isClaimed: goal?.isClaimed == true && goal?.target == target
                && goal?.isCredit == isCredit,
            isCredit: targetType == .money && isCredit,
            showsEstimatedCompletionDate: showsEstimatedCompletionDate,
            follows: targetType == .money ? follows : nil
        )
    }

    private var sequenceSection: some View {
        let edited = draft
        let hasNext = goals.contains { $0.follows == edited.id }
        let candidates = goals.filter { other in
            other.isMoney && other.id != edited.id &&
                (other.id == follows || (try? goals.placing(edited, at: .follows(other.id))) != nil)
        }
        return Section {
            Picker("Allocate after", selection: $follows) {
                Text("None").tag(UUID?.none)
                ForEach(candidates) { other in
                    Text(other.name).tag(Optional(other.id))
                }
            }
            .onChange(of: follows) { _, id in
                if id != nil { detachHead = false }
            }

            if hasNext && follows == nil && goal?.follows == nil {
                Button(detachHead ? String(localized: "Keep in sequence") : String(localized: "Remove from sequence")) {
                    detachHead.toggle()
                }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 5) {
                #if os(iOS)
                Text("Allocate in order. In Custom with all goals visible, hold a goal with an amount and drag it onto another to link them.")
                #else
                Text("Allocate in order. Use Allocate after to link goals with amounts.")
                #endif
                if let result = try? goals.editing(edited, detachHead: detachHead),
                   let index = result.firstIndex(where: { $0.id == edited.id }) {
                    let group = result[result.groupRange(at: index)]
                    if group.count > 1 {
                        Text(verbatim: group.map { $0.name.isEmpty ? "…" : $0.name }.joined(separator: " → "))
                            .fontWeight(.medium)
                    }
                } else {
                    Text("A reserved or allocated goal must follow an allocated goal. Remove the link first.")
                }
            }
        }
    }

    private func save() {
        do {
            if targetType == .money { try session.checkDraftCurrency(originalCurrency) }
            try onSave(draft, detachHead)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}
