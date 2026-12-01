//
//  ManageFeaturesViews.swift
//  Tracklet
//

import SwiftUI
import SwiftUIFontIcon

struct BudgetsView: View {
    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var securityManager: SecurityManager
    @EnvironmentObject var preferences: AppPreferences

    @State private var isShowingAdd = false
    @State private var selectedTarget = CategoryBudget.overallID
    @State private var limitInput = ""
    @State private var errorText: String?

    var body: some View {
        List {
            let statuses = transactionListVM.budgetStatuses()
            if statuses.isEmpty {
                ContentUnavailableView(
                    preferences.t("No Budgets Set", "Belum Ada Anggaran"),
                    systemImage: "chart.bar.doc.horizontal",
                    description: Text(preferences.t("Add a monthly or category budget to track spending limits.", "Tambahkan batas anggaran bulanan atau per kategori."))
                )
            } else {
                ForEach(statuses) { status in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(status.title)
                                .font(.headline)
                            Spacer()
                            Text("\(Int(min(status.ratio, 9.99) * 100))%")
                                .font(.caption.bold())
                                .foregroundStyle(color(for: status.ratio))
                        }

                        ProgressView(value: min(max(status.ratio, 0), 1))
                            .tint(color(for: status.ratio))

                        HStack {
                            Text(preferences.formatCurrency(status.spent, hidden: securityManager.hideBalances))
                            Spacer()
                            Text(preferences.t("Limit: ", "Batas: ") + preferences.formatCurrency(status.limit, hidden: securityManager.hideBalances))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    .swipeActions {
                        Button(role: .destructive) {
                            transactionListVM.deleteBudget(id: status.id)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle(preferences.t("Budgets", "Anggaran"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    limitInput = ""
                    selectedTarget = CategoryBudget.overallID
                    isShowingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $isShowingAdd) {
            NavigationStack {
                Form {
                    Picker(preferences.t("Target", "Target"), selection: $selectedTarget) {
                        Text(preferences.t("Overall Monthly Budget", "Anggaran Bulanan Total"))
                            .tag(CategoryBudget.overallID)
                        ForEach(Category.allWithCustom(transactionListVM.customCategories), id: \.name) { cat in
                            Text(cat.name).tag(cat.name)
                        }
                    }
                    TextField(preferences.t("Monthly Limit", "Batas Bulanan"), text: $limitInput)
                        .keyboardType(.decimalPad)
                }
                .navigationTitle(preferences.t("Set Budget", "Atur Anggaran"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(preferences.t("Cancel", "Batal")) { isShowingAdd = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(preferences.t("Save", "Simpan")) { saveBudget() }
                            .bold()
                    }
                }
                .alert(preferences.t("Invalid Input", "Input Tidak Valid"), isPresented: Binding(
                    get: { errorText != nil },
                    set: { if !$0 { errorText = nil } }
                )) {
                    Button("OK", role: .cancel) { errorText = nil }
                } message: {
                    Text(errorText ?? "")
                }
            }
        }
    }

    private func color(for ratio: Double) -> Color {
        if ratio >= 1 { return .red }
        if ratio >= 0.8 { return .orange }
        return Color.Icon
    }

    private func saveBudget() {
        let normalized = limitInput.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite, value > 0, value <= 1_000_000_000_000 else {
            errorText = preferences.t("Enter a valid positive limit.", "Masukkan nominal batas yang valid.")
            return
        }
        let budget = CategoryBudget(
            id: selectedTarget,
            categoryName: selectedTarget == CategoryBudget.overallID ? "Monthly Budget" : selectedTarget,
            monthlyLimit: value.roundedTo2Digits()
        )
        transactionListVM.upsertBudget(budget)
        isShowingAdd = false
    }
}

struct AccountsView: View {
    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var securityManager: SecurityManager
    @EnvironmentObject var preferences: AppPreferences

    @State private var isShowingAdd = false
    @State private var name = ""
    @State private var institution = ""
    @State private var walletType: WalletType = .bank
    @State private var initialBalanceText = "0"
    @State private var errorText: String?

    var body: some View {
        List {
            ForEach(transactionListVM.accounts) { account in
                HStack(spacing: 12) {
                    Image(systemName: account.type.systemImage)
                        .font(.title3)
                        .foregroundStyle(Color.Icon)
                        .frame(width: 32)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(account.name)
                            .font(.headline)
                        Text(account.institution.isEmpty ? account.type.displayName : account.institution)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Text(preferences.formatCurrency(transactionListVM.balance(for: account), hidden: securityManager.hideBalances))
                        .font(.subheadline.bold())
                }
                .swipeActions {
                    if transactionListVM.accounts.count > 1 {
                        Button(role: .destructive) {
                            transactionListVM.deleteAccount(id: account.id)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle(preferences.t("Wallets & Accounts", "Dompet & Rekening"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    name = ""
                    institution = ""
                    initialBalanceText = "0"
                    isShowingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $isShowingAdd) {
            NavigationStack {
                Form {
                    TextField(preferences.t("Account Name", "Nama Rekening"), text: $name)
                    TextField(preferences.t("Institution (optional)", "Bank / Penyedia (opsional)"), text: $institution)
                    Picker(preferences.t("Type", "Tipe"), selection: $walletType) {
                        ForEach(WalletType.allCases) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    TextField(preferences.t("Initial Balance", "Saldo Awal"), text: $initialBalanceText)
                        .keyboardType(.decimalPad)
                }
                .navigationTitle(preferences.t("Add Wallet", "Tambah Dompet"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(preferences.t("Cancel", "Batal")) { isShowingAdd = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(preferences.t("Save", "Simpan")) { saveAccount() }
                            .bold()
                    }
                }
                .alert(preferences.t("Invalid Input", "Input Tidak Valid"), isPresented: Binding(
                    get: { errorText != nil },
                    set: { if !$0 { errorText = nil } }
                )) {
                    Button("OK", role: .cancel) { errorText = nil }
                } message: {
                    Text(errorText ?? "")
                }
            }
        }
    }

    private func saveAccount() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, trimmedName.count <= 40 else {
            errorText = preferences.t("Enter a wallet name (1 to 40 characters).", "Masukkan nama dompet (1 hingga 40 karakter).")
            return
        }
        let normalizedBalance = initialBalanceText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        let balance = Double(normalizedBalance) ?? 0
        guard balance.isFinite, abs(balance) <= 1_000_000_000_000 else {
            errorText = preferences.t("Initial balance is out of range.", "Saldo awal di luar batas.")
            return
        }

        let account = WalletAccount(
            id: UUID().uuidString,
            name: trimmedName,
            institution: institution.trimmingCharacters(in: .whitespacesAndNewlines),
            type: walletType,
            initialBalance: balance.roundedTo2Digits()
        )
        transactionListVM.addAccount(account)
        isShowingAdd = false
    }
}

struct RecurringRulesView: View {
    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var securityManager: SecurityManager
    @EnvironmentObject var preferences: AppPreferences

    @State private var isShowingAdd = false
    @State private var merchant = ""
    @State private var amountText = ""
    @State private var type = TransactionType.debit.rawValue
    @State private var categoryId = Category.billsAndUtilities.id
    @State private var accountName = ""
    @State private var dayOfMonth = 1
    @State private var errorText: String?

    var body: some View {
        List {
            if transactionListVM.recurringRules.isEmpty {
                ContentUnavailableView(
                    preferences.t("No Recurring Transactions", "Belum Ada Transaksi Berulang"),
                    systemImage: "repeat",
                    description: Text(preferences.t("Schedule monthly bills or salary to log automatically.", "Jadwalkan tagihan atau gaji bulanan agar tercatat otomatis."))
                )
            } else {
                ForEach(transactionListVM.recurringRules) { rule in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(rule.merchant)
                                .font(.headline)
                            Text("\(rule.category) · Day \(rule.dayOfMonth)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(preferences.formatCurrency(rule.amount, hidden: securityManager.hideBalances))
                            .font(.subheadline.bold())
                            .foregroundStyle(rule.type == TransactionType.credit.rawValue ? Color.Icon : .primary)

                        Toggle("", isOn: Binding(
                            get: { rule.isActive },
                            set: { _ in transactionListVM.toggleRecurringRule(id: rule.id) }
                        ))
                        .labelsHidden()
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            transactionListVM.deleteRecurringRule(id: rule.id)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle(preferences.t("Recurring", "Transaksi Berulang"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack {
                    if !transactionListVM.recurringRules.isEmpty {
                        Button(preferences.t("Run Due", "Jalankan")) {
                            _ = transactionListVM.applyDueRecurringRules()
                        }
                    }
                    Button {
                        merchant = ""
                        amountText = ""
                        accountName = transactionListVM.accounts.first?.name ?? ""
                        dayOfMonth = Calendar.current.component(.day, from: Date())
                        isShowingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .sheet(isPresented: $isShowingAdd) {
            NavigationStack {
                Form {
                    TextField(preferences.t("Merchant / Description", "Merchant / Keterangan"), text: $merchant)
                    TextField(preferences.t("Amount", "Nominal"), text: $amountText)
                        .keyboardType(.decimalPad)
                    Picker(preferences.t("Category", "Kategori"), selection: $categoryId) {
                        ForEach(Category.allWithCustom(transactionListVM.customCategories), id: \.id) { cat in
                            Text(cat.name).tag(cat.id)
                        }
                    }
                    Picker(preferences.t("Account", "Dompet"), selection: $accountName) {
                        ForEach(transactionListVM.accounts) { acc in
                            Text(acc.name).tag(acc.name)
                        }
                    }
                    Picker(preferences.t("Type", "Tipe"), selection: $type) {
                        Text("Debit").tag(TransactionType.debit.rawValue)
                        Text("Credit").tag(TransactionType.credit.rawValue)
                    }
                    Stepper(preferences.t("Day of month: \(dayOfMonth)", "Tanggal tiap bulan: \(dayOfMonth)"), value: $dayOfMonth, in: 1...28)
                }
                .navigationTitle(preferences.t("New Recurring Rule", "Aturan Berulang Baru"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(preferences.t("Cancel", "Batal")) { isShowingAdd = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(preferences.t("Save", "Simpan")) { saveRule() }
                            .bold()
                    }
                }
                .alert(preferences.t("Invalid Input", "Input Tidak Valid"), isPresented: Binding(
                    get: { errorText != nil },
                    set: { if !$0 { errorText = nil } }
                )) {
                    Button("OK", role: .cancel) { errorText = nil }
                } message: {
                    Text(errorText ?? "")
                }
            }
        }
    }

    private func saveRule() {
        let trimmedMerchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedMerchant.isEmpty, trimmedMerchant.count <= 80 else {
            errorText = preferences.t("Enter a valid merchant name.", "Masukkan nama merchant yang valid.")
            return
        }
        let normalized = amountText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let amount = Double(normalized), amount.isFinite, amount > 0, amount <= 1_000_000_000_000 else {
            errorText = preferences.t("Enter a valid positive amount.", "Masukkan nominal positif yang valid.")
            return
        }

        let categoryName = Category.allWithCustom(transactionListVM.customCategories)
            .first(where: { $0.id == categoryId })?.name ?? "Bills & Utilities"

        let rule = RecurringRule(
            id: UUID().uuidString,
            merchant: trimmedMerchant,
            amount: amount.roundedTo2Digits(),
            type: type,
            categoryId: categoryId,
            category: categoryName,
            account: accountName,
            note: "Recurring",
            dayOfMonth: dayOfMonth,
            lastAppliedMonth: nil,
            isActive: true
        )
        transactionListVM.addRecurringRule(rule)
        isShowingAdd = false
    }
}

struct CustomCategoriesView: View {
    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var preferences: AppPreferences

    @State private var isShowingAdd = false
    @State private var name = ""
    @State private var iconKey = CustomCategory.availableIcons[0].key
    @State private var errorText: String?

    var body: some View {
        List {
            if transactionListVM.customCategories.isEmpty {
                ContentUnavailableView(
                    preferences.t("No Custom Categories", "Belum Ada Kategori Kustom"),
                    systemImage: "tag",
                    description: Text(preferences.t("Create your own categories in addition to built-in ones.", "Buat kategori tambahan selain kategori bawaan."))
                )
            } else {
                ForEach(transactionListVM.customCategories) { cat in
                    HStack(spacing: 14) {
                        FontIcon.text(.awesome5Solid(code: cat.icon), fontsize: 18, color: Color.Icon)
                            .frame(width: 28)
                        Text(cat.name)
                            .font(.body)
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            transactionListVM.deleteCustomCategory(id: cat.id)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle(preferences.t("Custom Categories", "Kategori Kustom"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    name = ""
                    iconKey = CustomCategory.availableIcons[0].key
                    isShowingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $isShowingAdd) {
            NavigationStack {
                Form {
                    TextField(preferences.t("Category Name", "Nama Kategori"), text: $name)
                    Picker(preferences.t("Icon", "Ikon"), selection: $iconKey) {
                        ForEach(CustomCategory.availableIcons, id: \.key) { item in
                            Text(item.label).tag(item.key)
                        }
                    }
                }
                .navigationTitle(preferences.t("New Category", "Kategori Baru"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(preferences.t("Cancel", "Batal")) { isShowingAdd = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(preferences.t("Save", "Simpan")) { saveCategory() }
                            .bold()
                    }
                }
                .alert(preferences.t("Invalid Input", "Input Tidak Valid"), isPresented: Binding(
                    get: { errorText != nil },
                    set: { if !$0 { errorText = nil } }
                )) {
                    Button("OK", role: .cancel) { errorText = nil }
                } message: {
                    Text(errorText ?? "")
                }
            }
        }
    }

    private func saveCategory() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 40 else {
            errorText = preferences.t("Enter a category name (1 to 40 characters).", "Masukkan nama kategori (1 hingga 40 karakter).")
            return
        }
        transactionListVM.addCustomCategory(name: trimmed, iconKey: iconKey)
        isShowingAdd = false
    }
}
