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
    var fx: FXStoreFactory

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

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension MoreStoreFactories {

    /// 以共用物件建立正式使用的一組，每個工具都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            fx: FXStoreFactory(environment: environment),
            customers: CustomersStoreFactory(environment: environment),
            quote: QuoteStoreFactory(environment: environment),
            lookupManagement: LookupManagementStoreFactory(environment: environment),
            orderSourceManagement: OrderSourceManagementStoreFactory(environment: environment),
            paymentMethodManagement: PaymentMethodManagementStoreFactory(environment: environment),
            feeItemManagement: FeeItemManagementStoreFactory(environment: environment),
            settings: SettingsStoreFactory(environment: environment)
        )
    }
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
