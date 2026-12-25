//
//  ExchangeRateService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation

/// 取得指定基準幣別最新匯率的操作入口；`init(httpClient:configurationStore:now:)` 建立正式實作
struct ExchangeRateService: Sendable {

    // MARK: - Properties

    /// 抓取指定基準幣別的最新匯率快照
    ///
    /// - Parameter base: 基準幣別
    /// - Returns: 指定基準幣別的最新匯率快照
    /// - Throws: 缺少金鑰，或服務回報金鑰無效、帳號停用時丟出 `.invalidKey`；
    ///   金鑰含控制字元、URL 無效或傳輸失敗時丟出 `.transport(underlying:)`；
    ///   HTTP 狀態碼非 2xx 時丟出 `.http(statusCode:)`；解碼失敗時丟出 `.decoding(underlying:)`；
    ///   配額用盡時丟出 `.quotaExceeded`；其他服務錯誤時丟出 `.apiError(code:)`
    var fetchLatest: FetchLatest
}

// MARK: - Init

extension ExchangeRateService {

    /// 建立正式實作
    ///
    /// - Parameters:
    ///   - httpClient: 傳送匯率請求的 HTTP client
    ///   - configurationStore: 提供 API 金鑰的設定來源
    ///   - now: 取得目前時間，回應沒有更新時間時使用
    init(
        httpClient: any HTTPClientProtocol,
        configurationStore: any AppConfigurationStoreProtocol,
        now: @escaping @Sendable () -> Date
    ) {
        self.init(
            fetchLatest: { base throws(APIError) in
                guard let apiKey = configurationStore.string(
                    forKey: ExchangeRateEndpoint.apiKeyConfigurationKey
                ) else {
                    throw APIError.invalidKey
                }
                let response = try await ExchangeRateEndpoint.fetch(
                    ExchangeRateLatestResponse.self,
                    path: "latest/\(base.rawValue)",
                    apiKey: apiKey,
                    using: httpClient
                )
                guard response.result == "success" else {
                    throw ExchangeRateEndpoint.serviceError(
                        result: response.result,
                        errorType: response.errorType
                    )
                }
                return response.toSnapshot(base: base, fallbackDate: now())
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
