//
//  FxRateSnapshotTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/22.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FxRateSnapshot` 的單元測試，涵蓋範例快照
struct FxRateSnapshotTests {

    /// 驗證範例快照以新台幣為基準，基準匯率為 1，其他幣別匯率為預設新台幣匯率的倒數
    @Test
    func fallback_範例匯率_以新台幣為基準並反轉外幣匯率() {
        // Given
        let expectedRates: [CurrencyCode: Decimal] = [
            .twd: Decimal(1),
            .krw: Decimal(1) / Decimal.literal("0.0228"),
            .jpy: Decimal(1) / Decimal.literal("0.2105"),
            .usd: Decimal(1) / Decimal.literal("32.45"),
        ]

        // When
        let snapshot = FxRateSnapshot.fallback

        // Then
        #expect(snapshot.base == .twd)
        #expect(snapshot.rates == expectedRates)
    }
}
