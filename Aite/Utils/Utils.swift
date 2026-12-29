//
//  Utils.swift
//  Aite
//
//  Created by Jose Tlacuilo on 26/03/25.
//
import Foundation

struct Utils {
    static func timeIntervalToString(from: Date, to: Date) -> String {
        let calendar = Calendar.current
        let components = calendar.dateComponents(
            [.year, .month, .weekOfMonth, .day, .hour], from: from, to: to)

        return durationString(components)
    }

    static func durationString(_ components: DateComponents) -> String {
        let timeComponents: [(component: Int?, writer: (Int) -> String)] = [
            (components.year, { (value: Int) -> String in String(localized: "\(value) Year") }),
            (components.month, { (value: Int) -> String in String(localized: "\(value) Month") }),
            (
                components.weekOfMonth,
                { (value: Int) -> String in String(localized: "\(value) Week") }
            ),
            (components.day, { (value: Int) -> String in String(localized: "\(value) Day") }),
            (components.hour, { (value: Int) -> String in String(localized: "\(value) Hour") }),
        ]

        let progressParts =
            timeComponents
            .compactMap { component, writer -> String? in
                guard let value = component, value > 0 else { return nil }
                return writer(value)
            }

        if progressParts.isEmpty {
            return String(localized: "0 Hours")
        }

        return progressParts.joined(separator: " ")
    }

    static let secondsInMonth: TimeInterval = 30.44 * 24 * 60 * 60

    static func calculateAccruedSavings(from: Date, to: Date, monthlySavings: Double) -> Double {
        let timeInterval = to.timeIntervalSince(from)
        let monthsPassed = timeInterval / secondsInMonth
        return monthlySavings * monthsPassed
    }
}
