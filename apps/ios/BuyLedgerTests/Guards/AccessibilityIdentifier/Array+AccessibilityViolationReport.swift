//
//  Array+AccessibilityViolationReport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

// MARK: - Computed Properties

extension [AccessibilityIdentifierScanner.Violation] {

    /// 每筆違規一行的描述，沒有違規時為「無」
    var report: String {
        guard !isEmpty else {
            return "無"
        }
        return map(\.description).joined(separator: "\n")
    }
}
