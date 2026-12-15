//
//  MoneyInputFormatTests.swift
//  Aite
//
//  Created by Jose Tlacuilo on 15/12/26.
//

import Foundation
import Testing

@testable import Aite

struct MoneyInputFormatTests {
    @Test func placeholderAndExistingAmounts() {
        let format = MoneyInputFormat(locale: Locale(identifier: "en_US"))
        #expect(format.prefix + format.display(0) + format.suffix == "$0.00")
        #expect(format.editing(0) == "")
        #expect(format.editing(1250.5) == "1250.5")
        #expect(format.display(1250.5) == "1,250.50")
        #expect(format.value(for: "") == 0)
        #expect(format.value(for: ".") == 0)
        #expect(format.value(for: ".5") == 0.5)
        #expect(format.value(for: "4.") == 4)
        #expect(format.value(for: "4.25") == 4.25)
        for invalid in ["4.251", "1.2.3", "-4", "$4", "1e5", "1,5"] {
            #expect(format.value(for: invalid) == nil)
        }
    }

    @Test func localCurrencyAndDecimalConventions() {
        let mexico = MoneyInputFormat(locale: Locale(identifier: "es_MX"))
        #expect(mexico.value(for: "123.45") == 123.45)
        let spain = MoneyInputFormat(locale: Locale(identifier: "es_ES"))
        #expect(spain.suffix.contains("€"))
        #expect(spain.prefix + spain.display(12.5) + spain.suffix == "12,50\u{00A0}€")
        #expect(spain.value(for: "12,50") == 12.5)
        #expect(spain.editing(12.5) == "12,5")
        let japan = MoneyInputFormat(locale: Locale(identifier: "ja_JP"))
        #expect(japan.value(for: "12.5") == nil)
    }
}
