//
//  TransactionStorage.swift
//  Tracklet
//

import CryptoKit
import Foundation
import Security

enum TransactionStorageError: LocalizedError {
    case directoryUnavailable
    case keychainFailure(OSStatus)
    case invalidKeyData
    case weakPassword
    case invalidBackupFormat

    var errorDescription: String? {
        switch self {
        case .directoryUnavailable:
            return "App storage directory is unavailable."
        case .keychainFailure(let status):
            return "Keychain operation failed (status \(status))."
        case .invalidKeyData:
            return "Stored encryption key has an invalid format."
        case .weakPassword:
            return "Backup password must be at least 6 characters."
        case .invalidBackupFormat:
            return "Backup file is invalid or password is incorrect."
        }
    }
}

final class TransactionStorage {
    private let fileManager = FileManager.default
    private let keychainService = (Bundle.main.bundleIdentifier ?? "com.tracklet.app") + ".encryptionKey"
    private let keychainAccount = "transactions-aes-256"
    private let legacyUserDefaultsKey = "SavedTransactions"
    private static let backupMagic = Data("TRKL1".utf8)

    private var encryptedDirectoryURL: URL {
        get throws {
            guard let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
                throw TransactionStorageError.directoryUnavailable
            }
            let dir = appSupport.appendingPathComponent("Tracklet", isDirectory: true)
            if !fileManager.fileExists(atPath: dir.path) {
                try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            }
            var resourceValues = URLResourceValues()
            resourceValues.isExcludedFromBackup = true
            var mutableDir = dir
            try? mutableDir.setResourceValues(resourceValues)
            return dir
        }
    }

    private var encryptedFileURL: URL {
        get throws {
            try encryptedDirectoryURL.appendingPathComponent("transactions.enc")
        }
    }

    private var legacyFileURL: URL? {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("transactions.json")
    }

    func loadVault() throws -> TrackletVault {
        let targetURL = try encryptedFileURL

        if fileManager.fileExists(atPath: targetURL.path) {
            let encryptedData = try Data(contentsOf: targetURL)
            guard !encryptedData.isEmpty else { return TrackletVault() }
            let key = try loadOrCreateKey()
            let sealedBox = try AES.GCM.SealedBox(combined: encryptedData)
            let decryptedData = try AES.GCM.open(sealedBox, using: key)

            if let vault = try? JSONDecoder().decode(TrackletVault.self, from: decryptedData) {
                return vault
            }
            // Upgrade v1 array-only encrypted payload to full TrackletVault.
            let transactions = try JSONDecoder().decode([Transaction].self, from: decryptedData)
            let upgraded = TrackletVault(transactions: transactions)
            try saveVault(upgraded)
            return upgraded
        }

        if let migrated = try loadLegacyTransactions() {
            let vault = TrackletVault(transactions: migrated)
            try saveVault(vault)
            clearLegacyStorage()
            return vault
        }

        return TrackletVault()
    }

    func saveVault(_ vault: TrackletVault) throws {
        let targetURL = try encryptedFileURL
        let key = try loadOrCreateKey()
        let encoded = try JSONEncoder().encode(vault)
        let sealedBox = try AES.GCM.seal(encoded, using: key)
        guard let combined = sealedBox.combined else {
            throw TransactionStorageError.invalidKeyData
        }

        try combined.write(to: targetURL, options: [.atomic, .completeFileProtection])
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        var mutableURL = targetURL
        try? mutableURL.setResourceValues(resourceValues)
    }

    func deleteAll() throws {
        let targetURL = try encryptedFileURL
        if fileManager.fileExists(atPath: targetURL.path) {
            try fileManager.removeItem(at: targetURL)
        }
        clearLegacyStorage()
    }

    // Prefix spreadsheet formula triggers with a single quote to prevent CSV injection.
    static func csvEscape(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let sanitized: String
        if let first = trimmed.first, ["=", "+", "-", "@", "\t", "\r"].contains(first) {
            sanitized = "'" + value
        } else {
            sanitized = value
        }

        let escapedQuotes = sanitized.replacingOccurrences(of: "\"", with: "\"\"")
        if escapedQuotes.contains(",") || escapedQuotes.contains("\"") || escapedQuotes.contains("\n") {
            return "\"\(escapedQuotes)\""
        }
        return escapedQuotes
    }

    static func csvUnescape(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("'"),
           let second = trimmed.dropFirst().first,
           ["=", "+", "-", "@", "\t", "\r"].contains(second) {
            return String(trimmed.dropFirst())
        }
        return trimmed
    }

    static func exportCSV(_ transactions: [Transaction]) -> String {
        var rows = ["Date,Merchant,Category,Account,Type,Amount,Note"]
        for tx in transactions {
            let row = [
                csvEscape(tx.date),
                csvEscape(tx.merchant),
                csvEscape(tx.category),
                csvEscape(tx.account),
                csvEscape(tx.type),
                String(format: "%.2f", tx.amount),
                csvEscape(tx.note)
            ].joined(separator: ",")
            rows.append(row)
        }
        return rows.joined(separator: "\n")
    }

    static func importCSV(_ text: String, customCategories: [CustomCategory] = []) -> [Transaction] {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let allCategories = Category.allWithCustom(customCategories)
        var imported: [Transaction] = []

        for (index, line) in lines.enumerated() {
            let fields = parseCSVRow(line).map(csvUnescape)
            if index == 0, fields.first?.lowercased() == "date" {
                continue
            }

            let dateStr: String
            let merchantRaw: String
            let categoryName: String
            let accountName: String
            let typeRaw: String
            let amountStr: String
            let noteRaw: String

            if fields.count >= 7 {
                dateStr = fields[0]
                merchantRaw = fields[1]
                categoryName = fields[2]
                accountName = fields[3]
                typeRaw = fields[4].lowercased()
                amountStr = fields[5]
                noteRaw = fields[6]
            } else if fields.count >= 5 {
                dateStr = fields[0]
                merchantRaw = fields[1]
                categoryName = fields[2]
                accountName = ""
                typeRaw = fields[3].lowercased()
                amountStr = fields[4]
                noteRaw = fields.count > 5 ? fields[5] : ""
            } else {
                continue
            }

            let merchant = String(merchantRaw.prefix(80)).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !merchant.isEmpty,
                  let parsedDate = DateFormatter.dateFromString(dateStr),
                  let amount = Double(amountStr.replacingOccurrences(of: ",", with: ".")),
                  amount.isFinite, amount > 0, amount <= 1_000_000_000_000 else {
                continue
            }

            let txType = (typeRaw == TransactionType.credit.rawValue) ? TransactionType.credit.rawValue : TransactionType.debit.rawValue
            let matchedCategory = allCategories.first { $0.name.localizedCaseInsensitiveCompare(categoryName) == .orderedSame }
            let resolvedCategory = matchedCategory ?? (txType == TransactionType.credit.rawValue ? Category.income : Category.shopping)
            let isTransfer = resolvedCategory.id == Category.transfer.id || resolvedCategory.id == Category.creditCardPayment.id
            let isExpense = txType == TransactionType.debit.rawValue && !isTransfer

            imported.append(
                Transaction(
                    date: parsedDate.isoString(),
                    account: accountName,
                    merchant: merchant,
                    amount: amount.roundedTo2Digits(),
                    type: txType,
                    categoryId: resolvedCategory.id,
                    category: categoryName.isEmpty ? resolvedCategory.name : categoryName,
                    isTransfer: isTransfer,
                    isExpense: isExpense,
                    note: String(noteRaw.prefix(200))
                )
            )
        }

        return imported
    }

    static func exportEncryptedBackup(_ vault: TrackletVault, password: String) throws -> Data {
        guard password.count >= 6 else {
            throw TransactionStorageError.weakPassword
        }

        var saltBytes = [UInt8](repeating: 0, count: 16)
        let status = SecRandomCopyBytes(kSecRandomDefault, saltBytes.count, &saltBytes)
        guard status == errSecSuccess else {
            throw TransactionStorageError.keychainFailure(status)
        }
        let salt = Data(saltBytes)
        let key = deriveBackupKey(password: password, salt: salt)

        let payload = try JSONEncoder().encode(vault)
        let sealedBox = try AES.GCM.seal(payload, using: key)
        guard let combined = sealedBox.combined else {
            throw TransactionStorageError.invalidKeyData
        }

        var output = Data()
        output.append(backupMagic)
        output.append(salt)
        output.append(combined)
        return output
    }

    static func importEncryptedBackup(_ data: Data, password: String) throws -> TrackletVault {
        let headerSize = backupMagic.count + 16
        guard data.count > headerSize,
              data.prefix(backupMagic.count) == backupMagic else {
            throw TransactionStorageError.invalidBackupFormat
        }

        let salt = data[backupMagic.count..<headerSize]
        let ciphertext = data[headerSize...]
        let key = deriveBackupKey(password: password, salt: Data(salt))

        do {
            let sealedBox = try AES.GCM.SealedBox(combined: Data(ciphertext))
            let decrypted = try AES.GCM.open(sealedBox, using: key)
            return try JSONDecoder().decode(TrackletVault.self, from: decrypted)
        } catch {
            throw TransactionStorageError.invalidBackupFormat
        }
    }

    private static func deriveBackupKey(password: String, salt: Data) -> SymmetricKey {
        var digestInput = Data(password.utf8)
        digestInput.append(salt)
        var hash = Data(SHA256.hash(data: digestInput))
        for _ in 0..<100_000 {
            var roundInput = hash
            roundInput.append(salt)
            hash = Data(SHA256.hash(data: roundInput))
        }
        return SymmetricKey(data: hash)
    }

    private static func parseCSVRow(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        let chars = Array(line)
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if ch == "\"" {
                if inQuotes, i + 1 < chars.count, chars[i + 1] == "\"" {
                    current.append("\"")
                    i += 1
                } else {
                    inQuotes.toggle()
                }
            } else if ch == ",", !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(ch)
            }
            i += 1
        }
        result.append(current)
        return result
    }

    private func loadLegacyTransactions() throws -> [Transaction]? {
        if let legacyURL = legacyFileURL, fileManager.fileExists(atPath: legacyURL.path) {
            let data = try Data(contentsOf: legacyURL)
            return try JSONDecoder().decode([Transaction].self, from: data)
        }
        if let defaultsData = UserDefaults.standard.data(forKey: legacyUserDefaultsKey) {
            return try JSONDecoder().decode([Transaction].self, from: defaultsData)
        }
        return nil
    }

    private func clearLegacyStorage() {
        if let legacyURL = legacyFileURL, fileManager.fileExists(atPath: legacyURL.path) {
            try? fileManager.removeItem(at: legacyURL)
        }
        UserDefaults.standard.removeObject(forKey: legacyUserDefaultsKey)
    }

    private func loadOrCreateKey() throws -> SymmetricKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecSuccess {
            guard let keyData = item as? Data, keyData.count == 32 else {
                throw TransactionStorageError.invalidKeyData
            }
            return SymmetricKey(data: keyData)
        }

        if status != errSecItemNotFound {
            throw TransactionStorageError.keychainFailure(status)
        }

        let newKey = SymmetricKey(size: .bits256)
        let keyData = newKey.withUnsafeBytes { Data($0) }

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: keyData
        ]

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw TransactionStorageError.keychainFailure(addStatus)
        }
        return newKey
    }
}
