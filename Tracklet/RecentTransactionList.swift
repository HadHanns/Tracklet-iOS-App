//
//  RecentTransactionList.swift
//  Tracklet
//

import SwiftUI

struct RecentTransactionList: View {
    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var securityManager: SecurityManager
    @EnvironmentObject var preferences: AppPreferences

    @State private var editingTransaction: Transaction?
    @State private var isShowingAddForm = false

    var body: some View {
        let recent = Array(transactionListVM.transactions.prefix(5))

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(preferences.t("Recent Transactions", "Transaksi Terbaru"))
                    .font(.headline)

                Spacer()

                if !transactionListVM.transactions.isEmpty {
                    NavigationLink {
                        TransactionList()
                    } label: {
                        HStack(spacing: 4) {
                            Text(preferences.t("See All", "Lihat Semua"))
                            Image(systemName: "chevron.right")
                        }
                        .font(.subheadline)
                        .foregroundStyle(Color.Icon)
                    }
                }
            }

            if recent.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text(preferences.t("No transactions yet.", "Belum ada transaksi."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button {
                        isShowingAddForm = true
                    } label: {
                        Text(preferences.t("Add Transaction", "Tambah Transaksi"))
                            .font(.subheadline.bold())
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .foregroundStyle(.white)
                            .background(Color.Icon)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            } else {
                ForEach(Array(recent.enumerated()), id: \.element.id) { index, transaction in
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

                    if index < recent.count - 1 {
                        Divider()
                    }
                }
            }
        }
        .padding()
        .background(Color.systemBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.primary.opacity(0.08), radius: 8, x: 0, y: 4)
        .sheet(item: $editingTransaction) { transaction in
            TransactionFormView(editingTransaction: transaction)
        }
        .sheet(isPresented: $isShowingAddForm) {
            TransactionFormView()
        }
    }
}

struct RecentTransactionList_Preview: PreviewProvider {
    static let transactionListVM: TransactionListViewModel = {
        let vm = TransactionListViewModel()
        vm.transactions = transactionListPreviewData
        return vm
    }()

    static var previews: some View {
        RecentTransactionList()
            .environmentObject(transactionListVM)
            .environmentObject(SecurityManager())
            .environmentObject(AppPreferences())
    }
}
