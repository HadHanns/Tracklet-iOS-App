//
//  ReceiptScanner.swift
//  Tracklet
//

import Foundation
import UIKit
import Vision

struct ScannedReceipt {
    var merchant: String?
    var amount: Double?
    var date: Date?
}

enum ReceiptScannerError: LocalizedError {
    case invalidImage
    case noTextDetected

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Could not read the selected image."
        case .noTextDetected:
            return "No readable receipt text was found in this image."
        }
    }
}

enum ReceiptScanner {
    static func scan(image: UIImage) async throws -> ScannedReceipt {
        guard let cgImage = image.cgImage else {
            throw ReceiptScannerError.invalidImage
        }

        let lines: [String] = try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest { req, err in
                    if let err {
                        continuation.resume(throwing: err)
                        return
                    }
                    let observations = (req.results as? [VNRecognizedTextObservation]) ?? []
                    let recognized = observations.compactMap { $0.topCandidates(1).first?.string }
                    continuation.resume(returning: recognized)
                }
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true

                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }

        guard !lines.isEmpty else {
            throw ReceiptScannerError.noTextDetected
        }
        return parseLines(lines)
    }

    static func parseLines(_ lines: [String]) -> ScannedReceipt {
        let cleaned = lines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let merchant = cleaned.first { line in
            let letters = line.filter { $0.isLetter }
            let digits = line.filter { $0.isNumber }
            let lower = line.lowercased()
            return letters.count >= 3
                && digits.count < letters.count
                && !lower.contains("receipt")
                && !lower.contains("struk")
                && !lower.contains("invoice")
        }

        var totalAmount: Double?
        let totalKeywords = ["grand total", "total", "jumlah", "amount", "bayar", "tagihan"]
        for line in cleaned.reversed() {
            let lower = line.lowercased()
            if totalKeywords.contains(where: { lower.contains($0) }),
               let value = extractCurrencyNumber(from: line) {
                totalAmount = value
                break
            }
        }

        if totalAmount == nil {
            totalAmount = cleaned.compactMap(extractCurrencyNumber(from:)).max()
        }

        let parsedDate = cleaned.compactMap(extractDate(from:)).first
        return ScannedReceipt(merchant: merchant, amount: totalAmount, date: parsedDate)
    }

    private static func extractCurrencyNumber(from line: String) -> Double? {
        let pattern = #"[0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{1,2})?|[0-9]+(?:[.,][0-9]{1,2})?"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
        let matches = regex.matches(in: line, range: nsRange)

        var candidates: [Double] = []
        for match in matches {
            guard let range = Range(match.range, in: line) else { continue }
            let raw = String(line[range])
            if let value = normalizeNumber(raw), value > 0, value <= 1_000_000_000 {
                candidates.append(value)
            }
        }
        return candidates.max()
    }

    private static func normalizeNumber(_ raw: String) -> Double? {
        // Handle Indonesian/European thousands separators (e.g. 45.000) vs decimals (e.g. 45.50).
        if raw.contains(".") && raw.contains(",") {
            let lastDot = raw.lastIndex(of: ".")!
            let lastComma = raw.lastIndex(of: ",")!
            if lastComma > lastDot {
                let normalized = raw.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                return Double(normalized)
            } else {
                let normalized = raw.replacingOccurrences(of: ",", with: "")
                return Double(normalized)
            }
        }
        if raw.contains(".") {
            let parts = raw.split(separator: ".")
            if parts.count > 1 && parts.last?.count == 3 {
                return Double(raw.replacingOccurrences(of: ".", with: ""))
            }
            return Double(raw)
        }
        if raw.contains(",") {
            let parts = raw.split(separator: ",")
            if parts.count > 1 && parts.last?.count == 3 {
                return Double(raw.replacingOccurrences(of: ",", with: ""))
            }
            return Double(raw.replacingOccurrences(of: ",", with: "."))
        }
        return Double(raw)
    }

    private static func extractDate(from line: String) -> Date? {
        let patterns = [
            (#"\b\d{4}-\d{2}-\d{2}\b"#, "yyyy-MM-dd"),
            (#"\b\d{2}/\d{2}/\d{4}\b"#, "dd/MM/yyyy"),
            (#"\b\d{2}-\d{2}-\d{4}\b"#, "dd-MM-yyyy")
        ]
        for (regexPattern, dateFormat) in patterns {
            guard let regex = try? NSRegularExpression(pattern: regexPattern) else { continue }
            let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
            if let match = regex.firstMatch(in: line, range: nsRange),
               let range = Range(match.range, in: line) {
                let formatter = DateFormatter()
                formatter.dateFormat = dateFormat
                formatter.locale = Locale(identifier: "en_US_POSIX")
                if let date = formatter.date(from: String(line[range])) {
                    return date
                }
            }
        }
        return nil
    }
}
