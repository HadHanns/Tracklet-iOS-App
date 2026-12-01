//
//  FinanceModels.swift
//  Tracklet
//

import Foundation
import SwiftUIFontIcon

enum WalletType: String, CaseIterable, Codable, Identifiable {
    case cash
    case bank
    case ewallet
    case creditCard

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cash: return "Cash"
        case .bank: return "Bank"
        case .ewallet: return "E-Wallet"
        case .creditCard: return "Credit Card"
        }
    }

    var systemImage: String {
        switch self {
        case .cash: return "banknote"
        case .bank: return "building.columns"
        case .ewallet: return "wallet.pass"
        case .creditCard: return "creditcard"
        }
    }
}

struct WalletAccount: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var institution: String
    var type: WalletType
    var initialBalance: Double

    static let defaults: [WalletAccount] = [
        WalletAccount(id: "acc-cash", name: "Cash", institution: "Wallet", type: .cash, initialBalance: 0),
        WalletAccount(id: "acc-bank", name: "Bank Account", institution: "Bank", type: .bank, initialBalance: 0),
        WalletAccount(id: "acc-ewallet", name: "E-Wallet", institution: "Digital", type: .ewallet, initialBalance: 0)
    ]
}

struct CategoryBudget: Identifiable, Hashable, Codable {
    static let overallID = "__overall__"

    let id: String
    var categoryName: String
    var monthlyLimit: Double

    var isOverall: Bool { id == Self.overallID }
}

struct RecurringRule: Identifiable, Hashable, Codable {
    let id: String
    var merchant: String
    var amount: Double
    var type: TransactionType.RawValue
    var categoryId: Int
    var category: String
    var account: String
    var note: String
    var dayOfMonth: Int
    var lastAppliedMonth: String?
    var isActive: Bool
}

struct CustomCategory: Identifiable, Hashable, Codable {
    let id: Int
    var name: String
    var iconKey: String

    static let availableIcons: [(key: String, label: String, code: FontAwesomeCode)] = [
        ("shopping", "Shopping", .shopping_cart),
        ("food", "Food", .utensils),
        ("coffee", "Groceries", .shopping_basket),
        ("transport", "Car", .car_alt),
        ("bus", "Transit", .bus),
        ("home", "Home", .home),
        ("bills", "Bills", .file_invoice_dollar),
        ("phone", "Phone", .mobile_alt),
        ("film", "Media", .film),
        ("income", "Income", .dollar_sign),
        ("transfer", "Transfer", .exchange_alt),
        ("lightbulb", "Utilities", .lightbulb)
    ]

    var icon: FontAwesomeCode {
        Self.availableIcons.first(where: { $0.key == iconKey })?.code ?? .icons
    }
}

struct TrackletVault: Codable {
    var transactions: [Transaction]
    var accounts: [WalletAccount]
    var budgets: [CategoryBudget]
    var recurringRules: [RecurringRule]
    var customCategories: [CustomCategory]

    enum CodingKeys: String, CodingKey {
        case transactions, accounts, budgets, recurringRules, customCategories
    }

    init(
        transactions: [Transaction] = [],
        accounts: [WalletAccount] = WalletAccount.defaults,
        budgets: [CategoryBudget] = [],
        recurringRules: [RecurringRule] = [],
        customCategories: [CustomCategory] = []
    ) {
        self.transactions = transactions
        self.accounts = accounts.isEmpty ? WalletAccount.defaults : accounts
        self.budgets = budgets
        self.recurringRules = recurringRules
        self.customCategories = customCategories
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        transactions = (try? container.decode([Transaction].self, forKey: .transactions)) ?? []
        let decodedAccounts = (try? container.decode([WalletAccount].self, forKey: .accounts)) ?? []
        accounts = decodedAccounts.isEmpty ? WalletAccount.defaults : decodedAccounts
        budgets = (try? container.decode([CategoryBudget].self, forKey: .budgets)) ?? []
        recurringRules = (try? container.decode([RecurringRule].self, forKey: .recurringRules)) ?? []
        customCategories = (try? container.decode([CustomCategory].self, forKey: .customCategories)) ?? []
    }
}
