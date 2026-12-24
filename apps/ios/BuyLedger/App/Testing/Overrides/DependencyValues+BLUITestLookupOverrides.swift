//
//  DependencyValues+BLUITestLookupOverrides.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

#if DEBUG

import Dependencies

// MARK: - Internal Method

extension DependencyValues {

    /// 建立使用 UI 測試 container 的幣別中繼資料 Service，並依設定包裝讀取失敗
    ///
    /// - Parameters:
    ///   - configuration: UI 測試設定
    ///   - database: 指向 UI 測試 container 與 store 位置的交易資料庫
    /// - Returns: 已套用測試失敗設定的幣別中繼資料 Service
    func makeCurrencyMetadataService(
        _ configuration: BLUITestConfiguration,
        database: BuyLedgerDatabase
    ) -> CurrencyMetadataService {
        var currencyMetadataService = withDependencies {
            $0.buyLedgerDatabase = database
            $0.httpClient = BLUITestCurrencyMetadataHTTPClient()
            $0.appConfigurationStore = BLUITestCurrencyMetadataConfigurationStore()
            $0.date = .constant(configuration.referenceDate)
        } operation: {
            CurrencyMetadataService.liveValue
        }

        if configuration.loadFailure == .lookups {
            let loadError: CurrencyMetadataServiceError = .persistence(
                .storage(BLUITestErrorFactory.persistenceLoadFailed(source: .currencyCodes))
            )
            currencyMetadataService.fetchCodes = { () throws(CurrencyMetadataServiceError) in
                throw loadError
            }
            // 刷新也失敗，避免載入失敗時寫入資料
            currencyMetadataService.refreshIfStale = { _ throws(CurrencyMetadataServiceError) in
                throw loadError
            }
        }
        return currencyMetadataService
    }

    /// 依設定包裝主檔的讀寫失敗
    ///
    /// - Parameters:
    ///   - service: 正式的主檔 Service
    ///   - configuration: UI 測試設定
    /// - Returns: 已套用測試失敗設定的主檔 Service
    func applyFailures(
        to service: LookupService,
        _ configuration: BLUITestConfiguration
    ) -> LookupService {
        var lookupService = service

        if configuration.loadFailure == .lookups {
            lookupService.fetchCatalog = {
                LookupCatalogReadResult(
                    catalog: LookupCatalog(),
                    failedKinds: Set(LookupCatalogKind.allCases)
                )
            }
        }

        if configuration.shouldFailLookupWrites {
            lookupService.addItem = { _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            lookupService.removeItem = { _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            lookupService.renameItem = { _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            lookupService.applyPaymentMethodEdit = { _, _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            lookupService.addFeeItem = { _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            lookupService.removeFeeItem = { _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            lookupService.updateFeeItem = { _, _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            lookupService.updateOrderSource = { _, _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            lookupService.addAcceptedPaymentMethod = { _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
        } else if configuration.shouldStaggerCategoryWriteFailures {
            applyStaggeredCategoryWriteFailures(to: &lookupService)
        }
        return lookupService
    }
}

// MARK: - Private Method

private extension DependencyValues {

    /// 商品類別新增送出後讓先前的刪除立即失敗，稍後才回覆新增失敗
    ///
    /// - Parameter lookupService: 要覆寫商品類別新增與刪除的測試 Service
    func applyStaggeredCategoryWriteFailures(to lookupService: inout LookupService) {
        let (addStarted, continuation) = AsyncStream<Void>.makeStream(
            bufferingPolicy: .bufferingNewest(1)
        )
        let removeItem = lookupService.removeItem
        let addItem = lookupService.addItem
        lookupService.removeItem = { kind, name throws(PersistenceError) in
            if kind == .category {
                var signals = addStarted.makeAsyncIterator()
                _ = await signals.next()
                throw BLUITestErrorFactory.persistenceSaveFailed()
            } else {
                return try await removeItem(kind, name)
            }
        }
        lookupService.addItem = { kind, addition throws(PersistenceError) in
            if kind == .category {
                continuation.yield(())
                continuation.finish()
                // 留時間讓新增表單關好，讓 UI 測試先看到刪除失敗提示
                try? await Task.sleep(for: .seconds(6)) // 失敗可忽略，因為取消延遲後仍回傳存檔失敗
                throw BLUITestErrorFactory.persistenceSaveFailed()
            } else {
                return try await addItem(kind, addition)
            }
        }
    }
}

#endif
