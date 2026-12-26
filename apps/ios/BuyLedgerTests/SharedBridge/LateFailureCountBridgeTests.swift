//
//  LateFailureCountBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// Swift 端取得畫面關閉後寫入失敗次數的單元測試
///
/// - Note: 次數沒有送出時串流不會結束，以時間上限讓測試失敗
@Suite(.timeLimit(.minutes(1)))
struct LateFailureCountBridgeTests {

    /// 驗證次數的串流先送出目前的累計次數
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("沒有寫入失敗時次數的串流先送出零")
    func lateFailureCount_沒有失敗_先送出零() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let counts = environment.object.lateFailureCount().asAsyncSequence().makeAsyncIterator()

            // When
            let firstCount = try await counts.next()

            // Then
            #expect(firstCount == 0)
        }
    }
}
