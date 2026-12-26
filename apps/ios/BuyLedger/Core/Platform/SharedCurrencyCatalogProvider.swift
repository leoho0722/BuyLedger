//
//  SharedCurrencyCatalogProvider.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime
import OSLog

/// 以 `CurrencyMetadataService` 提供共用程式碼的支援幣別清單
final class SharedCurrencyCatalogProvider: KotlinBase, SharedCapabilities.CurrencyCatalogProvider {

    // MARK: - Properties

    /// 取用幣別主檔服務
    private let makeService: MakeService

    /// 記錄讀取快取的失敗
    private let record: Record

    // MARK: - Init

    /// 指定取用幣別主檔服務與記錄失敗的方式，建立時不取用服務
    ///
    /// - Parameters:
    ///   - makeService: 每次讀取或刷新時取用幣別主檔服務
    ///   - record: 記錄讀取快取的失敗，預設寫進 `AppLogger.persistence`
    init(
        makeService: @escaping MakeService,
        record: @escaping Record = { error in
            let detail = String(describing: error)
            AppLogger.persistence.error("讀取幣別快取失敗：\(detail, privacy: .private)")
        }
    ) {
        self.makeService = makeService
        self.record = record
        super.init()
    }

    // MARK: - Internal Method

    /// 讀取快取的幣別清單
    ///
    /// - Returns: 依代碼排序的幣別代碼；沒有快取或讀取失敗時是空清單
    /// - Throws: 呼叫端被取消而讀取失敗時丟出 `CancellationError`
    func cachedCodes() async throws -> [String] {
        let service = makeService()
        do throws(CurrencyMetadataServiceError) {
            return try await service.fetchCodes().map(\.rawValue)
        } catch {
            try Task.checkCancellation()
            record(error)
            return []
        }
    }

    /// 快取過期或不存在時重新取得清單
    ///
    /// - Parameter maxAgeSeconds: 快取超過幾秒視為過期
    /// - Returns: 刷新的結果
    /// - Throws: 呼叫端被取消而刷新失敗時丟出 `CancellationError`
    func refreshIfStale(
        maxAgeSeconds: Int64
    ) async throws -> any SharedCapabilities.CurrencyRefreshResult {
        let service = makeService()
        do throws(CurrencyMetadataServiceError) {
            guard try await service.refreshIfStale(TimeInterval(maxAgeSeconds)) else {
                return SharedCapabilities.CurrencyRefreshResult.StillFresh.shared
            }
            return SharedCapabilities.CurrencyRefreshResult.Refreshed.shared
        } catch {
            try Task.checkCancellation()
            return refreshResult(for: error)
        }
    }
}

// MARK: - Nested Types

extension SharedCurrencyCatalogProvider {

    /// 取用幣別主檔服務
    ///
    /// - Returns: 目前使用的幣別主檔服務
    typealias MakeService = @Sendable () -> CurrencyMetadataService

    /// 記錄讀取快取的失敗
    ///
    /// - Parameter error: 失敗的原因
    typealias Record = @Sendable (_ error: CurrencyMetadataServiceError) -> Void
}

// MARK: - Private Method

private extension SharedCurrencyCatalogProvider {

    /// 把刷新失敗的原因轉成共用的刷新結果
    ///
    /// - Parameter error: 幣別主檔服務丟出的錯誤
    /// - Returns: 對應的刷新結果
    func refreshResult(
        for error: CurrencyMetadataServiceError
    ) -> any SharedCapabilities.CurrencyRefreshResult {
        switch error {
        case .api(let apiError):
            return SharedCapabilities.CurrencyRefreshResult.NetworkFailed(
                failure: apiError.sharedNetworkFailure
            )

        case .persistence(.emptyCodeList):
            return SharedCapabilities.CurrencyRefreshResult.EmptyResponse.shared

        case .persistence(.storage):
            return SharedCapabilities.CurrencyRefreshResult.StorageFailed.shared
        }
    }
}
