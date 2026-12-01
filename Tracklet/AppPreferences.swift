//
//  AppPreferences.swift
//  Tracklet
//

import Foundation
import SwiftUI

final class AppPreferences: ObservableObject {
    static let supportedCurrencies = ["IDR", "USD", "SGD", "MYR", "EUR", "GBP", "JPY", "AUD"]

    @AppStorage("currencyCode") var currencyCode: String = "IDR"
    @AppStorage("appLanguage") var appLanguage: String = "en"

    var locale: Locale {
        Locale(identifier: appLanguage == "id" ? "id_ID" : "en_US")
    }

    func formatCurrency(_ amount: Double, hidden: Bool) -> String {
        if hidden {
            return "••••••"
        }
        return amount.formatted(.currency(code: currencyCode).locale(locale))
    }

    func t(_ en: String, _ id: String) -> String {
        appLanguage == "id" ? id : en
    }
}
