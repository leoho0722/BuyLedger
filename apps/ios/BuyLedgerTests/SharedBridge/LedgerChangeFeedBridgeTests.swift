//
//  LedgerChangeFeedBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// Swift 端取得帳本變更通知的單元測試
///
/// - Note: 通知沒有送出時串流不會結束，以時間上限讓測試失敗
@Suite(.timeLimit(.minutes(1)))
struct LedgerChangeFeedBridgeTests {

    /// 驗證變更通知先送出目前的序號，寫入之後送出較大的序號，和同步讀到的序號相同
    ///
    /// - Throws: 建立資料庫、讀取串流或寫入失敗時丟出錯誤
    @Test("寫入之後變更通知送出較大的序號，和目前的序號相同")
    func ledgerChangeFeed_寫入一筆_送出較大的序號() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let feed = KotlinReference(environment.object.ledgerChangeFeed())
            let service = SharedCampaignAdapter(environment: environment).service
            let initialSequence = feed.object.currentSequence()
            let sequences = feed.object.changes.asAsyncSequence().makeAsyncIterator()
            let firstSequence = try await sequences.next()

            // When
            try await service.saveCampaign(.fixture(id: "C1", name: "四月團"))
            let nextSequence = try await sequences.next()

            // Then
            #expect(firstSequence == initialSequence)
            #expect(nextSequence == initialSequence + 1)
            #expect(feed.object.currentSequence() == initialSequence + 1)
        }
    }
}
