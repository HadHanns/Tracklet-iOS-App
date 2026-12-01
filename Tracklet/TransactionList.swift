//
//  TransactionList.swift
//  Tracklet
//

import SwiftUI

struct TransactionList: View {
    enum TypeFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case expense = "Expense"
        case income = "Income"
        var id: String { rawValue }
    }

    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var securityManager: SecurityManager
    @EnvironmentObject var preferences: AppPreferences

    @State private var searchText = ""
    @State private var filter: TypeFilter = .all
    @State private var editingTransaction: Transaction?

    private var filteredTransactions: [Transaction] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        return transactionListVM.transactions.filter { tx in
            let matchesType: Bool
            switch filter {
            case .all:
                matchesType = true
            case .expense:
                matchesType = tx.isExpense
            case .income:
                matchesType = tx.type == TransactionType.credit.rawValue && !tx.isTransfer
            }

            guard matchesType else { return false }
            guard !query.isEmpty else { return true }

            return tx.merchant.localizedCaseInsensitiveContains(query)
                || tx.category.localizedCaseInsensitiveContains(query)
                || tx.account.localizedCaseInsensitiveContains(query)
                || tx.note.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        Group {
            if transactionListVM.transactions.isEmpty {
                ContentUnavailableView(
                    preferences.t("No Transactions", "Belum Ada Transaksi"),
                    systemImage: "list.bullet.rectangle",
                    description: Text(preferences.t("Tap + on Overview to record your first transaction.", "Ketuk + di Ringkasan untuk mencatat transaksi pertama."))
                )
            } else if filteredTransactions.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                List {
                    ForEach(Array(transactionListVM.groupTransactionsByMonth(from: filteredTransactions)), id: \.key) { month, transactions in
                        Section {
                            ForEach(transactions) { transaction in
                                Button {
                                    editingTransaction = transaction
                                } label: {
                                    TransactionRow(
                                        transaction: transaction,
                                        hideAmount: securityManager.hideBalances,
                                        currencyCode: preferences.currencyCode,
                                        locale: preferences.locale,
                                        customCategories: transactionListVM.customCategories
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        transactionListVM.deleteTransaction(id: transaction.id)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                        } header: {
                            Text(month)
                        }
                        .listSectionSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
            }
        }
        .safeAreaInset(edge: .top) {
            if !transactionListVM.transactions.isEmpty {
                Picker("Filter", selection: $filter) {
                    ForEach(TypeFilter.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
        }
        .searchable(text: $searchText, prompt: preferences.t("Search merchant, category, wallet, or note", "Cari merchant, kategori, dompet, atau catatan"))
        .navigationTitle(preferences.t("Transactions", "Transaksi"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingTransaction) { transaction in
            TransactionFormView(editingTransaction: transaction)
        }
    }
}

struct TransactionList_Previews: PreviewProvider {
    static let transactionListVM: TransactionListViewModel = {
        let vm = TransactionListViewModel()
        vm.transactions = transactionListPreviewData
        return vm
    }()

    static var previews: some View {
        NavigationStack {
            TransactionList()
        }
        .environmentObject(transactionListVM)
        .environmentObject(SecurityManager())
        .environmentObject(AppPreferences())
    }
}
