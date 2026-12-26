//
//  CurrencyMetadataService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation

/// 讀取與更新支援幣別主檔的操作入口
///
/// `init(cache:httpClient:configurationStore:now:)` 建立正式實作，快取放在哪個資料庫由 `cache` 決定
struct CurrencyMetadataService: Sendable {

    // MARK: - Properties

    /// 讀取目前快取中的幣別代碼 (如 TWD、USD) 並排序
    ///
    /// - Returns: 已排序的支援幣別代碼
    /// - Throws: 讀取快取失敗時丟出
    ///   `.persistence(.storage(.fetchFailed(underlying:)))`
    var fetchCodes: FetchCodes

    /// 快取過期或不存在時重新取得幣別清單並存回快取，快取仍有效時不重抓
    ///
    /// - Parameter ttl: 判斷快取是否過期的存活時間門檻
    /// - Returns: `true` 表示實際更新、`false` 表示快取仍有效
    /// - Throws: API 失敗時丟出 `.api(.invalidKey)`、`.api(.transport(underlying:))`、
    ///   `.api(.http(statusCode:))`、`.api(.decoding(underlying:))`、`.api(.quotaExceeded)` 或
    ///   `.api(.apiError(code:))`；空清單時丟出 `.persistence(.emptyCodeList)`；
    ///   快取讀取失敗時丟出 `.persistence(.storage(.fetchFailed(underlying:)))`；
    ///   快取儲存失敗時丟出 `.persistence(.storage(.saveFailed(underlying:)))`
    var refreshIfStale: RefreshIfStale
}

// MARK: - Init

extension CurrencyMetadataService {

    /// 建立正式實作
    ///
    /// - Parameters:
    ///   - cache: 幣別快取
    ///   - httpClient: 傳送幣別清單請求的 HTTP client
    ///   - configurationStore: 提供 API 金鑰的設定來源
    ///   - now: 取得目前時間，判斷快取是否過期與標記更新時間
    init(
        cache: any CurrencyCacheProtocol,
        httpClient: any HTTPClientProtocol,
        configurationStore: any AppConfigurationStoreProtocol,
        now: @escaping @Sendable () -> Date
    ) {
        self.init(
            fetchCodes: { () throws(CurrencyMetadataServiceError) in
                try await Self.loadCodes(from: cache)
            },
            refreshIfStale: { ttl throws(CurrencyMetadataServiceError) in
                try await Self.refreshCodesIfNeeded(
                    ttl: ttl,
                    cache: cache,
                    httpClient: httpClient,
                    configurationStore: configurationStore,
                    now: now
                )
            }
        )
    }
}

// MARK: - Nested Types

extension CurrencyMetadataService {

    /// `fetchCodes` 的函式型別
    typealias FetchCodes = @Sendable () async throws(CurrencyMetadataServiceError) -> [CurrencyCode]

    /// `refreshIfStale` 的函式型別
    typealias RefreshIfStale = @Sendable (
        _ ttl: TimeInterval
    ) async throws(CurrencyMetadataServiceError) -> Bool
}

// MARK: - Computed Properties

#if DEBUG

extension CurrencyMetadataService {

    /// Preview 使用只存在記憶體的資料庫，讀取預先放入、不會過期的預設幣別
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "CurrencyMetadataService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            cache: SwiftDataCurrencyCache(database: BuyLedgerDatabase.previewValue),
            httpClient: PreviewHTTPClient(),
            configurationStore: PreviewAppConfigurationStore(),
            now: { .distantPast }
        )
    }
}

#endif

// MARK: - Private Method

private extension CurrencyMetadataService {

    /// 讀取並排序快取中的幣別代碼
    ///
    /// - Parameter cache: 幣別快取
    /// - Returns: 已排序的支援幣別代碼
    /// - Throws: 讀取失敗時丟出
    ///   `.persistence(.storage(.fetchFailed(underlying:)))`
    static func loadCodes(
        from cache: any CurrencyCacheProtocol
    ) async throws(CurrencyMetadataServiceError) -> [CurrencyCode] {
        do throws(PersistenceError) {
            return try await cache.fetch().codes
                .sorted { lhs, rhs in
                    lhs.localizedStandardCompare(rhs) == .orderedAscending
                }
                .map { CurrencyCode(rawValue: $0) }
        } catch {
            throw .persistence(.storage(error))
        }
    }

    /// 快取過期或不存在時取得支援幣別並替換快取
    ///
    /// - Parameters:
    ///   - ttl: 判斷快取是否過期的存活時間門檻
    ///   - cache: 幣別快取
    ///   - httpClient: 傳送幣別清單請求的 HTTP client
    ///   - configurationStore: 提供 API 金鑰的設定來源
    ///   - now: 判斷快取時間與標記更新時間的目前時刻
    /// - Returns: `true` 表示實際更新、`false` 表示快取仍有效
    /// - Throws: API 失敗時丟出 `.api(.invalidKey)`、`.api(.transport(underlying:))`、
    ///   `.api(.http(statusCode:))`、`.api(.decoding(underlying:))`、`.api(.quotaExceeded)` 或
    ///   `.api(.apiError(code:))`；空清單時丟出 `.persistence(.emptyCodeList)`；
    ///   快取讀取失敗時丟出 `.persistence(.storage(.fetchFailed(underlying:)))`；
    ///   快取儲存失敗時丟出 `.persistence(.storage(.saveFailed(underlying:)))`
    static func refreshCodesIfNeeded(
        ttl: TimeInterval,
        cache: any CurrencyCacheProtocol,
        httpClient: any HTTPClientProtocol,
        configurationStore: any AppConfigurationStoreProtocol,
        now: @Sendable () -> Date
    ) async throws(CurrencyMetadataServiceError) -> Bool {
        let latestUpdate: Date?
        do throws(PersistenceError) {
            latestUpdate = try await cache.fetch().updatedAt
        } catch {
            throw .persistence(.storage(error))
        }

        if let latestUpdate, now().timeIntervalSince(latestUpdate) < ttl {
            return false
        }

        let codes = try await Self.fetchSupportedCodes(
            using: httpClient,
            configurationStore: configurationStore
        )
        guard !codes.isEmpty else {
            throw .persistence(.emptyCodeList)
        }

        do throws(PersistenceError) {
            try await cache.replaceAll(codes, updatedAt: now())
        } catch {
            throw .persistence(.storage(error))
        }
        return true
    }

    /// 從 ExchangeRate-API 取得原始支援幣別代碼
    ///
    /// - Parameters:
    ///   - httpClient: 傳送幣別清單請求的 HTTP client
    ///   - configurationStore: 提供 API 金鑰的設定來源
    /// - Returns: API 回傳的支援幣別代碼
    /// - Throws: 缺少金鑰，或服務回報金鑰無效、帳號停用時丟出 `.api(.invalidKey)`；
    ///   金鑰含控制字元、URL 無效或傳輸失敗時丟出 `.api(.transport(underlying:))`；
    ///   HTTP 狀態碼非 2xx 時丟出 `.api(.http(statusCode:))`；解碼失敗時丟出
    ///   `.api(.decoding(underlying:))`；配額用盡時丟出 `.api(.quotaExceeded)`；
    ///   其他服務錯誤時丟出 `.api(.apiError(code:))`
    static func fetchSupportedCodes(
        using httpClient: any HTTPClientProtocol,
        configurationStore: any AppConfigurationStoreProtocol
    ) async throws(CurrencyMetadataServiceError) -> [String] {
        do throws(APIError) {
            guard let apiKey = configurationStore.string(
                forKey: ExchangeRateEndpoint.apiKeyConfigurationKey
            ) else {
                throw APIError.invalidKey
            }
            let response = try await ExchangeRateEndpoint.fetch(
                ExchangeRateCodesResponse.self,
                path: "codes",
                apiKey: apiKey,
                using: httpClient
            )
            guard response.result == "success" else {
                throw ExchangeRateEndpoint.serviceError(
                    result: response.result,
                    errorType: response.errorType
                )
            }
            return response.supportedCodes?.compactMap { $0.first } ?? []
        } catch {
            throw .api(error)
        }
    }
}
