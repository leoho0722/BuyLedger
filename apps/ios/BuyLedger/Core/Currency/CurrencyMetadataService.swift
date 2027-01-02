//
//  CurrencyMetadataService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation

/// 讀取與更新支援幣別主檔的操作入口
///
/// `init(cache:backend:now:)` 建立正式實作，快取放在哪個資料庫由 `cache` 決定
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
    /// - Throws: 後端請求失敗時丟出 `.api(_:)`；空清單時丟出 `.persistence(.emptyCodeList)`；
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
    ///   - backend: 提供幣別清單的後端
    ///   - now: 取得目前時間，判斷快取是否過期與標記更新時間
    init(
        cache: any CurrencyCacheProtocol,
        backend: BackendClient,
        now: @escaping @Sendable () -> Date
    ) {
        let updater = CodeCacheUpdater(cache: cache, backend: backend, now: now)
        self.init(
            fetchCodes: { () throws(CurrencyMetadataServiceError) in
                try await updater.loadCodes()
            },
            refreshIfStale: { ttl throws(CurrencyMetadataServiceError) in
                try await updater.refreshCodesIfNeeded(ttl: ttl)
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

    /// 讀寫幣別快取，過期時向後端更新
    private struct CodeCacheUpdater: Sendable {

        /// 幣別快取
        let cache: any CurrencyCacheProtocol

        /// 提供幣別清單的後端
        let backend: BackendClient

        /// 取得目前時間，判斷快取是否過期與標記更新時間
        let now: @Sendable () -> Date

        /// 讀取並排序快取中的幣別代碼
        ///
        /// - Returns: 已排序的支援幣別代碼
        /// - Throws: 讀取失敗時丟出
        ///   `.persistence(.storage(.fetchFailed(underlying:)))`
        func loadCodes() async throws(CurrencyMetadataServiceError) -> [CurrencyCode] {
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
        /// - Parameter ttl: 判斷快取是否過期的存活時間門檻
        /// - Returns: `true` 表示實際更新、`false` 表示快取仍有效
        /// - Throws: 後端請求失敗時丟出 `.api(_:)`；空清單時丟出 `.persistence(.emptyCodeList)`；
        ///   快取讀取失敗時丟出 `.persistence(.storage(.fetchFailed(underlying:)))`；
        ///   快取儲存失敗時丟出 `.persistence(.storage(.saveFailed(underlying:)))`
        func refreshCodesIfNeeded(
            ttl: TimeInterval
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

            let codes: [String]
            do throws(APIError) {
                codes = try await backend.value(CurrenciesResponse.self, from: .currencies).codes
            } catch {
                throw .api(error)
            }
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
    }
}

// MARK: - Computed Properties

#if DEBUG

extension CurrencyMetadataService {

    /// Preview 使用的替身，回傳依代碼排序的範例幣別，不重新抓取也不發出請求
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "CurrencyMetadataService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            fetchCodes: {
                SampleLedger().currencyCodes.sorted { $0.rawValue < $1.rawValue }
            },
            refreshIfStale: { _ in false }
        )
    }
}

#endif
