//
//  CurrencyMetadataServiceTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import BuyLedgerShared
import Foundation

@testable import BuyLedger

/// 建立以測試替身運作的幣別主檔 Service
enum CurrencyMetadataServiceTestSupport {}

// MARK: - Internal Method

extension CurrencyMetadataServiceTestSupport {

    /// 以共用資料庫的快取建立正式幣別主檔 Service
    ///
    /// - Parameters:
    ///   - environment: 存放快取的共用物件
    ///   - httpClient: 替後端作答的 HTTP client
    ///   - now: 測試使用的固定時間
    /// - Returns: 使用測試替身的正式 Service
    static func makeService(
        environment: KotlinReference<SharedEnvironment>,
        httpClient: MockHTTPClient,
        now: Date
    ) -> CurrencyMetadataService {
        CurrencyMetadataService(
            cache: SharedCurrencyCache(environment: environment),
            backend: BackendClientTestSupport.makeClient(httpClient: httpClient),
            now: { now }
        )
    }
}
