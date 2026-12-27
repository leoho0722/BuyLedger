//
//  ExchangeRateService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation

/// 取得指定基準幣別最新匯率的操作入口；`init(backend:)` 建立正式實作
struct ExchangeRateService: Sendable {

    // MARK: - Properties

    /// 抓取指定基準幣別的最新匯率快照
    ///
    /// - Parameter base: 基準幣別
    /// - Returns: 指定基準幣別的最新匯率快照
    /// - Throws: 傳輸失敗或連不上 App Check 時丟出 `.transport(underlying:)`；
    ///   無法完成 App 驗證時丟出 `.appVerificationFailed(underlying:)`；
    ///   HTTP 狀態碼非 2xx 時丟出 `.http(statusCode:)`；
    ///   回應不符合契約或基準幣別不同時丟出 `.decoding(underlying:)`
    var fetchLatest: FetchLatest
}

// MARK: - Init

extension ExchangeRateService {

    /// 建立正式實作
    ///
    /// - Parameter backend: 提供匯率的後端
    init(backend: BackendClient) {
        self.init(
            fetchLatest: { base throws(APIError) in
                try await backend
                    .value(ExchangeRatesResponse.self, from: .exchangeRates(base: base))
                    .snapshot(requestedBase: base)
            }
        )
    }
}

// MARK: - Nested Types

extension ExchangeRateService {

    /// `fetchLatest` 的函式型別
    typealias FetchLatest = @Sendable (
        _ base: CurrencyCode
    ) async throws(APIError) -> FxRateSnapshot
}

// MARK: - Computed Properties

#if DEBUG

extension ExchangeRateService {

    /// Preview 使用固定匯率資料
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "ExchangeRateService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            fetchLatest: { _ in FxRateSnapshot.fallback }
        )
    }
}

#endif
