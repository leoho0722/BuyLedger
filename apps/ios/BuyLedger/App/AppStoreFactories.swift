//
//  AppStoreFactories.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

/// 建立各畫面共用 Store 的工廠，由 App 進入點組成一份，交給各 Coordinator 取用
struct AppStoreFactories: Sendable {

    // MARK: - Properties

    /// 總覽
    var dashboard: DashboardStoreFactory

    /// 訂單清單
    var orderList: OrderListStoreFactory

    /// 訂單詳情
    var orderDetail: OrderDetailStoreFactory

    /// 訂單表單
    var orderEdit: OrderEditStoreFactory

    /// 合併候選與照片挑選
    var orderMerge: OrderMergeStoreFactory

    /// AI 商品明細摘要
    var aiSummary: AISummaryStoreFactory

    /// 開團清單
    var campaignList: CampaignStoreFactory

    /// 開團詳情
    var campaignDetail: CampaignDetailStoreFactory

    /// 開團表單
    var campaignEditForm: CampaignEditFormStoreFactory

    /// 分析
    var insights: InsightsStoreFactory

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

extension AppStoreFactories {

    /// Preview 使用的一份，每個畫面都是固定內容
    static var previewValue: Self {
        Self(
            dashboard: .previewValue,
            orderList: .previewValue,
            orderDetail: .previewValue,
            orderEdit: .previewValue,
            orderMerge: .previewValue,
            aiSummary: .previewValue,
            campaignList: .previewValue,
            campaignDetail: .previewValue,
            campaignEditForm: .previewValue,
            insights: .previewValue,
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

extension AppStoreFactories {

    /// 以共用物件建立正式使用的一份
    ///
    /// - Parameter environment: App 的共用物件
    /// - Returns: 每個畫面都使用同一個共用資料庫的工廠
    static func live(environment: SharedEnvironment) -> Self {
        let reference = KotlinReference(environment)
        return Self(
            dashboard: DashboardStoreFactory(environment: reference),
            orderList: .live(environment: environment),
            orderDetail: .live(environment: environment),
            orderEdit: .live(environment: environment),
            orderMerge: .live(environment: environment),
            aiSummary: AISummaryStoreFactory(environment: reference),
            campaignList: CampaignStoreFactory(environment: reference),
            campaignDetail: CampaignDetailStoreFactory(environment: reference),
            campaignEditForm: CampaignEditFormStoreFactory(environment: reference),
            insights: InsightsStoreFactory(environment: reference),
            fx: FxStoreFactory(environment: reference),
            customers: CustomersStoreFactory(environment: reference),
            quote: QuoteStoreFactory(environment: reference),
            lookupManagement: LookupManagementStoreFactory(environment: reference),
            orderSourceManagement: OrderSourceManagementStoreFactory(environment: reference),
            paymentMethodManagement: PaymentMethodManagementStoreFactory(environment: reference),
            feeItemManagement: FeeItemManagementStoreFactory(environment: reference),
            settings: SettingsStoreFactory(environment: reference)
        )
    }
}
