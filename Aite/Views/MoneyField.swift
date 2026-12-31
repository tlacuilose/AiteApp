//
//  MoneyField.swift
//  Aite
//
//  Created by Jose Tlacuilo on 15/12/26.
//

import SwiftUI

struct MoneyField: View {
    let label: LocalizedStringResource
    @Binding var amount: Double
    @Environment(\.locale) private var locale

    var body: some View {
        HStack {
            PlanningCoin()
            AmountField(label: label, amount: $amount, format: MoneyInputFormat(locale: locale))
                .accessibilityHint("Enter planning coins")
        }
    }
}

struct MoneyInputFormat {
    private let displayNumber: NumberFormatter
    private let decimal: NumberFormatter

    init(locale: Locale) {
        let currency = NumberFormatter()
        currency.locale = locale
        currency.numberStyle = .currency
        // Preserve the workspace’s original precision without displaying a currency.
        let display = NumberFormatter()
        display.locale = locale
        display.numberStyle = .decimal
        display.minimumFractionDigits = currency.maximumFractionDigits
        display.maximumFractionDigits = currency.maximumFractionDigits
        displayNumber = display

        let decimal = NumberFormatter()
        decimal.locale = locale
        decimal.numberStyle = .decimal
        decimal.usesGroupingSeparator = false
        decimal.maximumFractionDigits = currency.maximumFractionDigits
        self.decimal = decimal
    }

    func display(_ amount: Double) -> String {
        let number = digits(amount)
        return number == digits(1) ? String(localized: "\(number) coin") : String(localized: "\(number) coins")
    }

    func digits(_ amount: Double) -> String {
        displayNumber.string(from: NSNumber(value: amount)) ?? ""
    }

    func editing(_ amount: Double) -> String {
        guard amount > 0 else { return "" }
        return decimal.string(from: NSNumber(value: amount)) ?? ""
    }

    // Empty and partial decimal entries are valid drafts, but cannot enable Save.
    func value(for text: String) -> Double? {
        let parts = text.components(separatedBy: decimal.decimalSeparator)
        guard parts.count <= 2,
              parts.allSatisfy({ $0.unicodeScalars.allSatisfy(CharacterSet.decimalDigits.contains) }),
              parts.count == 1 || (decimal.maximumFractionDigits > 0 &&
                parts[1].count <= decimal.maximumFractionDigits) else { return nil }
        if text.isEmpty || text == decimal.decimalSeparator { return 0 }
        guard let value = decimal.number(from: text)?.doubleValue, value.isFinite else { return nil }
        return value
    }
}

#if os(iOS)
// Use the native clear button and validate edits before UIKit changes the text or caret.
private struct AmountField: UIViewRepresentable {
    let label: LocalizedStringResource
    @Binding var amount: Double
    let format: MoneyInputFormat

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.keyboardType = .decimalPad
        field.clearButtonMode = .whileEditing
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed), for: .editingChanged)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        field.accessibilityLabel = String(localized: label)
        if !field.isEditing {
            showAmount(in: field)
        }
    }

    private func showAmount(in field: UITextField) {
        field.placeholder = format.display(0)
        field.text = amount > 0 ? format.display(amount) : ""
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: AmountField

        init(_ parent: AmountField) { self.parent = parent }

        func textFieldDidBeginEditing(_ field: UITextField) {
            field.placeholder = nil
            field.text = parent.format.editing(parent.amount)
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            parent.showAmount(in: field)
        }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            let text = field.text ?? ""
            guard let range = Range(range, in: text) else { return false }
            return parent.format.value(for: text.replacingCharacters(in: range, with: string)) != nil
        }

        @objc func changed(_ field: UITextField) {
            parent.amount = parent.format.value(for: field.text ?? "") ?? 0
        }
    }
}
#else
private struct AmountField: View {
    let label: LocalizedStringResource
    @Binding var amount: Double
    let format: MoneyInputFormat
    @State private var draft = ""
    @FocusState private var editing: Bool

    var body: some View {
        TextField(text: Binding(
            get: { editing ? draft : amount > 0 ? format.display(amount) : "" },
            set: { text in
                draft = text
                amount = format.value(for: text) ?? 0
            }
        ), prompt: Text(verbatim: format.display(0))) {
            Text(label)
        }
        .focused($editing)
        .onChange(of: editing, initial: true) { _, active in
            if active { draft = format.editing(amount) }
        }
    }
}
#endif
