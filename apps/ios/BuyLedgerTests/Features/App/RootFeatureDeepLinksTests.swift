//
//  RootFeatureDeepLinksTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 TestStore 驗證總覽、分析與訂單頁的深連結，如何切換分頁、推入詳情、開啟表單與套用篩選
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct RootFeatureDeepLinksTests {

    /// 驗證總覽要求開啟開團詳情時，切到開團分頁並推入該團的詳情
    @Test
    func dashboardOutput_點選總覽開團_切至開團頁並推入該團詳情() async {
        // Given
        let details = MockCampaignDetailStoreFactory()
        let store = makeCampaignDeepLinkStore(details: details)

        // When
        await store.send(.dashboardOutput(.navigate(.campaignDetail(campaignID: "C1")))) {
            $0.selectedTab = .campaigns
        }

        // Then
        await assertCampaignDeepLink(store, details: details)
    }

    // spectra-scenario: campaign-analytics-surfaces / The selected campaign no longer exists
    /// 驗證總覽要求開啟開團清單時，只切到開團分頁，不推入詳情
    @Test
    func dashboardOutput_點選的開團已不存在_只切至開團頁() async {
        // Given
        let details = MockCampaignDetailStoreFactory()
        let store = makeCampaignDeepLinkStore(details: details)

        // When
        await store.send(.dashboardOutput(.navigate(.allCampaigns))) {
            $0.selectedTab = .campaigns
        }

        // Then
        await store.finish()
        #expect(details.requests.isEmpty)
    }

    /// 驗證更多頁要求前往開團詳情時，切到開團分頁並由開團的路由推入詳情
    @Test
    func more_前往開團詳情_切至開團頁並推入該團詳情() async {
        // Given
        let details = MockCampaignDetailStoreFactory()
        let store = makeCampaignDeepLinkStore(details: details)

        // When
        await store.send(
            .more(.delegate(.navigationRequested(.campaignDetail(campaignID: "C1"))))
        ) {
            $0.selectedTab = .campaigns
        }

        // Then
        await assertCampaignDeepLink(store, details: details)
    }

    /// 驗證總覽點選新增訂單時，切到訂單分頁並開啟新增用的表單，表單不帶原始訂單
    @Test
    func dashboardOutput_點選新增訂單_切至訂單頁並開啟表單() async {
        // Given
        let store = TestStore(initialState: RootFeatureTestSupport.makeIsolatedRootState()) {
            RootFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        // When
        await store.send(.dashboardOutput(.navigate(.newOrder))) {
            $0.selectedTab = .orders
            $0.orders.presentation.destination = .edit(
                OrderEditFeature.State(
                    id: UUID(0),
                    options: OrderEditOptions(
                        currencyCodes: [.twd, .krw, .jpy, .usd, .cny],
                        calendar: TestEnvironment.fixedCalendar()
                    ),
                    currentDate: TestEnvironment.fixedNow
                )
            )
        }

        // Then
        await store.finish()
        #expect(store.state.selectedTab == .orders)
        #expect(store.state.orders.presentation.destination?.edit?.original == nil)
    }

    /// 驗證總覽點選「查看全部」時，切到訂單分頁
    @Test
    func dashboardOutput_點選檢視全部訂單_切至訂單頁() async {
        // Given
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        }

        // When
        await store.send(.dashboardOutput(.navigate(.allOrders))) {
            $0.selectedTab = .orders
        }

        // Then
        await store.finish()
        #expect(store.state.selectedTab == .orders)
    }

    /// 驗證收到總覽的重新整理輸出時，請求開團與主檔目錄載入，主檔完成後再請求訂單載入，不重讀設定
    ///
    /// - Note: 未覆寫 `settingsService.load` 的依賴，若被呼叫會使測試失敗
    /// - Note: 開團、主檔目錄與訂單都已載入，載入請求都不再讀資料，本測試只驗證請求依序送出
    @Test
    func dashboardOutput_總覽要求重新整理_經主檔目錄後請求訂單且不重讀設定() async {
        // Given
        var state = RootFeature.State()
        state.orders.load.$hasLoaded.withLock {
            $0 = true
        }
        state.more.catalog.hasLoaded = true
        state.campaignLoad.hasLoaded = true

        let store = TestStore(initialState: state) {
            RootFeature()
        }

        // When
        await store.send(.dashboardOutput(.refreshRequested))

        // Then
        await store.receive(\.campaignLoad.loadRequested)
        await store.receive(\.more.catalogLoadRequested)
        await store.receive(\.more.catalog.loadRequested)
        await store.receive(\.more.catalog.delegate.loadFinished)
        await store.receive(\.more.delegate.catalogLoadFinished)
        await store.receive(\.orders.rootRequest.load)
        await store.receive(\.orders.load.loadRequested)
        await store.finish()
    }

    /// 驗證分析頁要求開啟開團詳情時，切到開團分頁並推入該團的詳情
    @Test
    func insightsOutput_點選洞察開團_切至開團頁並推入該團詳情() async {
        // Given
        let details = MockCampaignDetailStoreFactory()
        let store = makeCampaignDeepLinkStore(details: details)

        // When
        await store.send(.insightsOutput(.navigate(.campaignDetail(campaignID: "C1")))) {
            $0.selectedTab = .campaigns
        }

        // Then
        await assertCampaignDeepLink(store, details: details)
    }

    /// 驗證分析頁點選類別排行時，切到訂單分頁，並以該類別取代原本的多類別篩選
    @Test
    func insightsOutput_點選洞察分類_切至訂單頁並篩選分類() async {
        // Given
        var state = RootFeature.State()
        state.orders.list.selectedCategories = ["snacks", "books"]
        let store = TestStore(initialState: state) {
            RootFeature()
        }

        // When
        await store.send(.insightsOutput(.navigate(.ordersOfCategory(categoryName: "beauty")))) {
            $0.selectedTab = .orders
            $0.orders.list.dateContext = OrderDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            $0.orders.list.selectedCategories = ["beauty"]
        }

        // Then
        await store.finish()
        #expect(store.state.selectedTab == .orders)
        #expect(store.state.orders.list.selectedCategories == ["beauty"])
    }

    /// 驗證共用畫面要求前往資料遷移狀態頁時，切到更多頁並推入設定頁，狀態頁的入口在設定頁裡
    @Test
    func more_前往資料遷移狀態_切至更多頁並推入設定頁() async {
        // Given
        let factory = MockSettingsStoreFactory()
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.selectedTab = .orders
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.settingsStoreFactory = factory.factory
        }

        // When
        await store.send(.more(.delegate(.navigationRequested(.migrationStatus)))) {
            $0.selectedTab = .more
        }

        // Then
        await store.receive(\.more.settingsRequested) {
            let handle = try #require(factory.handles.last)
            $0.more.path[id: 0] = .settings(MoreFeature.SettingsElement.State(handle: handle))
        }
        await store.finish()
        #expect(store.state.selectedTab == .more)
    }

    /// 驗證更多頁沒有任何頁面時，從 AI 提示前往設定會切到更多頁，並推入唯一的設定頁
    @Test
    func orders_更多頁為空時前往開啟人工智慧設定_推入唯一設定頁() async {
        // Given
        let factory = MockSettingsStoreFactory()
        var initial = RootFeature.State()
        initial.orders.presentation.destination = .alert(
            OrdersPresentationFeatureTestSupport.aiDisabledAlert()
        )
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.settingsStoreFactory = factory.factory
        }

        // When
        await store.send(
            .orders(.presentation(.destination(.presented(.alert(.goToAISettings)))))
        ) {
            $0.orders.presentation.destination = nil
        }

        // Then
        await store.receive(\.orders.presentation.delegate.aiSettingsRequested)
        await store.receive(\.orders.delegate.aiSettingsRequested) {
            $0.selectedTab = .more
        }
        await store.receive(\.more.settingsRequested) {
            let handle = try #require(factory.handles.last)
            $0.more.path[id: 0] = .settings(MoreFeature.SettingsElement.State(handle: handle))
        }
        await store.finish()
        #expect(store.state.selectedTab == .more)
        #expect(store.state.more.path.count == 1)
        #expect(factory.appVersions == ["—"])
        #expect(factory.closeCounts == [0])
    }

    /// 驗證更多頁已有頁面時，從 AI 提示前往設定會先清空所有頁面並各關閉一次它們的共用 Store，再推入唯一的設定頁
    @Test
    func orders_更多頁已有頁面時前往開啟人工智慧設定_只留設定頁() async {
        // Given
        let factory = MockSettingsStoreFactory()
        let fxFactory = MockFxStoreFactory()
        let quoteFactory = MockQuoteStoreFactory()
        var initial = RootFeature.State()
        initial.more.path.append(
            .fx(MoreFeature.FxElement.State(handle: fxFactory.makeHandle()))
        )
        initial.more.path.append(factory.makeElement())
        initial.more.path.append(
            .quote(MoreFeature.QuoteElement.State(handle: quoteFactory.makeHandle()))
        )
        initial.orders.presentation.destination = .alert(
            OrdersPresentationFeatureTestSupport.aiDisabledAlert()
        )
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.settingsStoreFactory = factory.factory
        }

        // When
        await store.send(
            .orders(.presentation(.destination(.presented(.alert(.goToAISettings)))))
        ) {
            $0.orders.presentation.destination = nil
        }

        // Then
        await store.receive(\.orders.presentation.delegate.aiSettingsRequested)
        await store.receive(\.orders.delegate.aiSettingsRequested) {
            $0.selectedTab = .more
        }
        await store.receive(\.more.settingsRequested) {
            $0.more.path.removeAll()
            let handle = try #require(factory.handles.last)
            $0.more.path[id: 3] = .settings(MoreFeature.SettingsElement.State(handle: handle))
        }
        await store.finish()
        #expect(store.state.selectedTab == .more)
        #expect(store.state.more.path.count == 1)
        #expect(fxFactory.closeCounts == [1])
        #expect(quoteFactory.closeCounts == [1])
        #expect(factory.handles.count == 2)
        #expect(factory.closeCounts == [1, 0])
    }

    /// 驗證設定頁已開啟時從 AI 提示前往設定，保留同一個堆疊元素與它的共用 Store，並切到更多頁
    @Test
    func orders_更多頁已開啟設定時前往人工智慧設定_保留既有設定頁() async {
        // Given
        let factory = MockSettingsStoreFactory()
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.selectedTab = .orders
        initial.more.path.append(factory.makeElement())
        let pathIDs = initial.more.path.ids
        initial.orders.presentation.destination = .alert(
            OrdersPresentationFeatureTestSupport.aiDisabledAlert()
        )
        let store = TestStore(initialState: initial) {
            RootFeature()
        }

        // When
        await store.send(
            .orders(.presentation(.destination(.presented(.alert(.goToAISettings)))))
        ) {
            $0.orders.presentation.destination = nil
        }

        // Then
        await store.receive(\.orders.presentation.delegate.aiSettingsRequested)
        await store.receive(\.orders.delegate.aiSettingsRequested) {
            $0.selectedTab = .more
        }
        await store.receive(\.more.settingsRequested)
        await store.finish()
        #expect(store.state.selectedTab == .more)
        #expect(store.state.more.path.ids == pathIDs)
        #expect(store.state.more.path.count == 1)
        #expect(store.state.more.path[id: 0, case: \.settings]?.handle == factory.handles.first)
        #expect(factory.closeCounts == [0])
    }
}

// MARK: - Private Method

private extension RootFeatureDeepLinksTests {

    /// 建立已載入「四月韓國團」並放入開團清單的測試 `store`，供各頁的開團跳轉測試共用
    ///
    /// - Parameter details: 建立詳情替身的工廠
    /// - Returns: 尚未處理跳轉的測試 `store`
    func makeCampaignDeepLinkStore(
        details: MockCampaignDetailStoreFactory
    ) -> TestStoreOf<RootFeature> {
        let campaign = Campaign.fixture(id: "C1", name: "四月韓國團", openDate: TestEnvironment.fixedNow)
        var initial = RootFeatureTestSupport.makeIsolatedRootState {
            CampaignIntegrationTestSupport.makeRootState(campaigns: [campaign], orders: [])
        }
        RootFeatureTestSupport.placeTabStores(in: &initial)
        return TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.campaignDetailStoreFactory = details.factory
        }
    }

    /// 接收跳轉後的導覽要求，核對堆疊只有「四月韓國團」的詳情
    ///
    /// - Parameters:
    ///   - store: 已切到開團分頁的根 `store`
    ///   - details: 建立詳情替身的工廠
    func assertCampaignDeepLink(
        _ store: TestStoreOf<RootFeature>,
        details: MockCampaignDetailStoreFactory
    ) async {
        await store.receive(\.campaigns.navigationRequested, .campaignDetail(campaignID: "C1")) {
            let handle = try #require(details.handles.first)
            $0.campaigns.path[id: 0] = .detail(CampaignFeature.DetailElement.State(handle: handle))
        }
        await store.finish()
        #expect(details.requests.map(\.campaignID) == ["C1"])
        #expect(store.state.selectedTab == .campaigns)
    }
}
