//
//  StubCurrencyCatalogProvider.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 固定回傳兩個幣別代碼的幣別清單能力，不連網也不讀資料庫
final class StubCurrencyCatalogProvider: KotlinBase, SharedCapabilities.CurrencyCatalogProvider {

    // MARK: - Internal Method

    /// 回傳固定的清單
    ///
    /// - Returns: `JPY` 與 `TWD`
    func cachedCodes() async throws -> [String] {
        ["JPY", "TWD"]
    }

    /// 固定回報快取還沒過期
    ///
    /// - Parameter maxAgeSeconds: 不使用
    /// - Returns: 快取仍有效
    func refreshIfStale(
        maxAgeSeconds: Int64
    ) async throws -> any SharedCapabilities.CurrencyRefreshResult {
        SharedCapabilities.CurrencyRefreshResult.StillFresh.shared
    }
}
