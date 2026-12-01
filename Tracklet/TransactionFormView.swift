//
//  TransactionFormView.swift
//  Tracklet
//

import PhotosUI
import SwiftUI

struct TransactionFormView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var transactionListVM: TransactionListViewModel
    @EnvironmentObject var preferences: AppPreferences

    let editingTransaction: Transaction?

    @State private var merchant: String
    @State private var amount: String
    @State private var date: Date
    @State private var categoryId: Int
    @State private var accountName: String
    @State private var type: TransactionType.RawValue
    @State private var note: String

    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isScanningReceipt = false

    @State private var showError = false
    @State private var errorMessage = ""
    @State private var showDeleteConfirm = false

    init(editingTransaction: Transaction? = nil) {
        self.editingTransaction = editingTransaction
        _merchant = State(initialValue: editingTransaction?.merchant ?? "")
        _amount = State(initialValue: editingTransaction.map { String(format: "%.2f", $0.amount) } ?? "")
        _date = State(initialValue: editingTransaction?.dateParsed ?? Date())
        _categoryId = State(initialValue: editingTransaction?.categoryId ?? Category.autoAndTransport.id)
        _accountName = State(initialValue: editingTransaction?.account ?? "")
        _type = State(initialValue: editingTransaction?.type ?? TransactionType.debit.rawValue)
        _note = State(initialValue: editingTransaction?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                if editingTransaction == nil {
                    Section {
                        PhotosPicker(selection: $selectedPhoto, matching: .images) {
                            HStack {
                                Label(
                                    preferences.t("Scan Receipt Photo", "Scan Foto Struk"),
                                    systemImage: "doc.text.viewfinder"
                                )
                                Spacer()
                                if isScanningReceipt {
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(isScanningReceipt)
                    }
                }

                Section(preferences.t("Details", "Detail")) {
                    TextField(preferences.t("Merchant", "Merchant"), text: $merchant)
                        .textInputAutocapitalization(.words)
                    TextField("\(preferences.t("Amount", "Nominal")) (\(preferences.currencyCode))", text: $amount)
                        .keyboardType(.decimalPad)
                    DatePicker(preferences.t("Date", "Tanggal"), selection: $date, displayedComponents: .date)
                }

                Section(preferences.t("Classification", "Klasifikasi")) {
                    Picker(preferences.t("Wallet", "Dompet"), selection: $accountName) {
                        ForEach(transactionListVM.accounts) { account in
                            Text(account.name).tag(account.name)
                        }
                    }

                    Picker(preferences.t("Category", "Kategori"), selection: $categoryId) {
                        ForEach(Category.allWithCustom(transactionListVM.customCategories), id: \.id) { category in
                            Text(category.name).tag(category.id)
                        }
                    }

                    Picker(preferences.t("Type", "Tipe"), selection: $type) {
                        Text(preferences.t("Debit (Expense)", "Debit (Pengeluaran)")).tag(TransactionType.debit.rawValue)
                        Text(preferences.t("Credit (Income)", "Kredit (Pemasukan)")).tag(TransactionType.credit.rawValue)
                    }
                }

                Section(preferences.t("Note", "Catatan")) {
                    TextField(preferences.t("Optional note", "Catatan opsional"), text: $note)
                }

                if editingTransaction != nil {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Text(preferences.t("Delete Transaction", "Hapus Transaksi"))
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .onAppear {
                if accountName.isEmpty {
                    accountName = transactionListVM.accounts.first?.name ?? ""
                }
            }
            .onChange(of: selectedPhoto) { _, newItem in
                guard let newItem else { return }
                Task { await scanSelectedPhoto(newItem) }
            }
            .navigationTitle(editingTransaction == nil ? preferences.t("Add Transaction", "Tambah Transaksi") : preferences.t("Edit Transaction", "Edit Transaksi"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(preferences.t("Cancel", "Batal")) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(preferences.t("Save", "Simpan")) {
                        saveIfValid()
                    }
                    .bold()
                }
            }
            .alert(preferences.t("Notice", "Informasi"), isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .confirmationDialog(
                preferences.t("Delete this transaction?", "Hapus transaksi ini?"),
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(preferences.t("Delete Transaction", "Hapus Transaksi"), role: .destructive) {
                    if let id = editingTransaction?.id {
                        transactionListVM.deleteTransaction(id: id)
                        dismiss()
                    }
                }
                Button(preferences.t("Cancel", "Batal"), role: .cancel) {}
            }
        }
    }

    @MainActor
    private func scanSelectedPhoto(_ item: PhotosPickerItem) async {
        isScanningReceipt = true
        defer {
            isScanningReceipt = false
            selectedPhoto = nil
        }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                errorMessage = preferences.t("Could not load selected image.", "Gagal memuat gambar yang dipilih.")
                showError = true
                return
            }

            let result = try await ReceiptScanner.scan(image: image)
            if let scannedMerchant = result.merchant, !scannedMerchant.isEmpty {
                merchant = String(scannedMerchant.prefix(80))
            }
            if let scannedAmount = result.amount {
                amount = String(format: "%.2f", scannedAmount)
            }
            if let scannedDate = result.date {
                date = scannedDate
            }
            if result.merchant == nil && result.amount == nil {
                errorMessage = preferences.t("No merchant or total amount found on receipt.", "Tidak menemukan nama toko atau total pada struk.")
                showError = true
            }
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    private func parsedAmount() -> Double? {
        let normalized = amount
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite, value > 0, value <= 1_000_000_000_000 else {
            return nil
        }
        return value.roundedTo2Digits()
    }

    private func saveIfValid() {
        let trimmedMerchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedMerchant.isEmpty, trimmedMerchant.count <= 80 else {
            errorMessage = preferences.t("Please enter a merchant name (1 to 80 characters).", "Masukkan nama merchant (1 hingga 80 karakter).")
            showError = true
            return
        }

        guard let amountDouble = parsedAmount() else {
            errorMessage = preferences.t("Please enter a positive amount up to 1,000,000,000,000.", "Masukkan nominal positif hingga 1.000.000.000.000.")
            showError = true
            return
        }

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedNote.count <= 200 else {
            errorMessage = preferences.t("Note cannot exceed 200 characters.", "Catatan maksimal 200 karakter.")
            showError = true
            return
        }

        let isTransfer = categoryId == Category.transfer.id || categoryId == Category.creditCardPayment.id
        let isExpense = type == TransactionType.debit.rawValue && !isTransfer
        let categoryName = Category.allWithCustom(transactionListVM.customCategories)
            .first(where: { $0.id == categoryId })?.name ?? ""

        let transaction = Transaction(
            id: editingTransaction?.id ?? UUID().uuidString,
            date: date.isoString(),
            institution: editingTransaction?.institution ?? "",
            account: accountName,
            merchant: trimmedMerchant,
            amount: amountDouble,
            type: type,
            categoryId: categoryId,
            category: categoryName,
            isPending: editingTransaction?.isPending ?? false,
            isTransfer: isTransfer,
            isExpense: isExpense,
            isEdited: editingTransaction != nil,
            note: trimmedNote
        )

        if editingTransaction != nil {
            transactionListVM.updateTransaction(transaction)
        } else {
            transactionListVM.addTransaction(transaction)
        }
        dismiss()
    }
}

struct TransactionFormView_Previews: PreviewProvider {
    static var previews: some View {
        TransactionFormView()
            .environmentObject(TransactionListViewModel())
            .environmentObject(AppPreferences())
    }
}
