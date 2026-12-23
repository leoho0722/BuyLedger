//
//  FxRateSnapshotTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/22.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FxRateSnapshot` 的單元測試，涵蓋範例快照與換算新台幣匯率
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

    /// 驗證查詢新台幣本身時，不論快照中的匯率為何，都回傳 1
    @Test
    func twdRate_查詢新台幣_回傳一() {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .usd,
            rates: [.twd: 32]
        )

        // When
        let rate = snapshot.twdRate(for: .twd)

        // Then
        #expect(rate == 1)
    }

    /// 驗證快照以新台幣為基準時，回傳指定幣別匯率的倒數，例如匯率 0.125 得到 8
    @Test
    func twdRate_新台幣為基準_回傳指定幣別匯率的倒數() {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .twd,
            rates: [.usd: 0.125]
        )

        // When
        let rate = snapshot.twdRate(for: .usd)

        // Then
        #expect(rate == 8)
    }

    /// 驗證查詢幣別即為快照基準時，直接回傳快照中記錄的新台幣匯率，不做換算
    @Test
    func twdRate_指定幣別為基準_回傳快照中的新台幣匯率() {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .usd,
            rates: [.twd: 31.5]
        )

        // When
        let rate = snapshot.twdRate(for: .usd)

        // Then
        #expect(rate == 31.5)
    }

    /// 驗證快照缺少查詢幣別的匯率時回傳 `nil`，例如只有美元匯率卻查詢日圓
    @Test
    func twdRate_無可用換算路徑_回傳空值() {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .krw,
            rates: [.usd: 32]
        )

        // When
        let rate = snapshot.twdRate(for: .jpy)

        // Then
        #expect(rate == nil)
    }

    // spectra-scenario: quote-pricing-formula / A foreign amount that converts to a whole number
    /// 驗證新台幣為基準時以金額除以匯率，475 日圓以 4.75 換算剛好是 100，不是略小的截斷值
    @Test
    func twdAmount_新台幣為基準且除得盡_剛好是整數() {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .twd,
            rates: [.jpy: Decimal.literal("4.75")]
        )

        // When
        let amount = snapshot.twdAmount(for: 475, in: .jpy)

        // Then
        #expect(amount == 100)
    }

    // spectra-scenario: quote-pricing-formula / A snapshot based on the source currency
    /// 驗證快照以來源幣別為基準時，以金額乘上快照中的新台幣匯率
    @Test
    func twdAmount_指定幣別為基準_乘上新台幣匯率() {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .usd,
            rates: [.twd: Decimal.literal("32.45")]
        )

        // When
        let amount = snapshot.twdAmount(for: Decimal.literal("19.99"), in: .usd)

        // Then
        #expect(amount == Decimal.literal("648.6755"))
    }

    /// 驗證新台幣金額原樣回傳，不受快照中的匯率影響
    @Test
    func twdAmount_新台幣金額_原樣回傳() {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .usd,
            rates: [.twd: 32]
        )

        // When
        let amount = snapshot.twdAmount(for: 1_000, in: .twd)

        // Then
        #expect(amount == 1_000)
    }

    /// 驗證沒有可用匯率時回傳 `nil`，涵蓋缺少該幣別與匯率為 0
    ///
    /// - Parameter rates: 快照中的匯率
    @Test(arguments: [[:], [CurrencyCode.jpy: Decimal(0)]])
    func twdAmount_沒有可用匯率_回傳空值(rates: [CurrencyCode: Decimal]) {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .twd,
            rates: rates
        )

        // When
        let amount = snapshot.twdAmount(for: 475, in: .jpy)

        // Then
        #expect(amount == nil)
    }
}
