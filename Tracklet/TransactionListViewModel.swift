//
//  TransactionListViewModel.swift
//  Tracklet
//

import Collections
import Foundation
import SwiftUIFontIcon

typealias TransactionGroup = OrderedDictionary<String, [Transaction]>

struct DailyExpensePoint: Identifiable {
    let date: Date
    let total: Double
    var id: Date { date }
}

struct CategorySpendingSummary: Identifiable {
    let category: String
    let icon: FontAwesomeCode
    let total: Double
    let share: Double
    var id: String { category }
}

struct BudgetStatus: Identifiable {
    let id: String
    let title: String
    let spent: Double
    let limit: Double
    let isOverall: Bool

    var ratio: Double {
        limit > 0 ? spent / limit : 0
    }
}

final class TransactionListViewModel: ObservableObject {
    static let shared = TransactionListViewModel()

    @Published var transactions: [Transaction] = []
    @Published var accounts: [WalletAccount] = WalletAccount.defaults
    @Published var budgets: [CategoryBudget] = []
    @Published var recurringRules: [RecurringRule] = []
    @Published var customCategories: [CustomCategory] = []
    @Published var selectedMonth: Date = Date()
    @Published var errorMessage: String?

    private let storage: TransactionStorage

    init(storage: TransactionStorage = TransactionStorage()) {
        self.storage = storage
        loadVault()
        _ = applyDueRecurringRules()
    }

    func loadVault() {
        do {
            let vault = try storage.loadVault()
            transactions = vault.transactions.sorted { $0.dateParsed > $1.dateParsed }
            accounts = vault.accounts
            budgets = vault.budgets
            recurringRules = vault.recurringRules
            customCategories = vault.customCategories
            errorMessage = nil
        } catch {
            errorMessage = "Could not load vault: \(error.localizedDescription)"
        }
    }

    func previousMonth() {
        if let prev = Calendar.current.date(byAdding: .month, value: -1, to: selectedMonth) {
            selectedMonth = prev
        }
    }

    func nextMonth() {
        guard canGoToNextMonth,
              let next = Calendar.current.date(byAdding: .month, value: 1, to: selectedMonth) else {
            return
        }
        selectedMonth = next
    }

    var canGoToNextMonth: Bool {
        let calendar = Calendar.current
        let selectedStart = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedMonth)) ?? selectedMonth
        let currentStart = calendar.date(from: calendar.dateComponents([.year, .month], from: Date())) ?? Date()
        return selectedStart < currentStart
    }

    func selectedMonthTitle(locale: Locale) -> String {
        selectedMonth.formatted(.dateTime.year().month(.wide).locale(locale))
    }

    func groupTransactionsByMonth(from source: [Transaction]? = nil) -> TransactionGroup {
        let items = source ?? transactions
        guard !items.isEmpty else { return [:] }
        return TransactionGroup(grouping: items) { $0.month }
    }

    // MARK: - Transactions CRUD

    func addTransaction(_ transaction: Transaction) {
        transactions.append(transaction)
        sortAndPersist()
    }

    func updateTransaction(_ transaction: Transaction) {
        guard let index = transactions.firstIndex(where: { $0.id == transaction.id }) else { return }
        var updated = transaction
        updated.isEdited = true
        transactions[index] = updated
        sortAndPersist()
    }

    func deleteTransaction(id: String) {
        transactions.removeAll { $0.id == id }
        persist()
    }

    func resetAllTransactions() {
        do {
            try storage.deleteAll()
            transactions = []
            accounts = WalletAccount.defaults
            budgets = []
            recurringRules = []
            customCategories = []
            errorMessage = nil
        } catch {
            errorMessage = "Could not reset data: \(error.localizedDescription)"
        }
    }

    // MARK: - Accounts, Budgets, Recurring, Custom Categories

    func balance(for account: WalletAccount) -> Double {
        let delta = transactions
            .filter { $0.account == account.name }
            .reduce(0) { $0 + $1.signedAmount }
        return (account.initialBalance + delta).roundedTo2Digits()
    }

    func addAccount(_ account: WalletAccount) {
        accounts.append(account)
        persist()
    }

    func deleteAccount(id: String) {
        guard accounts.count > 1 else { return }
        accounts.removeAll { $0.id == id }
        persist()
    }

    func upsertBudget(_ budget: CategoryBudget) {
        if let index = budgets.firstIndex(where: { $0.id == budget.id }) {
            budgets[index] = budget
        } else {
            budgets.append(budget)
        }
        persist()
    }

    func deleteBudget(id: String) {
        budgets.removeAll { $0.id == id }
        persist()
    }

    func addRecurringRule(_ rule: RecurringRule) {
        recurringRules.append(rule)
        persist()
        _ = applyDueRecurringRules()
    }

    func toggleRecurringRule(id: String) {
        guard let index = recurringRules.firstIndex(where: { $0.id == id }) else { return }
        recurringRules[index].isActive.toggle()
        persist()
    }

    func deleteRecurringRule(id: String) {
        recurringRules.removeAll { $0.id == id }
        persist()
    }

    @discardableResult
    func applyDueRecurringRules(referenceDate: Date = Date()) -> Int {
        let calendar = Calendar.current
        let monthKeyFormatter = DateFormatter()
        monthKeyFormatter.dateFormat = "yyyy-MM"
        monthKeyFormatter.locale = Locale(identifier: "en_US_POSIX")
        let currentMonthKey = monthKeyFormatter.string(from: referenceDate)
        let currentDay = calendar.component(.day, from: referenceDate)
        let dayRange = calendar.range(of: .day, in: .month, for: referenceDate)?.upperBound ?? 28

        var addedCount = 0
        for index in recurringRules.indices {
            let rule = recurringRules[index]
            guard rule.isActive,
                  rule.lastAppliedMonth != currentMonthKey,
                  currentDay >= min(rule.dayOfMonth, dayRange - 1) else {
                continue
            }

            var components = calendar.dateComponents([.year, .month], from: referenceDate)
            components.day = min(rule.dayOfMonth, dayRange - 1)
            let txDate = calendar.date(from: components) ?? referenceDate

            let isTransfer = rule.categoryId == Category.transfer.id || rule.categoryId == Category.creditCardPayment.id
            let isExpense = rule.type == TransactionType.debit.rawValue && !isTransfer

            let tx = Transaction(
                date: txDate.isoString(),
                account: rule.account,
                merchant: rule.merchant,
                amount: rule.amount,
                type: rule.type,
                categoryId: rule.categoryId,
                category: rule.category,
                isTransfer: isTransfer,
                isExpense: isExpense,
                note: rule.note.isEmpty ? "Recurring" : rule.note
            )
            transactions.append(tx)
            recurringRules[index].lastAppliedMonth = currentMonthKey
            addedCount += 1
        }

        if addedCount > 0 {
            sortAndPersist()
        }
        return addedCount
    }

    func addCustomCategory(name: String, iconKey: String) {
        let maxId = max(1000, (customCategories.map(\.id).max() ?? 1000))
        let newCategory = CustomCategory(id: maxId + 1, name: name, iconKey: iconKey)
        customCategories.append(newCategory)
        persist()
    }

    func deleteCustomCategory(id: Int) {
        customCategories.removeAll { $0.id == id }
        persist()
    }

    // MARK: - Monthly Analytics

    private var selectedMonthTransactions: [Transaction] {
        let calendar = Calendar.current
        return transactions.filter { calendar.isDate($0.dateParsed, equalTo: selectedMonth, toGranularity: .month) }
    }

    var monthlyIncome: Double {
        selectedMonthTransactions
            .filter { $0.type == TransactionType.credit.rawValue && !$0.isTransfer }
            .reduce(0) { $0 + $1.amount }
            .roundedTo2Digits()
    }

    var monthlyExpense: Double {
        selectedMonthTransactions
            .filter { $0.isExpense }
            .reduce(0) { $0 + $1.amount }
            .roundedTo2Digits()
    }

    var monthlyBalance: Double {
        (monthlyIncome - monthlyExpense).roundedTo2Digits()
    }

    func accumulateDailyExpenses() -> [DailyExpensePoint] {
        let expenses = selectedMonthTransactions.filter { $0.isExpense }
        guard !expenses.isEmpty else { return [] }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedMonth)),
              let nextMonth = calendar.date(byAdding: .month, value: 1, to: startOfMonth),
              let endOfMonth = calendar.date(byAdding: .day, value: -1, to: nextMonth) else {
            return []
        }

        let isCurrentMonth = calendar.isDate(selectedMonth, equalTo: today, toGranularity: .month)
        let latestExpenseDay = expenses.map { calendar.startOfDay(for: $0.dateParsed) }.max() ?? endOfMonth
        let endDay = isCurrentMonth ? max(today, latestExpenseDay) : endOfMonth

        var sum: Double = .zero
        var points: [DailyExpensePoint] = []
        var day = startOfMonth

        while day <= endDay {
            let dailyTotal = expenses
                .filter { calendar.isDate($0.dateParsed, inSameDayAs: day) }
                .reduce(0) { $0 + $1.amount }
            sum = (sum + dailyTotal).roundedTo2Digits()
            points.append(DailyExpensePoint(date: day, total: sum))

            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = nextDay
        }
        return points
    }

    func topExpenseCategories(limit: Int = 4) -> [CategorySpendingSummary] {
        let expenses = selectedMonthTransactions.filter { $0.isExpense }
        let totalExpense = expenses.reduce(0) { $0 + $1.amount }
        guard totalExpense > 0 else { return [] }

        let grouped = Dictionary(grouping: expenses) { $0.category }
        let summaries = grouped.map { category, items in
            let categoryTotal = items.reduce(0) { $0 + $1.amount }.roundedTo2Digits()
            let icon = items.first.map { Category.resolveIcon(categoryId: $0.categoryId, customCategories: customCategories) } ?? .question
            return CategorySpendingSummary(
                category: category,
                icon: icon,
                total: categoryTotal,
                share: categoryTotal / totalExpense
            )
        }
        return Array(summaries.sorted { $0.total > $1.total }.prefix(limit))
    }

    func budgetStatuses() -> [BudgetStatus] {
        let expenses = selectedMonthTransactions.filter { $0.isExpense }
        return budgets.map { budget in
            let spent: Double
            if budget.isOverall {
                spent = monthlyExpense
            } else {
                spent = expenses
                    .filter { $0.category == budget.categoryName }
                    .reduce(0) { $0 + $1.amount }
                    .roundedTo2Digits()
            }
            return BudgetStatus(
                id: budget.id,
                title: budget.isOverall ? "Monthly Budget" : budget.categoryName,
                spent: spent,
                limit: budget.monthlyLimit,
                isOverall: budget.isOverall
            )
        }
        .sorted {
            if $0.isOverall != $1.isOverall { return $0.isOverall }
            return $0.ratio > $1.ratio
        }
    }

    // MARK: - Import / Export

    func exportCSV() -> String {
        TransactionStorage.exportCSV(transactions)
    }

    @discardableResult
    func importCSV(_ text: String) -> Int {
        let parsed = TransactionStorage.importCSV(text, customCategories: customCategories)
        guard !parsed.isEmpty else { return 0 }
        transactions.append(contentsOf: parsed)
        sortAndPersist()
        return parsed.count
    }

    func exportEncryptedBackup(password: String) throws -> Data {
        try TransactionStorage.exportEncryptedBackup(currentVault(), password: password)
    }

    func importEncryptedBackup(_ data: Data, password: String) throws {
        let restored = try TransactionStorage.importEncryptedBackup(data, password: password)
        transactions = restored.transactions.sorted { $0.dateParsed > $1.dateParsed }
        accounts = restored.accounts
        budgets = restored.budgets
        recurringRules = restored.recurringRules
        customCategories = restored.customCategories
        persist()
    }

    // MARK: - Persistence

    private func currentVault() -> TrackletVault {
        TrackletVault(
            transactions: transactions,
            accounts: accounts,
            budgets: budgets,
            recurringRules: recurringRules,
            customCategories: customCategories
        )
    }

    private func sortAndPersist() {
        transactions.sort { $0.dateParsed > $1.dateParsed }
        persist()
    }

    private func persist() {
        do {
            try storage.saveVault(currentVault())
            errorMessage = nil
        } catch {
            errorMessage = "Could not save vault: \(error.localizedDescription)"
        }
    }
}
