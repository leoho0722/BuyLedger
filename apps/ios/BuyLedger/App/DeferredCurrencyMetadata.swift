//
//  DeferredCurrencyMetadata.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Synchronization

/// 共用容器建立之後才能組成的幣別主檔服務
///
/// 平台功能要在建立共用容器時交出，幣別快取卻存在共用容器的資料庫，所以先交出這個物件，組成之後再放進來
final class DeferredCurrencyMetadata: Sendable {

    // MARK: - Properties

    /// 組成的服務，還沒有組成時為 `nil`
    private let service = Mutex<CurrencyMetadataService?>(nil)
}

// MARK: - Internal Method

extension DeferredCurrencyMetadata {

    /// 放進組成的服務，要在建立任何共用 Store 之前呼叫
    ///
    /// - Parameter newService: 組成的服務
    func provide(_ newService: CurrencyMetadataService) {
        service.withLock {
            $0 = newService
        }
    }

    /// 取得組成的服務
    ///
    /// - Returns: ``provide(_:)`` 放進來的服務
    func current() -> CurrencyMetadataService {
        guard let current = service.withLock({ $0 }) else {
            // 共用 Store 還沒建立就讀取幣別，代表啟動順序有誤
            fatalError("The currency metadata service must be provided before creating a store.")
        }
        return current
    }
}
