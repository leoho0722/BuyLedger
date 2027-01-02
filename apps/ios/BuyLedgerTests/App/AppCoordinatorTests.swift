//
//  AppCoordinatorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `AppCoordinator` 切換分頁與解讀目的地的單元測試
@MainActor
struct AppCoordinatorTests {

    /// 所有視窗共用的物件替身
    private let environment = AppCoordinatorTestEnvironment()

    // spectra-scenario: interface-consistency / First launch uses the default tab
    /// 驗證一開始在總覽，選擇其他分頁後換到該分頁
    @Test("一開始在總覽，選擇後換到該分頁")
    func select_選擇其他分頁_換到該分頁() {
        // Given
        let coordinator = environment.openWindow()
        let initialTab = coordinator.selectedTab

        // When
        coordinator.select(.insights)

        // Then
        #expect(initialTab == .dashboard)
        #expect(coordinator.selectedTab == .insights)
    }

    // spectra-scenario: shared-presentation-store / An order changes while another tab is on screen
    /// 驗證建立常駐分頁的 Store 之後，只有目前的分頁算在畫面上
    @Test("建立 Store 之後只有目前的分頁算在畫面上")
    func init_建立常駐分頁_只有總覽在畫面上() throws {
        // Given / When
        let coordinator = environment.openWindow()

        // Then
        #expect(coordinator.selectedTab == .dashboard)
        #expect(try #require(environment.stores.dashboard.stores.first).intents.isEmpty)
        #expect(
            try #require(environment.stores.orderList.stores.first).hasReceived([
                OrderListIntent.TabVisibilityChanged(isVisible: false)
            ])
        )
        #expect(
            try #require(environment.stores.campaignList.stores.first).hasReceived([
                CampaignListIntent.TabVisibilityChanged(isVisible: false)
            ])
        )
        #expect(
            try #require(environment.stores.insights.stores.first).hasReceived([
                InsightsIntent.TabVisibilityChanged(isVisible: false)
            ])
        )
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /// 驗證依序看過每個分頁時，離開與顯示的分頁各被告知一次，重選目前的分頁不再告知
    @Test("切換分頁時告知離開與顯示的分頁各一次")
    func select_依序看過每個分頁_各告知一次離開與顯示() throws {
        // Given
        let coordinator = environment.openWindow()

        // When
        for tab in [RootTab.orders, .orders, .campaigns, .insights, .more] {
            coordinator.select(tab)
        }

        // Then
        #expect(
            try #require(environment.stores.dashboard.stores.first).hasReceived([
                DashboardIntent.TabVisibilityChanged(isVisible: false)
            ])
        )
        #expect(
            try #require(environment.stores.orderList.stores.first).hasReceived(
                [false, true, false].map { OrderListIntent.TabVisibilityChanged(isVisible: $0) }
            )
        )
        #expect(
            try #require(environment.stores.campaignList.stores.first).hasReceived(
                [false, true, false].map { CampaignListIntent.TabVisibilityChanged(isVisible: $0) }
            )
        )
        #expect(
            try #require(environment.stores.insights.stores.first).hasReceived(
                [false, true, false].map { InsightsIntent.TabVisibilityChanged(isVisible: $0) }
            )
        )
    }

    // spectra-scenario: shared-presentation-store / Switching tabs and back
    /// 驗證切換分頁再回來時，各分頁的詳情與工具都是同一個 Store
    @Test("切換分頁再回來時保留每個分頁的堆疊")
    func select_切換所有分頁再回來_保留每個分頁的堆疊() {
        // Given
        let coordinator = environment.openWindow()
        coordinator.orders.showDetail(of: "A1")
        coordinator.campaigns.showDetail(of: "C1")
        coordinator.more.open(.customers)
        let ordersPath = coordinator.orders.path
        let campaignsPath = coordinator.campaigns.path
        let morePath = coordinator.more.path

        // When
        for tab in RootTab.allCases + RootTab.allCases {
            coordinator.select(tab)
        }

        // Then
        #expect(coordinator.orders.path == ordersPath)
        #expect(coordinator.campaigns.path == campaignsPath)
        #expect(coordinator.more.path == morePath)
        #expect(environment.stores.orderDetail.closeCounts == [0])
        #expect(environment.stores.campaignDetail.closeCounts == [0])
        #expect(environment.stores.customers.closeCounts == [0])
    }

    /// 驗證重選訂單分頁時保留等待中的 sheet，離開時才放棄
    @Test("重選訂單分頁時保留等待中的 sheet，離開才放棄")
    func select_有等待中的sheet_離開訂單分頁才放棄() throws {
        // Given
        let coordinator = environment.openWindow()
        coordinator.select(.orders)
        coordinator.orders.present(.merge(primaryID: "A1"))
        let handle = try #require(environment.stores.orderMerge.stores.first).handle
        coordinator.orders.receive(.merge(.closeRequested, from: handle.id))
        coordinator.orders.present(.merge(primaryID: "A2"))

        // When
        coordinator.select(.orders)
        let requestAfterReselecting = coordinator.orders.queuedRequest
        coordinator.select(.dashboard)

        // Then
        #expect(requestAfterReselecting == .merge(primaryID: "A2"))
        #expect(coordinator.orders.queuedRequest == nil)
    }

    // spectra-scenario: test-guard-effectiveness / Adding an order from the dashboard
    // spectra-scenario: app-layer-boundaries / A delegated intent reuses one navigation operation
    // spectra-scenario: app-layer-boundaries / A delegated intent reuses one navigation operation / two sources open the form of a new order
    /// 驗證從總覽新增訂單時，同一次更新切到訂單分頁並呈現表單
    @Test("從總覽新增訂單時，同一次更新切到訂單分頁並呈現表單")
    func receive_總覽要新增訂單_切到訂單分頁並呈現表單() {
        // Given
        let coordinator = environment.openWindow()
        let newOrder = OrderFormSeed(
            SharedPresentation.orderedit.OrderEditSeed.New(campaignName: nil)
        )

        // When
        coordinator.dashboard.receive(.navigate(.orderForm(newOrder)))

        // Then
        #expect(coordinator.selectedTab == .orders)
        #expect(
            coordinator.orders.sheet?.id == environment.stores.orderEdit.stores.first?.handle.id
        )
        #expect(environment.stores.orderEdit.requests == [newOrder])
    }

    // spectra-scenario: order-editor-options / The overview and the orders tab open the editor with the same options
    // spectra-scenario: app-layer-boundaries / A delegated intent reuses one navigation operation
    // spectra-scenario: app-layer-boundaries / A delegated intent reuses one navigation operation / two sources open the form of a new order
    // spectra-scenario: order-campaign-assignment / A new order from the overview offers the same campaigns as one from the orders tab
    /// 驗證從總覽與訂單分頁新增訂單時，表單的 Store 以同樣的內容建立，選項因此相同
    @Test("從總覽與訂單分頁新增訂單時以同樣的內容建立表單")
    func receive_總覽與訂單分頁新增訂單_以同樣的內容建立表單() {
        // Given
        let fromDashboard = environment.openWindow()
        let fromOrders = environment.openWindow()
        let newOrder = OrderFormSeed(
            SharedPresentation.orderedit.OrderEditSeed.New(campaignName: nil)
        )

        // When
        fromDashboard.dashboard.receive(.navigate(.orderForm(newOrder)))
        fromOrders.orders.receive(.list(.navigate(.orderForm(newOrder))))

        // Then
        #expect(environment.stores.orderEdit.requests == [newOrder, newOrder])
        #expect(fromOrders.selectedTab == .orders)
        #expect(fromOrders.orders.sheet != nil)
    }

    // spectra-scenario: shared-presentation-store / Opening an order from the list
    /// 驗證訂單詳情的目的地由訂單分頁推入，從哪個分頁前往都是同一條路徑
    ///
    /// - Parameter tab: 前往時所在的分頁
    @Test("從任何分頁前往訂單詳情都由訂單分頁推入", arguments: RootTab.allCases)
    func navigate_訂單詳情_由訂單分頁推入(tab: RootTab) {
        // Given
        let coordinator = environment.openWindow()
        coordinator.select(tab)

        // When
        coordinator.navigate(to: .orderDetail(orderID: "A1"))

        // Then
        #expect(coordinator.selectedTab == .orders)
        #expect(coordinator.orders.selectedOrderID == "A1")
        #expect(environment.stores.orderDetail.requests == ["A1"])
    }

    /// 驗證詳情要編輯與合併時，留在訂單分頁並保留詳情
    @Test("詳情要合併時留在訂單分頁並保留詳情")
    func receive_詳情要合併_呈現合併流程並保留詳情() throws {
        // Given
        let coordinator = environment.openWindow()
        coordinator.navigate(to: .orderDetail(orderID: "A1"))
        let handle = try #require(environment.stores.orderDetail.stores.first).handle

        // When
        coordinator.orders.receive(
            .detail(.navigate(.orderMerge(primaryID: "A1")), from: handle.id)
        )

        // Then
        #expect(coordinator.selectedTab == .orders)
        #expect(coordinator.orders.selectedOrderID == "A1")
        #expect(environment.stores.orderMerge.requests == ["A1"])
        #expect(coordinator.orders.sheet != nil)
    }

    // spectra-scenario: shared-presentation-store / Selecting a customer
    // spectra-scenario: navigation-path-integrity / Customer navigation uses the existing search result
    /// 驗證客戶頁選擇客戶後切到訂單分頁並只列出該客戶的訂單，客戶頁留著
    @Test("選擇客戶後切到訂單分頁並只列出該客戶的訂單")
    func receive_客戶頁選擇客戶_列出該客戶的訂單並保留客戶頁() throws {
        // Given
        let coordinator = environment.openWindow()
        coordinator.select(.more)
        coordinator.more.open(.customers)
        let listStore = try #require(environment.stores.orderList.stores.first)

        // When
        coordinator.more.receive(
            .customers(.navigate(.ordersOfCustomer(customerName: "Amy")))
        )

        // Then
        #expect(coordinator.selectedTab == .orders)
        #expect(
            listStore.hasReceived([
                OrderListIntent.TabVisibilityChanged(isVisible: false),
                OrderListIntent.TabVisibilityChanged(isVisible: true),
                OrderListIntent.CustomerOrdersRequested(customerName: "Amy"),
            ])
        )
        #expect(coordinator.orders.path.isEmpty)
        #expect(coordinator.more.currentEntry == .customers)
    }

    /// 驗證分析頁選擇類別後切到訂單分頁並只列出該類別的訂單
    @Test("選擇類別後切到訂單分頁並只列出該類別的訂單")
    func receive_分析頁選擇類別_列出該類別的訂單() throws {
        // Given
        let coordinator = environment.openWindow()
        let listStore = try #require(environment.stores.orderList.stores.first)

        // When
        coordinator.insights.receive(.navigate(.ordersOfCategory(categoryName: "美妝")))

        // Then
        #expect(coordinator.selectedTab == .orders)
        #expect(
            listStore.hasReceived([
                OrderListIntent.TabVisibilityChanged(isVisible: false),
                OrderListIntent.TabVisibilityChanged(isVisible: true),
                OrderListIntent.CategoryOrdersRequested(categoryName: "美妝"),
            ])
        )
    }

    /// 驗證前往訂單清單時只切換分頁，不改變篩選與詳情
    @Test("前往訂單清單時只切換分頁")
    func receive_總覽前往訂單清單_只切換分頁() throws {
        // Given
        let coordinator = environment.openWindow()
        coordinator.orders.showDetail(of: "A1")
        let listStore = try #require(environment.stores.orderList.stores.first)

        // When
        coordinator.dashboard.receive(.navigate(.orderList))

        // Then
        #expect(coordinator.selectedTab == .orders)
        #expect(
            listStore.hasReceived([
                OrderListIntent.TabVisibilityChanged(isVisible: false),
                OrderListIntent.TabVisibilityChanged(isVisible: true),
            ])
        )
        #expect(coordinator.orders.selectedOrderID == "A1")
    }

    /// 驗證前往開團詳情時切到開團分頁並推入詳情
    @Test("前往開團詳情時切到開團分頁並推入詳情")
    func navigate_開團詳情_切到開團分頁並推入詳情() {
        // Given
        let coordinator = environment.openWindow()

        // When
        coordinator.navigate(to: .campaignDetail(campaignID: "C1"))

        // Then
        #expect(coordinator.selectedTab == .campaigns)
        #expect(coordinator.campaigns.selectedCampaignID == "C1")
    }

    /// 驗證前往開團清單時只切換分頁，已經開著的詳情保留
    @Test("前往開團清單時只切換分頁")
    func navigate_開團清單_只切換分頁() {
        // Given
        let coordinator = environment.openWindow()
        coordinator.campaigns.showDetail(of: "C1")

        // When
        coordinator.navigate(to: .campaignList)

        // Then
        #expect(coordinator.selectedTab == .campaigns)
        #expect(coordinator.campaigns.selectedCampaignID == "C1")
    }

    /// 驗證前往開團表單時切到開團分頁並呈現表單
    @Test("前往開團表單時切到開團分頁並呈現表單")
    func navigate_開團表單_切到開團分頁並呈現表單() {
        // Given
        let coordinator = environment.openWindow()

        // When
        coordinator.navigate(to: .campaignForm(campaignID: "C1"))

        // Then
        #expect(coordinator.selectedTab == .campaigns)
        #expect(coordinator.campaigns.sheet != nil)
        #expect(environment.stores.campaignEditForm.requests.map(\.campaignID) == ["C1"])
    }

    /// 驗證從其他分頁前往資料遷移狀態頁時，開啟設定頁並在它之上推入
    @Test("從其他分頁前往資料遷移狀態頁時在設定頁之上推入")
    func navigate_資料遷移狀態頁_在設定頁之上推入() {
        // Given
        let coordinator = environment.openWindow()

        // When
        coordinator.navigate(to: .migrationStatus)

        // Then
        #expect(coordinator.selectedTab == .more)
        #expect(coordinator.more.currentEntry == .settings)
        #expect(coordinator.more.isMigrationStatusPresented)
    }

    /// 驗證使用者在設定頁點資料遷移時，經過根 Coordinator 推入狀態頁，設定頁留著
    @Test("在設定頁點資料遷移時推入狀態頁")
    func requestMigrationStatus_設定頁同意_推入狀態頁() throws {
        // Given
        let coordinator = environment.openWindow()
        coordinator.navigate(to: .settings)
        let store = try #require(environment.stores.settings.stores.first)
        store.outputsOnIntent = [.navigate(.migrationStatus)]

        // When
        coordinator.more.requestMigrationStatus()

        // Then
        #expect(coordinator.more.isMigrationStatusPresented)
        #expect(coordinator.more.path.count == 1)
        #expect(store.closeCount == 0)
    }

    /// 驗證停在資料遷移狀態頁時前往設定，收起狀態頁並沿用原本的設定頁
    @Test("停在資料遷移狀態頁時前往設定會收起狀態頁")
    func navigate_停在資料遷移狀態頁_回到設定頁() {
        // Given
        let coordinator = environment.openWindow()
        coordinator.navigate(to: .migrationStatus)
        coordinator.select(.orders)

        // When
        coordinator.navigate(to: .settings)

        // Then
        #expect(coordinator.selectedTab == .more)
        #expect(coordinator.more.currentEntry == .settings)
        #expect(!coordinator.more.isMigrationStatusPresented)
        #expect(environment.stores.settings.closeCounts == [0])
    }

    /// 驗證開啟設定頁時帶入目前的舊資料狀態，不固定當成已經匯入
    ///
    /// - Parameter legacyData: 舊版資料的狀態
    @Test(
        "開啟設定頁時帶入目前的舊資料狀態",
        arguments: [.absent, .pendingImport, .imported] as [LegacyDataState]
    )
    func navigate_前往設定_帶入舊資料狀態(legacyData: LegacyDataState) async {
        // Given
        await environment.updateSession { $0.legacyData = legacyData }
        let coordinator = environment.openWindow()

        // When
        coordinator.navigate(to: .settings)

        // Then
        #expect(environment.stores.settings.requests.map(\.legacyData) == [legacyData])
    }

    // spectra-scenario: shared-presentation-store / Opening the settings from the order list
    /// 驗證前往設定頁啟用 AI 摘要時，不論更多分頁目前開著什麼都停在設定頁
    ///
    /// - Parameter entry: 更多分頁目前開著的工具；沒有時為 `nil`
    @Test(
        "前往 AI 摘要的設定時停在設定頁",
        arguments: [nil, .customers, .settings] as [MoreCoordinator.Entry?]
    )
    func receive_前往AI設定_停在設定頁(entry: MoreCoordinator.Entry?) {
        // Given
        let coordinator = environment.openWindow()
        coordinator.more.select(entry)
        coordinator.select(.orders)

        // When
        coordinator.orders.receive(.list(.navigate(.settings)))

        // Then
        #expect(coordinator.selectedTab == .more)
        #expect(coordinator.more.currentEntry == .settings)
        #expect(coordinator.more.path.count == 1)
        #expect(environment.stores.settings.closeCounts == [0])
        #expect(environment.stores.customers.closeCounts.allSatisfy { $0 == 1 })
    }

    // spectra-scenario: app-settings / A settings write reaches every screen
    /// 驗證共用狀態的語言改變後，所有視窗都換成新的語言，不關閉任何 Store
    @Test("改變語言後所有視窗都換成新的語言")
    func language_共用狀態改變語言_所有視窗都更新() async {
        // Given
        let windows = [environment.openWindow(), environment.openWindow()]
        let initialLanguages = windows.map(\.language)

        // When
        await environment.updateSession { $0.language = .english }

        // Then
        #expect(initialLanguages == [.traditionalChinese, .traditionalChinese])
        #expect(windows.map(\.language) == [.english, .english])
        #expect(environment.stores.dashboard.closeCounts == [0, 0])
    }

    /// 驗證任何分頁有呈現中的畫面都算，不只目前的分頁
    @Test("任何分頁有呈現中的畫面都算")
    func isPresentingModal_其他分頁有表單_回報呈現中() {
        // Given
        let coordinator = environment.openWindow()
        let initial = coordinator.isPresentingModal

        // When
        coordinator.navigate(to: .campaignForm(campaignID: nil))
        coordinator.select(.dashboard)

        // Then
        #expect(!initial)
        #expect(coordinator.isPresentingModal)
    }
}

// MARK: - Nested Types

private extension AppCoordinatorTests {

    /// 總覽收到的意圖
    typealias DashboardIntent = SharedPresentation.dashboard.DashboardIntent

    /// 訂單清單收到的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent

    /// 開團清單收到的意圖
    typealias CampaignListIntent = SharedPresentation.campaigns.CampaignListIntent

    /// 分析收到的意圖
    typealias InsightsIntent = SharedPresentation.insights.InsightsIntent
}
