//
//  Extensions.swift
//  Tracklet
//

import Foundation
import SwiftUI

extension Color {
    static let Background = Color("Background")
    static let Icon = Color("Icon")
    static let Text = Color("Text")
    static let systemBackground = Color(uiColor: .systemBackground)
}

extension DateFormatter {
    static let isoDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        return formatter
    }()

    private static let legacyFormatters: [DateFormatter] = {
        let patterns = [
            "d MMM yyyy",
            "MMM d, yyyy",
            "dd/MM/yyyy, HH.mm",
            "MM/dd/yyyy"
        ]
        var formatters: [DateFormatter] = []
        for pattern in patterns {
            let posix = DateFormatter()
            posix.dateFormat = pattern
            posix.locale = Locale(identifier: "en_US_POSIX")
            posix.timeZone = .current
            formatters.append(posix)

            let local = DateFormatter()
            local.dateFormat = pattern
            local.locale = .current
            local.timeZone = .current
            formatters.append(local)
        }
        return formatters
    }()

    static func dateFromString(_ string: String) -> Date? {
        if let iso = isoDate.date(from: string) {
            return iso
        }
        for formatter in legacyFormatters {
            if let date = formatter.date(from: string) {
                return date
            }
        }
        return nil
    }
}

extension String {
    func dateParsed() -> Date {
        DateFormatter.dateFromString(self) ?? Date()
    }
}

extension Date {
    func isoString() -> String {
        DateFormatter.isoDate.string(from: self)
    }

    func formatted() -> String {
        formatted(.dateTime.year().month().day())
    }
}

extension Double {
    func roundedTo2Digits() -> Double {
        (self * 100).rounded() / 100
    }
}
