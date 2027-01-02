//
//  SharedLedgerErrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `SharedLedgerError` 的單元測試
struct SharedLedgerErrorTests {

    /// 驗證等待途中被取消時結果算不明，不當成確定沒有寫入
    @Test
    func mapCall_呼叫被取消_結果不明() async {
        // Given
        let reference = KotlinReference("帳本")

        // When
        let error = await #expect(throws: SharedLedgerError.self) {
            try await reference.mapCall { _ in throw CancellationError() }
        }

        // Then
        #expect(error == .interrupted)
        #expect(error?.isOutcomeUnknown == true)
        #expect(error?.resultCode == "interrupted")
    }
}
