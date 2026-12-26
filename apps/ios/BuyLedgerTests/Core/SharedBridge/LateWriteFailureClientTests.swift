//
//  LateWriteFailureClientTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import ComposableArchitecture
import Testing

@testable import BuyLedger

/// 寫入失敗次數依賴的單元測試
///
/// - Note: 次數沒有送出時串流不會結束，以時間上限讓測試失敗
@Suite(.timeLimit(.minutes(1)))
struct LateWriteFailureClientTests {

    /// 驗證正式實作訂閱共用物件的次數，訂閱後先送出目前的累計次數
    ///
    /// - Throws: 建立資料庫失敗時丟出錯誤
    @Test("訂閱後先送出目前的累計次數，沒有失敗時為零")
    func counts_沒有失敗_先送出零() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let client = withDependencies {
                $0.sharedEnvironment = environment
            } operation: {
                LateWriteFailureClient.liveValue
            }
            var counts = client.counts().makeAsyncIterator()

            // When
            let firstCount = await counts.next()

            // Then
            #expect(firstCount == 0)
        }
    }
}
