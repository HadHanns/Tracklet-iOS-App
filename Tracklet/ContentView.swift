//
//  ContentView.swift
//  Tracklet
//

import Charts
import SwiftUI
import SwiftUIFontIcon

struct ContentView: View {
    @AppStorage("currentPage") var currentPage = 1

    var body: some View {
        if currentPage > totalPages {
            Home()
        } else {
            OnboardingScreen()
        }
    }
}

struct Home: View {
    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var securityManager: SecurityManager
    @EnvironmentObject var preferences: AppPreferences

    @State private var isShowingTransactionForm = false
    @State private var isShowingSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let errorMessage = transactionListVM.errorMessage {
                        errorBanner(errorMessage)
                    }

                    monthNavigationBar
                    summaryCard
                    walletsStrip

                    let budgets = Array(transactionListVM.budgetStatuses().prefix(3))
                    if !budgets.isEmpty {
                        budgetCard(budgets)
                    }

                    spendingChartCard

                    let topCategories = transactionListVM.topExpenseCategories()
                    if !topCategories.isEmpty {
                        topCategoriesCard(topCategories)
                    }

                    RecentTransactionList()
                }
                .padding()
                .frame(maxWidth: .infinity)
            }
            .background(Color.Background)
            .navigationTitle(preferences.t("Overview", "Ringkasan"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isShowingTransactionForm = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.Icon)
                    }
                    .accessibilityLabel(preferences.t("Add transaction", "Tambah transaksi"))
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.body)
                            .foregroundStyle(Color.Icon)
                    }
                    .accessibilityLabel(preferences.t("Settings", "Pengaturan"))
                }
            }
            .sheet(isPresented: $isShowingTransactionForm) {
                TransactionFormView()
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
        }
        .tint(Color.Icon)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.primary)
            Spacer()
            Button(preferences.t("Dismiss", "Tutup")) {
                transactionListVM.errorMessage = nil
            }
            .font(.footnote.bold())
        }
        .padding()
        .background(Color.systemBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var monthNavigationBar: some View {
        HStack {
            Button {
                transactionListVM.previousMonth()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.bold())
                    .frame(width: 36, height: 36)
                    .background(Color.systemBackground)
                    .clipShape(Circle())
            }
            .accessibilityLabel(preferences.t("Previous month", "Bulan sebelumnya"))

            Spacer()

            Text(transactionListVM.selectedMonthTitle(locale: preferences.locale))
                .font(.headline)

            Spacer()

            Button {
                transactionListVM.nextMonth()
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
                    .frame(width: 36, height: 36)
                    .background(Color.systemBackground)
                    .clipShape(Circle())
            }
            .disabled(!transactionListVM.canGoToNextMonth)
            .opacity(transactionListVM.canGoToNextMonth ? 1 : 0.35)
            .accessibilityLabel(preferences.t("Next month", "Bulan berikutnya"))
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(preferences.t("Net Balance", "Saldo Bersih"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    securityManager.hideBalances.toggle()
                } label: {
                    Image(systemName: securityManager.hideBalances ? "eye.slash" : "eye")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 32, alignment: .trailing)
                }
                .accessibilityLabel(securityManager.hideBalances ? "Show balances" : "Hide balances")
            }

            Text(preferences.formatCurrency(transactionListVM.monthlyBalance, hidden: securityManager.hideBalances))
                .font(.title.bold())
                .foregroundStyle(transactionListVM.monthlyBalance < 0 ? .red : .primary)

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(preferences.t("Income", "Pemasukan"), systemImage: "arrow.down.left")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(preferences.formatCurrency(transactionListVM.monthlyIncome, hidden: securityManager.hideBalances))
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.Icon)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()
                    .frame(height: 32)

                VStack(alignment: .leading, spacing: 4) {
                    Label(preferences.t("Expense", "Pengeluaran"), systemImage: "arrow.up.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(preferences.formatCurrency(transactionListVM.monthlyExpense, hidden: securityManager.hideBalances))
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .background(Color.systemBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.primary.opacity(0.08), radius: 8, x: 0, y: 4)
    }

    private var walletsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(transactionListVM.accounts) { account in
                    let bal = transactionListVM.balance(for: account)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: account.type.systemImage)
                                .font(.caption)
                                .foregroundStyle(Color.Icon)
                            Text(account.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Text(preferences.formatCurrency(bal, hidden: securityManager.hideBalances))
                            .font(.subheadline.bold())
                            .foregroundStyle(bal < 0 ? .red : .primary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .frame(minWidth: 140, alignment: .leading)
                    .background(Color.systemBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: Color.primary.opacity(0.06), radius: 6, x: 0, y: 3)
                }
            }
        }
    }

    private func budgetCard(_ statuses: [BudgetStatus]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(preferences.t("Budgets", "Anggaran"))
                    .font(.headline)
                Spacer()
                NavigationLink {
                    BudgetsView()
                } label: {
                    Text(preferences.t("Manage", "Atur"))
                        .font(.subheadline)
                        .foregroundStyle(Color.Icon)
                }
            }

            ForEach(statuses) { item in
                let barColor: Color = item.ratio >= 1 ? .red : (item.ratio >= 0.8 ? .orange : Color.Icon)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(item.title)
                            .font(.subheadline)
                        Spacer()
                        Text("\(preferences.formatCurrency(item.spent, hidden: securityManager.hideBalances)) / \(preferences.formatCurrency(item.limit, hidden: securityManager.hideBalances))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: min(max(item.ratio, 0), 1))
                        .tint(barColor)
                }
            }
        }
        .padding()
        .background(Color.systemBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.primary.opacity(0.08), radius: 8, x: 0, y: 4)
    }

    private var spendingChartCard: some View {
        let points = transactionListVM.accumulateDailyExpenses()

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(preferences.t("Monthly Spending", "Pengeluaran Bulanan"))
                    .font(.headline)
                Spacer()
                Text(preferences.formatCurrency(transactionListVM.monthlyExpense, hidden: securityManager.hideBalances))
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.Icon)
            }

            if points.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text(preferences.t("No expenses recorded for this month.", "Belum ada pengeluaran pada bulan ini."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                Chart(points) { point in
                    AreaMark(
                        x: .value("Date", point.date, unit: .day),
                        y: .value("Total", point.total)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.Icon.opacity(0.35), Color.Icon.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Date", point.date, unit: .day),
                        y: .value("Total", point.total)
                    )
                    .foregroundStyle(Color.Icon)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
                .chartYAxis(securityManager.hideBalances ? .hidden : .visible)
                .frame(height: 180)
            }
        }
        .padding()
        .background(Color.systemBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.primary.opacity(0.08), radius: 8, x: 0, y: 4)
    }

    private func topCategoriesCard(_ categories: [CategorySpendingSummary]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(preferences.t("Top Categories", "Kategori Teratas"))
                .font(.headline)

            ForEach(categories) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        FontIcon.text(.awesome5Solid(code: item.icon), fontsize: 14, color: Color.Icon)
                            .frame(width: 22)
                        Text(item.category)
                            .font(.subheadline)
                            .lineLimit(1)
                        Spacer()
                        Text(preferences.formatCurrency(item.total, hidden: securityManager.hideBalances))
                            .font(.subheadline.bold())
                    }

                    ProgressView(value: min(max(item.share, 0), 1))
                        .tint(Color.Icon)
                }
            }
        }
        .padding()
        .background(Color.systemBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.primary.opacity(0.08), radius: 8, x: 0, y: 4)
    }
}

var totalPages = 3

struct OnboardingScreen: View {
    @AppStorage("currentPage") var currentPage = 1

    var body: some View {
        ZStack {
            if currentPage == 1 {
                ScreenView(
                    image: "1",
                    title: "Track Your Transactions",
                    details: "Record every transaction in Tracklet and group it by category so you always know where your money goes."
                )
            } else if currentPage == 2 {
                ScreenView(
                    image: "2",
                    title: "Neatly Kept Records",
                    details: "Your transaction history stays organized, searchable, and encrypted locally on your device."
                )
            } else if currentPage == 3 {
                ScreenView(
                    image: "3",
                    title: "Clear Spending Charts",
                    details: "Follow your monthly spending trend, budgets, and wallets at a glance."
                )
            }
        }
        .background(Color.Background.ignoresSafeArea())
    }
}

struct ScreenView: View {
    @AppStorage("currentPage") var currentPage = 1

    var image: String
    var title: String
    var details: String

    var body: some View {
        VStack {
            HStack {
                if currentPage == 1 {
                    (Text("Hi there, ") + Text("Trackies!").foregroundColor(Color.Icon))
                        .font(.title.weight(.semibold))
                } else {
                    Button {
                        currentPage -= 1
                    } label: {
                        Image(systemName: "chevron.left")
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.primary.opacity(0.35))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Previous page")
                }

                Spacer()

                Button {
                    currentPage = 4
                } label: {
                    Text("Skip")
                        .fontWeight(.semibold)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .padding()
            .foregroundStyle(.primary)

            Spacer(minLength: 0)

            Image(image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .padding(.horizontal, 16)
                .frame(height: 280)

            Spacer(minLength: 40)

            Text(title)
                .font(.title.bold())
                .padding(.top)
                .padding(.bottom, 5)
                .foregroundStyle(Color.Icon)
                .multilineTextAlignment(.center)

            Text(details)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .multilineTextAlignment(.center)

            Spacer(minLength: 0)

            HStack {
                ForEach(1...3, id: \.self) { index in
                    (currentPage == index ? Color.Icon : Color.gray.opacity(0.4))
                        .frame(height: 4)
                }
            }
            .padding(.horizontal, 35)
            .padding(.bottom, 12)

            Button {
                if currentPage <= totalPages {
                    currentPage += 1
                } else {
                    currentPage = 1
                }
            } label: {
                Text(currentPage == 3 ? "Start Tracking" : "Next")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundColor(.white)
                    .background(Color.Icon)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.horizontal)
                    .padding(.bottom, 12)
            }
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static let transactionListVM: TransactionListViewModel = {
        let vm = TransactionListViewModel()
        vm.transactions = transactionListPreviewData
        return vm
    }()

    static var previews: some View {
        ContentView()
            .environmentObject(transactionListVM)
            .environmentObject(SecurityManager())
            .environmentObject(AppPreferences())
    }
}
