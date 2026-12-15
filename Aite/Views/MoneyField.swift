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
        let format = MoneyInputFormat(locale: locale)
        HStack(spacing: 0) {
            Text(verbatim: format.prefix)
                .accessibilityHidden(true)
            AmountField(label: label, amount: $amount, format: format)
            Text(verbatim: format.suffix)
                .accessibilityHidden(true)
        }
    }
}

struct MoneyInputFormat {
    private let currency: NumberFormatter
    private let decimal: NumberFormatter

    init(locale: Locale) {
        let currency = NumberFormatter()
        currency.locale = locale
        currency.numberStyle = .currency
        self.currency = currency

        let decimal = NumberFormatter()
        decimal.locale = locale
        decimal.numberStyle = .decimal
        decimal.usesGroupingSeparator = false
        decimal.maximumFractionDigits = currency.maximumFractionDigits
        self.decimal = decimal
    }

    var prefix: String { currency.positivePrefix }
    var suffix: String { currency.positiveSuffix }

    func display(_ amount: Double) -> String {
        let text = currency.string(from: NSNumber(value: amount)) ?? ""
        return String(text.dropFirst(prefix.count).dropLast(suffix.count))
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
        // Keep the digits next to the currency symbol on either side of the field.
        field.textAlignment = format.suffix.isEmpty ? .natural : .right
        field.placeholder = format.display(0)
        if !field.isEditing {
            field.text = amount > 0 ? format.display(amount) : ""
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: AmountField

        init(_ parent: AmountField) { self.parent = parent }

        func textFieldDidBeginEditing(_ field: UITextField) {
            field.text = parent.format.editing(parent.amount)
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            field.text = parent.amount > 0 ? parent.format.display(parent.amount) : ""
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
