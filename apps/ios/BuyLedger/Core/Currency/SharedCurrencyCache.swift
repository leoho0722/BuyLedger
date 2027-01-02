//
//  SharedCurrencyCache.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation

/// 存在共用資料庫的幣別快取
struct SharedCurrencyCache: Sendable {

    // MARK: - Properties

    /// 共用模組的幣別快取讀寫
    private let cache: KotlinReference<SharedData.CurrencyCache>

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameter environment: 共用模組的物件
    init(environment: KotlinReference<SharedEnvironment>) {
        cache = KotlinReference(environment.object.currencyCache())
    }
}

// MARK: - Internal Method

extension SharedCurrencyCache {

    /// 切換主要來源之前複製另一份快取，之後離線時仍有幣別清單
    ///
    /// 另一份是空的，或這裡的比較新時不複製；中斷後重做的結果相同
    ///
    /// - Parameter other: 要複製的快取
    /// - Throws: 讀取或寫入任何一份失敗時丟出原本的錯誤
    func copy(from other: any CurrencyCacheProtocol) async throws(PersistenceError) {
        let source = try await other.fetch()
        guard !source.codes.isEmpty, let sourceUpdatedAt = source.updatedAt else {
            return
        }

        let current = try await fetch()
        if let updatedAt = current.updatedAt,
           EpochMilliseconds(updatedAt) >= EpochMilliseconds(sourceUpdatedAt) {
            return
        }

        try await replaceAll(source.codes, updatedAt: sourceUpdatedAt)
    }
}

// MARK: - CurrencyCacheProtocol

extension SharedCurrencyCache: CurrencyCacheProtocol {

    /// 讀取整份快取
    ///
    /// - Returns: 幣別代碼與更新時間
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func fetch() async throws(PersistenceError) -> CurrencyCacheContent {
        do throws(SharedLedgerError) {
            let read = try await cache.mapCall { try await $0.fetch() }
            switch read.sealedType() {
            case .loaded(let result):
                return CurrencyCacheContent(
                    codes: result.value.codes,
                    updatedAt: result.value.updatedAtEpochMillis.map { EpochMilliseconds($0).date }
                )

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 取代整份快取，失敗時保留原本的內容
    ///
    /// - Parameters:
    ///   - codes: 幣別代碼
    ///   - updatedAt: 更新的時間，不滿一毫秒的部分捨去
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func replaceAll(_ codes: [String], updatedAt: Date) async throws(PersistenceError) {
        do throws(SharedLedgerError) {
            let write = try await cache.mapCall { cache in
                try await cache.replaceAll(
                    codes: codes,
                    updatedAtEpochMillis: EpochMilliseconds(updatedAt).value
                )
            }
            if case .failed(let result) = write.sealedType() {
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }
}
