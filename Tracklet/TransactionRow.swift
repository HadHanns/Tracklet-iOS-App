//
//  TransactionRow.swift
//  Tracklet
//

import SwiftUI
import SwiftUIFontIcon

struct TransactionRow: View {
    var transaction: Transaction
    var hideAmount: Bool = false
    var currencyCode: String = "IDR"
    var locale: Locale = Locale(identifier: "en_US")
    var customCategories: [CustomCategory] = []

    var body: some View {
        let iconCode = Category.resolveIcon(categoryId: transaction.categoryId, customCategories: customCategories)

        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.Icon.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay {
                    FontIcon.text(.awesome5Solid(code: iconCode), fontsize: 20, color: Color.Icon)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(transaction.merchant)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(transaction.account.isEmpty ? transaction.category : "\(transaction.category) · \(transaction.account)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if !transaction.note.isEmpty {
                    Text(transaction.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text(transaction.dateParsed, format: .dateTime.year().month().day())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Group {
                if hideAmount {
                    Text("••••••")
                } else {
                    Text(transaction.signedAmount, format: .currency(code: currencyCode).locale(locale))
                }
            }
            .font(.subheadline.bold())
            .foregroundColor(transaction.type == TransactionType.credit.rawValue ? Color.Icon : .primary)
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    TransactionRow(transaction: transactionPreviewData)
        .padding()
}
