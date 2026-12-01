//
//  PreviewData.swift
//  Tracklet
//

import Foundation
import SwiftUI

private func previewISODate(daysAgo: Int) -> String {
    let calendar = Calendar.current
    let target = calendar.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
    return target.isoString()
}

var transactionPreviewData = Transaction(
    id: "preview-1",
    date: previewISODate(daysAgo: 0),
    institution: "BCA",
    account: "Debit Card",
    merchant: "Kopi Kenangan",
    amount: 45_000,
    type: TransactionType.debit.rawValue,
    categoryId: Category.restaurants.id,
    category: Category.restaurants.name,
    isExpense: true,
    note: "Morning coffee"
)

var transactionListPreviewData: [Transaction] = [
    Transaction(
        id: "preview-1",
        date: previewISODate(daysAgo: 0),
        merchant: "Kopi Kenangan",
        amount: 45_000,
        type: TransactionType.debit.rawValue,
        categoryId: Category.restaurants.id,
        category: Category.restaurants.name,
        isExpense: true,
        note: "Morning coffee"
    ),
    Transaction(
        id: "preview-2",
        date: previewISODate(daysAgo: 1),
        merchant: "Monthly Salary",
        amount: 8_500_000,
        type: TransactionType.credit.rawValue,
        categoryId: Category.paycheque.id,
        category: Category.paycheque.name,
        isExpense: false
    ),
    Transaction(
        id: "preview-3",
        date: previewISODate(daysAgo: 2),
        merchant: "Superindo",
        amount: 320_000,
        type: TransactionType.debit.rawValue,
        categoryId: Category.groceries.id,
        category: Category.groceries.name,
        isExpense: true
    ),
    Transaction(
        id: "preview-4",
        date: previewISODate(daysAgo: 3),
        merchant: "Blue Bird",
        amount: 85_000,
        type: TransactionType.debit.rawValue,
        categoryId: Category.taxi.id,
        category: Category.taxi.name,
        isExpense: true
    ),
    Transaction(
        id: "preview-5",
        date: previewISODate(daysAgo: 4),
        merchant: "Telkomsel",
        amount: 150_000,
        type: TransactionType.debit.rawValue,
        categoryId: Category.mobilePhone.id,
        category: Category.mobilePhone.name,
        isExpense: true
    )
]
