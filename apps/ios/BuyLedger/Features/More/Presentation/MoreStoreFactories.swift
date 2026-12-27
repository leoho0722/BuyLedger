//
//  MoreStoreFactories.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

/// 更多分頁各工具建立共用 Store 的工廠，由 `MoreCoordinator` 取用
struct MoreStoreFactories: Sendable {

    // MARK: - Properties

    /// 匯率
    var fx: FxStoreFactory

    /// 客戶
    var customers: CustomersStoreFactory

    /// 報價
    var quote: QuoteStoreFactory

    /// 商品類別與對帳狀態的管理
    var lookupManagement: LookupManagementStoreFactory

    /// 訂單來源的管理
    var orderSourceManagement: OrderSourceManagementStoreFactory

    /// 付款方式的管理
    var paymentMethodManagement: PaymentMethodManagementStoreFactory

    /// 費用項目的管理
    var feeItemManagement: FeeItemManagementStoreFactory

    /// 設定
    var settings: SettingsStoreFactory
}

// MARK: - Computed Properties

#if DEBUG

extension MoreStoreFactories {

    /// Preview 使用的一組，每個工具都是固定內容
    static var previewValue: Self {
        Self(
            fx: .previewValue,
            customers: .previewValue,
            quote: .previewValue,
            lookupManagement: .previewValue,
            orderSourceManagement: .previewValue,
            paymentMethodManagement: .previewValue,
            feeItemManagement: .previewValue,
            settings: .previewValue
        )
    }
}

#endif

// MARK: - Internal Method

extension MoreStoreFactories {

    /// 以共用物件建立正式使用的一組
    ///
    /// - Parameter environment: App 的共用物件
    /// - Returns: 每個工具都使用同一個共用資料庫的工廠
    static func live(environment: KotlinReference<SharedEnvironment>) -> Self {
        Self(
            fx: .live(environment: environment),
            customers: .live(environment: environment),
            quote: .live(environment: environment),
            lookupManagement: .live(environment: environment),
            orderSourceManagement: .live(environment: environment),
            paymentMethodManagement: .live(environment: environment),
            feeItemManagement: .live(environment: environment),
            settings: .live(environment: environment)
        )
    }
}
