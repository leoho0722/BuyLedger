//
//  MockAppStoreFactories.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 全部畫面的 Store 工廠替身，組成 Coordinator 取用的 `AppStoreFactories`
@MainActor
final class MockAppStoreFactories {

    // MARK: - Properties

    /// 總覽
    let dashboard = MockScreenStores(
        DashboardStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: DashboardViewState(content: .loading)
    )

    /// 訂單清單
    let orderList = MockScreenStores(
        OrderListStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: OrderListViewState.makeSample()
    )

    /// 訂單詳情，要求是訂單編號
    let orderDetail = MockScreenStores(
        OrderDetailStoreFactory.Handle.self,
        request: LedgerOrder.ID.self,
        initialViewState: OrderDetailViewState.makeSample()
    )

    /// 訂單表單，要求是開啟的方式
    let orderEdit = MockScreenStores(
        OrderEditStoreFactory.Handle.self,
        request: OrderFormSeed.self,
        initialViewState: OrderEditViewState.makeSample()
    )

    /// 合併流程，要求是主訂單編號
    let orderMerge = MockScreenStores(
        OrderMergeStoreFactory.Handle.self,
        request: LedgerOrder.ID.self,
        initialViewState: OrderMergeViewState.sample
    )

    /// AI 摘要
    let aiSummary = MockScreenStores(
        AISummaryStoreFactory.Handle.self,
        request: AISummaryStoreFactory.Request.self,
        initialViewState: AISummaryViewState.sample
    )

    /// 開團清單
    let campaignList = MockScreenStores(
        CampaignStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: CampaignListViewState.makeSample()
    )

    /// 開團詳情
    let campaignDetail = MockScreenStores(
        CampaignDetailStoreFactory.Handle.self,
        request: CampaignDetailStoreFactory.Request.self,
        initialViewState: CampaignDetailViewState.makeSample()
    )

    /// 開團表單，要求是要編輯的開團識別值
    let campaignEditForm = MockScreenStores(
        CampaignEditFormStoreFactory.Handle.self,
        request: Campaign.ID?.self,
        initialViewState: CampaignEditFormViewState.makeSample()
    )

    /// 分析
    let insights = MockScreenStores(
        InsightsStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: InsightsViewState.sample
    )

    /// 匯率
    let fx = MockScreenStores(
        FxStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: FxViewState.sample
    )

    /// 客戶
    let customers = MockScreenStores(
        CustomersStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: CustomersViewState.sample
    )

    /// 報價
    let quote = MockScreenStores(
        QuoteStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: QuoteViewState.sample
    )

    /// 商品類別與對帳狀態的管理，要求是主檔的種類
    let lookupManagement = MockScreenStores(
        LookupManagementStoreFactory.Handle.self,
        request: LookupManagedKind.self,
        initialViewState: LookupManagementViewState.sample
    )

    /// 訂單來源的管理
    let orderSourceManagement = MockScreenStores(
        OrderSourceManagementStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: OrderSourceManagementViewState.sample
    )

    /// 付款方式的管理
    let paymentMethodManagement = MockScreenStores(
        PaymentMethodManagementStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: PaymentMethodManagementViewState.sample
    )

    /// 費用項目的管理
    let feeItemManagement = MockScreenStores(
        FeeItemManagementStoreFactory.Handle.self,
        request: Void.self,
        initialViewState: FeeItemManagementViewState.sample
    )

    /// 設定，要求是 App 提供的內容
    let settings = MockScreenStores(
        SettingsStoreFactory.Handle.self,
        request: SettingsStoreFactory.Request.self,
        initialViewState: SettingsViewState.sample
    )
}

// MARK: - Computed Properties

extension MockAppStoreFactories {

    /// 每個畫面都使用這些替身的工廠
    var factories: AppStoreFactories {
        AppStoreFactories(
            dashboard: DashboardStoreFactory(make: {
                MainActor.assumeIsolated { self.dashboard.makeHandle(for: ()) }
            }),
            orderList: OrderListStoreFactory(make: { self.orderList.makeHandle(for: ()) }),
            orderDetail: OrderDetailStoreFactory(make: { self.orderDetail.makeHandle(for: $0) }),
            orderEdit: OrderEditStoreFactory(make: {
                self.orderEdit.makeHandle(for: OrderFormSeed($0))
            }),
            orderMerge: OrderMergeStoreFactory(make: { self.orderMerge.makeHandle(for: $0) }),
            aiSummary: AISummaryStoreFactory(make: { request in
                MainActor.assumeIsolated { self.aiSummary.makeHandle(for: request) }
            }),
            campaignList: CampaignStoreFactory(make: {
                MainActor.assumeIsolated { self.campaignList.makeHandle(for: ()) }
            }),
            campaignDetail: CampaignDetailStoreFactory(make: { request in
                MainActor.assumeIsolated { self.campaignDetail.makeHandle(for: request) }
            }),
            campaignEditForm: CampaignEditFormStoreFactory(make: { campaignID in
                MainActor.assumeIsolated { self.campaignEditForm.makeHandle(for: campaignID) }
            }),
            insights: InsightsStoreFactory(make: {
                MainActor.assumeIsolated { self.insights.makeHandle(for: ()) }
            }),
            fx: FxStoreFactory(make: {
                MainActor.assumeIsolated { self.fx.makeHandle(for: ()) }
            }),
            customers: CustomersStoreFactory(make: {
                MainActor.assumeIsolated { self.customers.makeHandle(for: ()) }
            }),
            quote: QuoteStoreFactory(make: {
                MainActor.assumeIsolated { self.quote.makeHandle(for: ()) }
            }),
            lookupManagement: LookupManagementStoreFactory(make: { kind in
                MainActor.assumeIsolated { self.lookupManagement.makeHandle(for: kind) }
            }),
            orderSourceManagement: OrderSourceManagementStoreFactory(make: {
                MainActor.assumeIsolated { self.orderSourceManagement.makeHandle(for: ()) }
            }),
            paymentMethodManagement: PaymentMethodManagementStoreFactory(make: {
                MainActor.assumeIsolated { self.paymentMethodManagement.makeHandle(for: ()) }
            }),
            feeItemManagement: FeeItemManagementStoreFactory(make: {
                MainActor.assumeIsolated { self.feeItemManagement.makeHandle(for: ()) }
            }),
            settings: SettingsStoreFactory(make: { request in
                MainActor.assumeIsolated { self.settings.makeHandle(for: request) }
            })
        )
    }
}
