//
//  LegacyStoreAuditScriptTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation
import Testing

@testable import BuyLedger

/// 盤點腳本的單元測試，確認腳本列出的列舉 raw value 和正式程式碼相同
struct LegacyStoreAuditScriptTests {

    /// 驗證腳本每個列舉清單和 Swift 列舉的 raw value 完全相同，避免新增 case 後把正常資料算成異常
    ///
    /// - Parameters:
    ///   - variable: 腳本內的變數名稱
    ///   - expected: Swift 列舉的 raw value
    /// - Throws: 讀取腳本失敗，或腳本沒有這個變數時丟出錯誤
    @Test(arguments: [
        ("ORDER_STATUS_VALUES", OrderStatus.allCases.map(\.rawValue)),
        ("CUSTOMER_TIER_VALUES", CustomerTier.allCases.map(\.rawValue)),
        ("CAMPAIGN_STATUS_VALUES", CampaignStatus.allCases.map(\.rawValue)),
        ("PAYMENT_RECEIPT_STATUS_VALUES", PaymentReceiptStatus.allCases.map(\.rawValue)),
        ("FEE_CALCULATION_VALUES", FeeCalculation.allCases.map(\.rawValue)),
        ("FEE_RATE_BASE_VALUES", FeeRateBase.allCases.map(\.rawValue)),
        ("FEE_ROUNDING_VALUES", FeeRounding.allCases.map(\.rawValue)),
        ("FEE_ENTRY_ORIGIN_VALUES", FeeEntryOrigin.allCases.map(\.rawValue)),
    ] as [(variable: String, expected: [String])])
    func rawValues_盤點腳本的列舉清單_和Swift列舉相同(variable: String, expected: [String]) throws {
        // Given
        let scriptURL = TestPaths().iosRoot.appending(path: "scripts/legacy-store-audit.sh")
        let script = try String(contentsOf: scriptURL, encoding: .utf8)
        let prefix = "readonly \(variable)=\""

        // When
        let line = try #require(script.split(separator: "\n").first { $0.hasPrefix(prefix) })
        let values = line.dropFirst(prefix.count).dropLast().split(separator: " ").map(String.init)

        // Then
        #expect(Set(values) == Set(expected))
        #expect(values.count == expected.count)
    }
}
