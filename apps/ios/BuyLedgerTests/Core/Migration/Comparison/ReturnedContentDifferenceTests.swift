//
//  ReturnedContentDifferenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `ReturnedContentDifference` 的說明與從說明取出名稱的單元測試
struct ReturnedContentDifferenceTests {

    /// 驗證寫進問題紀錄的說明包含兩邊的結果代碼
    @Test
    func detail_結果與欄位都不同_包含代碼與欄位名稱() {
        // Given
        let difference = ReturnedContentDifference(
            legacyCode: "succeeded",
            sharedCode: "saveFailed",
            fieldNames: ["profit", "notes"]
        )

        // When
        let detail = difference.detail(of: "mergeOrders")

        // Then
        #expect(detail == "mergeOrders source=succeeded shared=saveFailed fields=profit,notes")
    }

    /// 驗證從問題紀錄的說明只取出操作與欄位的名稱
    ///
    /// - Parameters:
    ///   - detail: 問題紀錄的說明
    ///   - expected: 預期的名稱
    @Test(
        arguments: [
            (
                "mergeOrders source=succeeded shared=saveFailed fields=profit,notes",
                "mergeOrders · profit, notes"
            ),
            ("saveOrder source=succeeded shared=databaseUnavailable fields=", "saveOrder"),
            ("fetchOrders", "fetchOrders"),
            ("", ""),
        ]
    )
    func names_各種說明_不含結果代碼(detail: String, expected: String) {
        // When
        let names = ReturnedContentDifference.RecordedDetail(text: detail).names

        // Then
        #expect(names == expected)
    }
}
