//
//  TransactionModel.swift
//  Tracklet
//

import Foundation
import SwiftUIFontIcon

struct Transaction: Identifiable, Hashable, Codable {
    let id: String
    var date: String
    var institution: String
    var account: String
    var merchant: String
    var amount: Double
    var type: TransactionType.RawValue
    var categoryId: Int
    var category: String
    let isPending: Bool
    var isTransfer: Bool
    var isExpense: Bool
    var isEdited: Bool
    var note: String

    enum CodingKeys: String, CodingKey {
        case id, date, institution, account, merchant, amount, type
        case categoryId, category, isPending, isTransfer, isExpense, isEdited, note
    }

    init(
        id: String = UUID().uuidString,
        date: String,
        institution: String = "",
        account: String = "",
        merchant: String,
        amount: Double,
        type: TransactionType.RawValue,
        categoryId: Int,
        category: String,
        isPending: Bool = false,
        isTransfer: Bool = false,
        isExpense: Bool,
        isEdited: Bool = false,
        note: String = ""
    ) {
        self.id = id
        self.date = date
        self.institution = institution
        self.account = account
        self.merchant = merchant
        self.amount = amount
        self.type = type
        self.categoryId = categoryId
        self.category = category
        self.isPending = isPending
        self.isTransfer = isTransfer
        self.isExpense = isExpense
        self.isEdited = isEdited
        self.note = note
    }

    // Decode legacy Int IDs and missing note fields from older local JSON files.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let stringId = try? container.decode(String.self, forKey: .id) {
            id = stringId
        } else if let intId = try? container.decode(Int.self, forKey: .id) {
            id = String(intId)
        } else {
            id = UUID().uuidString
        }

        date = try container.decode(String.self, forKey: .date)
        institution = (try? container.decode(String.self, forKey: .institution)) ?? ""
        account = (try? container.decode(String.self, forKey: .account)) ?? ""
        merchant = try container.decode(String.self, forKey: .merchant)
        amount = try container.decode(Double.self, forKey: .amount)
        type = try container.decode(TransactionType.RawValue.self, forKey: .type)
        categoryId = try container.decode(Int.self, forKey: .categoryId)
        category = try container.decode(String.self, forKey: .category)
        isPending = (try? container.decode(Bool.self, forKey: .isPending)) ?? false
        isTransfer = (try? container.decode(Bool.self, forKey: .isTransfer)) ?? false
        isExpense = try container.decode(Bool.self, forKey: .isExpense)
        isEdited = (try? container.decode(Bool.self, forKey: .isEdited)) ?? false
        note = (try? container.decode(String.self, forKey: .note)) ?? ""
    }

    var icon: FontAwesomeCode {
        Category.resolveIcon(categoryId: categoryId, customCategories: [])
    }

    var dateParsed: Date {
        date.dateParsed()
    }

    var signedAmount: Double {
        type == TransactionType.credit.rawValue ? amount : -amount
    }

    var month: String {
        dateParsed.formatted(.dateTime.year().month(.wide))
    }
}

enum TransactionType: String {
    case debit = "debit"
    case credit = "credit"
}

struct Category {
    let id: Int
    let name: String
    let icon: FontAwesomeCode
    var mainCategoryId: Int?
}

extension Category {
    static let autoAndTransport = Category(id: 1, name: "Auto & Transport", icon: .car_alt)
    static let billsAndUtilities = Category(id: 2, name: "Bills & Utilities", icon: .file_invoice_dollar)
    static let entertainment = Category(id: 3, name: "Entertainment", icon: .film)
    static let feesAndCharges = Category(id: 4, name: "Fees & Charges", icon: .hand_holding_usd)
    static let foodAndDining = Category(id: 5, name: "Food & Dining", icon: .hamburger)
    static let home = Category(id: 6, name: "Home", icon: .home)
    static let income = Category(id: 7, name: "Income", icon: .dollar_sign)
    static let shopping = Category(id: 8, name: "Shopping", icon: .shopping_cart)
    static let transfer = Category(id: 9, name: "Transfer", icon: .exchange_alt)

    static let publicTransportation = Category(id: 101, name: "Public Transportation", icon: .bus, mainCategoryId: 1)
    static let taxi = Category(id: 102, name: "Taxi", icon: .taxi, mainCategoryId: 1)
    static let mobilePhone = Category(id: 201, name: "Mobile Phone", icon: .mobile_alt, mainCategoryId: 2)
    static let moviesAndDVDs = Category(id: 301, name: "Movies & DVDs", icon: .film, mainCategoryId: 3)
    static let bankFees = Category(id: 401, name: "Bank Fees", icon: .hand_holding_usd, mainCategoryId: 4)
    static let financeCharge = Category(id: 402, name: "Finance Charge", icon: .hand_holding_usd, mainCategoryId: 4)
    static let groceries = Category(id: 501, name: "Groceries", icon: .shopping_basket, mainCategoryId: 5)
    static let restaurants = Category(id: 502, name: "Restaurants", icon: .utensils, mainCategoryId: 5)
    static let rent = Category(id: 601, name: "Rent", icon: .house_user, mainCategoryId: 6)
    static let homeSupplies = Category(id: 602, name: "Home Supplies", icon: .lightbulb, mainCategoryId: 6)
    static let paycheque = Category(id: 701, name: "Paycheque", icon: .dollar_sign, mainCategoryId: 7)
    static let software = Category(id: 801, name: "Software", icon: .icons, mainCategoryId: 8)
    static let creditCardPayment = Category(id: 901, name: "Credit Card Payment", icon: .exchange_alt, mainCategoryId: 9)
}

extension Category {
    static let categories: [Category] = [
        .autoAndTransport,
        .billsAndUtilities,
        .entertainment,
        .feesAndCharges,
        .foodAndDining,
        .home,
        .income,
        .shopping,
        .transfer
    ]

    static let subCategories: [Category] = [
        .publicTransportation,
        .taxi,
        .mobilePhone,
        .moviesAndDVDs,
        .bankFees,
        .financeCharge,
        .groceries,
        .restaurants,
        .rent,
        .homeSupplies,
        .paycheque,
        .software,
        .creditCardPayment
    ]

    static let all: [Category] = categories + subCategories

    static func allWithCustom(_ custom: [CustomCategory]) -> [Category] {
        all + custom.map { Category(id: $0.id, name: $0.name, icon: $0.icon) }
    }

    static func resolveIcon(categoryId: Int, customCategories: [CustomCategory]) -> FontAwesomeCode {
        if let builtIn = all.first(where: { $0.id == categoryId }) {
            return builtIn.icon
        }
        if let custom = customCategories.first(where: { $0.id == categoryId }) {
            return custom.icon
        }
        return .question
    }
}
