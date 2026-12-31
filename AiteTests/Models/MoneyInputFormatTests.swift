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
        #expect(format.display(0) == "0.00 coins")
        #expect(format.editing(0) == "")
        #expect(format.editing(1250.5) == "1250.5")
        #expect(format.display(1250.5) == "1,250.50 coins")
        #expect(format.value(for: "") == 0)
        #expect(format.value(for: ".") == 0)
        #expect(format.value(for: ".5") == 0.5)
        #expect(format.value(for: "4.") == 4)
        #expect(format.value(for: "4.25") == 4.25)
        for invalid in ["4.251", "1.2.3", "-4", "$4", "1e5", "1,5"] {
            #expect(format.value(for: invalid) == nil)
        }
    }

    @Test func coinPrecisionAndSign() {
        let us = MoneyInputFormat(locale: Locale(identifier: "en_US"))
        #expect(us.display(1) == "1.00 coin")
        #expect(us.display(-12.5) == "-12.50 coins")
        let kuwait = MoneyInputFormat(locale: Locale(identifier: "en_KW"))
        #expect(kuwait.digits(12.345) == "12.345")
        #expect(kuwait.value(for: "12.345") == 12.345)
        #expect(kuwait.value(for: "12.3456") == nil)
    }

    @Test func localCurrencyAndDecimalConventions() {
        let mexico = MoneyInputFormat(locale: Locale(identifier: "es_MX"))
        #expect(mexico.value(for: "123.45") == 123.45)
        let spain = MoneyInputFormat(locale: Locale(identifier: "es_ES"))
        #expect(spain.display(12.5) == "12,50 coins")
        #expect(spain.value(for: "12,50") == 12.5)
        #expect(spain.editing(12.5) == "12,5")
        let japan = MoneyInputFormat(locale: Locale(identifier: "ja_JP"))
        #expect(japan.value(for: "12.5") == nil)
    }
}
