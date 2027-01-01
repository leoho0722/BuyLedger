//
//  MockExchangeRateProvider.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 固定回傳空匯率表的匯率能力，不連網
final class MockExchangeRateProvider: KotlinBase, SharedCapabilities.ExchangeRateProvider {

    // MARK: - Internal Method

    /// 回傳以指定幣別為基準的空匯率表
    ///
    /// - Parameter baseCurrencyCode: 基準幣別代碼
    /// - Returns: 時間與來源固定、沒有任何匯率的匯率表
    func fetchLatest(
        baseCurrencyCode: String
    ) async throws -> any SharedCapabilities.ExchangeRateResult {
        SharedCapabilities.ExchangeRateResult.Success(
            table: SharedCapabilities.ExchangeRateTable(
                timestampEpochMillis: 0,
                baseCurrencyCode: baseCurrencyCode,
                rates: [],
                source: "Example Rates"
            )
        )
    }
}
