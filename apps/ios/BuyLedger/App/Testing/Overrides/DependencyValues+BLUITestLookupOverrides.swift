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

    /// 建立使用共用資料庫的幣別中繼資料 Service，並依設定包裝讀取失敗
    ///
    /// - Parameter configuration: UI 測試設定
    /// - Returns: 已套用測試失敗設定的幣別中繼資料 Service
    /// - Note: 要在注入 `sharedEnvironment` 之後呼叫
    func makeCurrencyMetadataService(
        _ configuration: BLUITestConfiguration
    ) -> CurrencyMetadataService {
        var currencyMetadataService = withDependencies {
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
        }
        return lookupService
    }
}

#endif
