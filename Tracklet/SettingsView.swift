//
//  SettingsView.swift
//  Tracklet
//

import SwiftUI
import UniformTypeIdentifiers

private struct CSVExportFile: Transferable {
    let csv: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { item in
            Data(item.csv.utf8)
        }
    }
}

private struct EncryptedBackupFile: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .data) { item in
            item.data
        }
    }
}

struct SettingsView: View {
    private enum ImportKind {
        case csv
        case encryptedBackup
    }

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var securityManager: SecurityManager
    @EnvironmentObject var preferences: AppPreferences

    @State private var showResetConfirm = false
    @State private var statusAlertTitle = ""
    @State private var statusAlertMessage: String?

    @State private var isImportingFile = false
    @State private var activeImportKind: ImportKind = .csv

    @State private var isShowingBackupPasswordSheet = false
    @State private var isExportingBackupMode = true
    @State private var backupPassword = ""
    @State private var pendingBackupData: Data?
    @State private var preparedBackupData: Data?

    private var appLockBinding: Binding<Bool> {
        Binding(
            get: { securityManager.isAppLockEnabled },
            set: { newValue in
                let reason = newValue
                    ? "Enable App Lock for Tracklet."
                    : "Disable App Lock for Tracklet."
                securityManager.authenticate(reason: reason) {
                    securityManager.isAppLockEnabled = newValue
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(preferences.t("Preferences", "Preferensi")) {
                    Picker(preferences.t("Currency", "Mata Uang"), selection: $preferences.currencyCode) {
                        ForEach(AppPreferences.supportedCurrencies, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }

                    Picker(preferences.t("Language", "Bahasa"), selection: $preferences.appLanguage) {
                        Text("English").tag("en")
                        Text("Bahasa Indonesia").tag("id")
                    }
                }

                Section(preferences.t("Manage", "Kelola")) {
                    NavigationLink {
                        BudgetsView()
                    } label: {
                        Label(preferences.t("Monthly Budgets", "Anggaran Bulanan"), systemImage: "chart.bar")
                    }

                    NavigationLink {
                        AccountsView()
                    } label: {
                        Label(preferences.t("Wallets & Accounts", "Dompet & Rekening"), systemImage: "wallet.pass")
                    }

                    NavigationLink {
                        RecurringRulesView()
                    } label: {
                        Label(preferences.t("Recurring Transactions", "Transaksi Berulang"), systemImage: "repeat")
                    }

                    NavigationLink {
                        CustomCategoriesView()
                    } label: {
                        Label(preferences.t("Custom Categories", "Kategori Kustom"), systemImage: "tag")
                    }
                }

                Section {
                    Toggle("\(preferences.t("App Lock", "Kunci Aplikasi")) (\(securityManager.biometryName))", isOn: appLockBinding)
                    Toggle(preferences.t("Hide Balances", "Sembunyikan Saldo"), isOn: $securityManager.hideBalances)
                } header: {
                    Text(preferences.t("Security & Privacy", "Keamanan & Privasi"))
                } footer: {
                    Text(preferences.t(
                        "Transactions are stored locally in an AES-256-GCM encrypted vault protected by a Keychain key and excluded from cloud backups.",
                        "Transaksi disimpan lokal dalam vault terenkripsi AES-256-GCM dengan kunci di Keychain dan dikecualikan dari backup cloud."
                    ))
                }

                Section(preferences.t("Data & Backup", "Data & Cadangan")) {
                    if !transactionListVM.transactions.isEmpty {
                        ShareLink(
                            item: CSVExportFile(csv: transactionListVM.exportCSV()),
                            preview: SharePreview("Tracklet-Transactions.csv")
                        ) {
                            Label(preferences.t("Export CSV", "Ekspor CSV"), systemImage: "square.and.arrow.up")
                        }
                    }

                    Button {
                        activeImportKind = .csv
                        isImportingFile = true
                    } label: {
                        Label(preferences.t("Import CSV", "Impor CSV"), systemImage: "square.and.arrow.down")
                    }

                    Button {
                        isExportingBackupMode = true
                        backupPassword = ""
                        preparedBackupData = nil
                        isShowingBackupPasswordSheet = true
                    } label: {
                        Label(preferences.t("Create Encrypted Backup", "Buat Backup Terenkripsi"), systemImage: "lock.doc")
                    }

                    Button {
                        activeImportKind = .encryptedBackup
                        isImportingFile = true
                    } label: {
                        Label(preferences.t("Restore Encrypted Backup", "Pulihkan Backup Terenkripsi"), systemImage: "arrow.clockwise.icloud")
                    }

                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label(preferences.t("Reset All Data", "Hapus Semua Data"), systemImage: "trash")
                    }
                    .disabled(transactionListVM.transactions.isEmpty && transactionListVM.budgets.isEmpty && transactionListVM.recurringRules.isEmpty)
                }
            }
            .navigationTitle(preferences.t("Settings", "Pengaturan"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(preferences.t("Done", "Selesai")) {
                        dismiss()
                    }
                }
            }
            .fileImporter(
                isPresented: $isImportingFile,
                allowedContentTypes: activeImportKind == .csv ? [.commaSeparatedText, .plainText] : [.data]
            ) { result in
                handleFileImport(result)
            }
            .sheet(isPresented: $isShowingBackupPasswordSheet) {
                backupPasswordSheet
            }
            .onChange(of: securityManager.authError) { _, newValue in
                if let newValue {
                    statusAlertTitle = preferences.t("Authentication Required", "Autentikasi Diperlukan")
                    statusAlertMessage = newValue
                }
            }
            .alert(statusAlertTitle, isPresented: Binding(
                get: { statusAlertMessage != nil },
                set: { if !$0 { statusAlertMessage = nil } }
            )) {
                Button("OK", role: .cancel) { statusAlertMessage = nil }
            } message: {
                Text(statusAlertMessage ?? "")
            }
            .alert(preferences.t("Reset all data?", "Hapus semua data?"), isPresented: $showResetConfirm) {
                Button(preferences.t("Delete Everything", "Hapus Semua"), role: .destructive) {
                    transactionListVM.resetAllTransactions()
                }
                Button(preferences.t("Cancel", "Batal"), role: .cancel) {}
            } message: {
                Text(preferences.t("This permanently deletes your encrypted local vault.", "Ini akan menghapus permanen vault lokal terenkripsi Anda."))
            }
        }
    }

    private var backupPasswordSheet: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField(preferences.t("Password (min 6 characters)", "Kata sandi (min 6 karakter)"), text: $backupPassword)
                } footer: {
                    Text(preferences.t(
                        "Keep this password safe. It is required to decrypt your .tracklet backup.",
                        "Simpan kata sandi ini dengan aman. Kata sandi diperlukan untuk membuka backup .tracklet."
                    ))
                }

                if isExportingBackupMode, let preparedBackupData {
                    Section {
                        ShareLink(
                            item: EncryptedBackupFile(data: preparedBackupData),
                            preview: SharePreview("Tracklet-Backup.tracklet")
                        ) {
                            Label(preferences.t("Share Encrypted Backup", "Bagikan Backup Terenkripsi"), systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle(isExportingBackupMode ? preferences.t("Encrypt Backup", "Enkripsi Backup") : preferences.t("Decrypt Backup", "Dekripsi Backup"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(preferences.t("Close", "Tutup")) {
                        isShowingBackupPasswordSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isExportingBackupMode ? preferences.t("Generate", "Buat") : preferences.t("Restore", "Pulihkan")) {
                        processBackupPasswordAction()
                    }
                    .bold()
                    .disabled(backupPassword.count < 6)
                }
            }
        }
    }

    private func handleFileImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            statusAlertTitle = preferences.t("Import Failed", "Impor Gagal")
            statusAlertMessage = error.localizedDescription
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            do {
                let data = try Data(contentsOf: url)
                if activeImportKind == .csv {
                    guard let text = String(data: data, encoding: .utf8) else {
                        throw TransactionStorageError.invalidBackupFormat
                    }
                    let count = transactionListVM.importCSV(text)
                    statusAlertTitle = preferences.t("CSV Import", "Impor CSV")
                    statusAlertMessage = count > 0
                        ? preferences.t("Imported \(count) transactions.", "Berhasil mengimpor \(count) transaksi.")
                        : preferences.t("No valid rows found in CSV.", "Tidak ditemukan baris valid pada CSV.")
                } else {
                    pendingBackupData = data
                    isExportingBackupMode = false
                    backupPassword = ""
                    isShowingBackupPasswordSheet = true
                }
            } catch {
                statusAlertTitle = preferences.t("Import Failed", "Impor Gagal")
                statusAlertMessage = error.localizedDescription
            }
        }
    }

    private func processBackupPasswordAction() {
        do {
            if isExportingBackupMode {
                preparedBackupData = try transactionListVM.exportEncryptedBackup(password: backupPassword)
            } else if let pendingBackupData {
                try transactionListVM.importEncryptedBackup(pendingBackupData, password: backupPassword)
                isShowingBackupPasswordSheet = false
                statusAlertTitle = preferences.t("Restore Complete", "Pemulihan Berhasil")
                statusAlertMessage = preferences.t("Encrypted backup restored.", "Backup terenkripsi berhasil dipulihkan.")
            }
        } catch {
            isShowingBackupPasswordSheet = false
            statusAlertTitle = preferences.t("Backup Error", "Kesalahan Backup")
            statusAlertMessage = error.localizedDescription
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(TransactionListViewModel())
        .environmentObject(SecurityManager())
        .environmentObject(AppPreferences())
}
