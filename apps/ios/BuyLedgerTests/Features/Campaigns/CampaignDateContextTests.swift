//
//  CampaignDateContextTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CampaignDateContext` 的單元測試，涵蓋由共用模組的時間與時區建立
struct CampaignDateContextTests {

    /// 驗證日曆採用傳入的時區並固定為西曆，不跟隨裝置的日曆設定
    ///
    /// - Throws: 系統不認得時區時丟出錯誤
    @Test("以傳入的時區建立西曆")
    func init_指定時區_建立西曆() throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))

        // When
        let context = CampaignDateContext(
            referenceEpochMillis: 1_775_779_200_000,
            timeZone: timeZone
        )

        // Then
        #expect(context.now == Date(timeIntervalSince1970: 1_775_779_200))
        #expect(context.calendar.identifier == .gregorian)
        #expect(context.calendar.timeZone == timeZone)
    }
}
