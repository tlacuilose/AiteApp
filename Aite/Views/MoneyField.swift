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

    @Environment(AiteSession.self) private var session

    var body: some View {
        let plan = PlanAmounts(session.data, locale: locale)
        let format = MoneyInputFormat(locale: locale, untagged: plan.code == nil)
        #if os(iOS)
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                Spacer()
                if let code = plan.code { Text(verbatim: code) }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            AmountField(label: label, amount: $amount, format: format)
        }
        #else
        AmountField(label: label, amount: $amount, format: format)
        #endif
    }
}

struct MoneyInputFormat {
    private let currency: NumberFormatter
    private let decimal: NumberFormatter
    private let untagged: Bool

    init(locale: Locale, untagged: Bool = false) {
        self.untagged = untagged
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

    func display(_ amount: Double) -> String {
        if untagged { return amount.formatted(.number.locale(decimal.locale).precision(.fractionLength(0...6))) }
        return currency.string(from: NSNumber(value: amount)) ?? ""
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
            showCurrency(in: field)
        }
    }

    private func showCurrency(in field: UITextField) {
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
            parent.showCurrency(in: field)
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
