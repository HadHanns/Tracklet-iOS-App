//
//  TrackletIntents.swift
//  Tracklet
//

import AppIntents
import Foundation

struct AddExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Expense in Tracklet"
    static var description = IntentDescription("Record a new expense transaction locally in Tracklet.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Merchant")
    var merchant: String

    @Parameter(title: "Amount")
    var amount: Double

    @Parameter(title: "Category")
    var category: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmedMerchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedMerchant.isEmpty, trimmedMerchant.count <= 80 else {
            return .result(dialog: "Please provide a valid merchant name.")
        }
        guard amount.isFinite, amount > 0, amount <= 1_000_000_000_000 else {
            return .result(dialog: "Please provide a positive amount.")
        }

        let vm = TransactionListViewModel.shared
        let allCategories = Category.allWithCustom(vm.customCategories)
        let resolvedCategory: Category
        if let requested = category?.trimmingCharacters(in: .whitespacesAndNewlines),
           !requested.isEmpty,
           let matched = allCategories.first(where: { $0.name.localizedCaseInsensitiveContains(requested) }) {
            resolvedCategory = matched
        } else {
            resolvedCategory = .foodAndDining
        }

        let accountName = vm.accounts.first?.name ?? "Cash"
        let tx = Transaction(
            date: Date().isoString(),
            account: accountName,
            merchant: trimmedMerchant,
            amount: amount.roundedTo2Digits(),
            type: TransactionType.debit.rawValue,
            categoryId: resolvedCategory.id,
            category: resolvedCategory.name,
            isTransfer: resolvedCategory.id == Category.transfer.id || resolvedCategory.id == Category.creditCardPayment.id,
            isExpense: resolvedCategory.id != Category.transfer.id && resolvedCategory.id != Category.creditCardPayment.id
        )
        vm.addTransaction(tx)

        return .result(dialog: "Logged \(trimmedMerchant) under \(resolvedCategory.name) in Tracklet.")
    }
}

struct TrackletShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddExpenseIntent(),
            phrases: [
                "Log expense in \(.applicationName)",
                "Add transaction in \(.applicationName)"
            ],
            shortTitle: "Log Expense",
            systemImageName: "plus.circle.fill"
        )
    }
}
