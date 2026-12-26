//
//  RootFeatureTabStoresTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 `TestStore` 驗證總覽、開團與分析的共用 Store 何時建立與關閉，以及總覽與分析的輸出如何送達根層
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged),
    .dependencies(LateWriteFailureClient.reportNoFailures)
)
struct RootFeatureTabStoresTests {

    // MARK: - Properties

    /// 記下總覽頁 Store 建立與關閉次數的工廠
    private let dashboardFactory = MockDashboardStoreFactory()

    /// 記下開團清單 Store 建立與關閉次數的工廠
    private let campaignFactory = MockCampaignStoreFactory()

    /// 記下分析頁 Store 建立與關閉次數的工廠
    private let insightsFactory = MockInsightsStoreFactory()

    /// 驗證開團清單在其他分頁時要呈現的通知不算呈現中，切到開團分頁才算，否則寫入失敗通知會一直等它關閉
    @Test
    func selectedTabSharedStores_開團通知等待中_只有開團分頁算呈現中() {
        // Given
        var state = RootFeatureTestSupport.makeIsolatedRootState()
        state.campaigns.list = CampaignFeature.ListElement.State(
            handle: MockCampaignStoreFactory().makeHandle(
                showing: .makeSample(deletionCandidateName: "四月韓國團")
            )
        )
        state.selectedTab = .orders

        // When
        let onOrders = state.selectedTabSharedStores.isPresentingModal
        state.selectedTab = .campaigns
        let onCampaigns = state.selectedTabSharedStores.isPresentingModal

        // Then
        #expect(!onOrders)
        #expect(onCampaigns)
        #expect(state.sharedStores.entries.count == 1)
    }

    // spectra-scenario: shared-presentation-store / The gate is not ready yet
    /// 驗證關卡還沒有就緒時，建立根狀態、畫面出現與換成另一個還不能出現主內容的關卡都不建立 Store
    @Test("關卡就緒之前不建立常駐分頁的 Store")
    func gateChanged_還沒有就緒_不建立Store() async {
        // Given
        let block = LaunchBlock(reason: .stateFileUnavailable)
        let store = makeStore(launchGate: .checking)

        // When
        await store.send(.view(.task))
        await store.send(.launch(.gateChanged(.preparing))) {
            $0.launch.updateGate(to: .preparing)
        }
        await store.send(.launch(.gateChanged(.blocked(block)))) {
            $0.launch.updateGate(to: .blocked(block))
            $0.launch.block = LaunchBlockFeature.State(block: block)
        }

        // Then
        await store.finish()
        #expect(store.state.sharedStores.entries.isEmpty)
        #expect(dashboardFactory.handles.isEmpty)
        #expect(campaignFactory.handles.isEmpty)
        #expect(insightsFactory.handles.isEmpty)
    }

    // spectra-scenario: shared-presentation-store / The gate becomes ready twice
    /// 驗證關卡變成就緒時總覽、開團與分析各建立一個 Store，再收到一次就緒時沿用同一個而且沒有關閉
    @Test("關卡重複就緒時常駐分頁的 Store 各只建立一次")
    func gateChanged_重複就緒_三個Store各建立一次() async {
        // Given
        let store = makeStore(launchGate: .checking)

        // When
        await store.send(.launch(.gateChanged(.ready))) {
            $0.launch.updateGate(to: .ready)
            $0.launch.isObservingLedgerChanges = true
            try placeCreatedStores(in: &$0)
        }
        await store.send(.launch(.gateChanged(.ready)))

        // Then
        await store.finish()
        #expect(dashboardFactory.closeCounts == [0])
        #expect(campaignFactory.closeCounts == [0])
        #expect(insightsFactory.closeCounts == [0])
    }

    /// 驗證根狀態宣告的每個常駐元素都列入要關閉的 Store，漏列的元素移除後不會關閉
    @Test("根狀態宣告的常駐元素都列入要關閉的 Store")
    func sharedStores_常駐元素都已放入_全部列出() {
        // Given
        let state = makeStore(launchGate: .ready, hasTabStores: true).state

        // When
        let declaredElements = countSharedElements(in: state)

        // Then
        #expect(declaredElements > 0)
        #expect(state.sharedStores.entries.count == declaredElements)
    }

    /// 驗證關卡離開就緒時移除三個元素，三個 Store 各關閉一次，之後再就緒時各建立一個新的 Store
    @Test("關卡離開就緒時常駐分頁的 Store 各關閉一次")
    func gateChanged_離開就緒再回來_關閉舊的並建立新的Store() async {
        // Given
        let store = makeStore(launchGate: .ready, hasTabStores: true)

        // When
        await leaveReady(store)
        await store.finish()
        let closeCounts = [
            dashboardFactory.closeCounts,
            campaignFactory.closeCounts,
            insightsFactory.closeCounts,
        ]
        await store.send(.launch(.gateChanged(.ready))) {
            $0.launch.updateGate(to: .ready)
            $0.launch.isObservingLedgerChanges = true
            try placeCreatedStores(in: &$0)
        }

        // Then
        await store.finish()
        #expect(closeCounts == [[1], [1], [1]])
        #expect(dashboardFactory.closeCounts == [1, 0])
        #expect(campaignFactory.closeCounts == [1, 0])
        #expect(insightsFactory.closeCounts == [1, 0])
    }

    /// 驗證一開始就是就緒時，根畫面出現後總覽、開團與分析各建立一個 Store
    @Test("一開始就是就緒時由根畫面出現建立常駐分頁的 Store")
    func task_一開始就是就緒_三個Store各建立一次() async {
        // Given
        let currencyRelease = AsyncStream<Void>.makeStream()
        let store = makeStore(launchGate: .ready, currencyRelease: currencyRelease.stream)

        // When
        await store.send(.view(.task)) {
            try placeCreatedStores(in: &$0)
        }

        // Then
        await RootFeatureTestSupport.receiveLaunchLoadRequests(in: store)
        currencyRelease.continuation.finish()
        await store.receive(\.launch.currencyCodesResponse.success, [])
        await store.finish()
        #expect(dashboardFactory.closeCounts == [0])
        #expect(campaignFactory.closeCounts == [0])
        #expect(insightsFactory.closeCounts == [0])
    }

    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    /// 驗證總覽前往全部訂單的輸出，經 `.delegate` 與移除元素時補送都成為同一個根層事件，並切到訂單分頁
    ///
    /// - Parameter path: 輸出送達根層的路徑
    @Test("總覽的導覽輸出經兩條路徑得到同一個根層事件", arguments: DeliveryPath.allCases)
    func dashboard_前往全部訂單_兩條路徑得到同一個根層事件(path: DeliveryPath) async {
        // Given
        let store = makeStore(launchGate: .ready, hasTabStores: true)

        // When
        await deliver(DashboardViewOutput.navigate(.allOrders), by: path, in: store)

        // Then
        await store.receive(\.dashboardOutput, .navigate(.allOrders)) {
            $0.selectedTab = .orders
        }
        await store.finish()
        #expect(dashboardFactory.closeCounts == [path.expectedCloseCount])
    }

    /// 驗證總覽要求重新整理的輸出，經 `.delegate` 與移除元素時補送都成為同一個根層事件，並要求載入開團、主檔與訂單
    ///
    /// - Parameter path: 輸出送達根層的路徑
    @Test("總覽的重新整理輸出經兩條路徑得到同一個根層事件", arguments: DeliveryPath.allCases)
    func dashboard_重新整理_兩條路徑得到同一個根層事件(path: DeliveryPath) async {
        // Given
        let store = makeStore(launchGate: .ready, hasTabStores: true)

        // When
        await deliver(DashboardViewOutput.refreshRequested, by: path, in: store)

        // Then
        await store.receive(\.dashboardOutput, .refreshRequested)
        await receiveLoadRequests(in: store)
        await store.finish()
        #expect(dashboardFactory.closeCounts == [path.expectedCloseCount])
    }

    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    /// 驗證分析前往全部訂單的輸出，經 `.delegate` 與移除元素時補送都成為同一個根層事件，並切到訂單分頁
    ///
    /// - Parameter path: 輸出送達根層的路徑
    @Test("分析的導覽輸出經兩條路徑得到同一個根層事件", arguments: DeliveryPath.allCases)
    func insights_前往全部訂單_兩條路徑得到同一個根層事件(path: DeliveryPath) async {
        // Given
        let store = makeStore(launchGate: .ready, hasTabStores: true)

        // When
        await deliver(InsightsViewOutput.navigate(.allOrders), by: path, in: store)

        // Then
        await store.receive(\.insightsOutput, .navigate(.allOrders)) {
            $0.selectedTab = .orders
        }
        await store.finish()
        #expect(insightsFactory.closeCounts == [path.expectedCloseCount])
    }

    /// 驗證分析要求重新整理的輸出，經 `.delegate` 與移除元素時補送都成為同一個根層事件，並要求載入開團、主檔與訂單
    ///
    /// - Parameter path: 輸出送達根層的路徑
    @Test("分析的重新整理輸出經兩條路徑得到同一個根層事件", arguments: DeliveryPath.allCases)
    func insights_重新整理_兩條路徑得到同一個根層事件(path: DeliveryPath) async {
        // Given
        let store = makeStore(launchGate: .ready, hasTabStores: true)

        // When
        await deliver(InsightsViewOutput.refreshRequested, by: path, in: store)

        // Then
        await store.receive(\.insightsOutput, .refreshRequested)
        await receiveLoadRequests(in: store)
        await store.finish()
        #expect(insightsFactory.closeCounts == [path.expectedCloseCount])
    }
}

// MARK: - Nested Types

extension RootFeatureTabStoresTests {

    /// 輸出送達根層的路徑
    enum DeliveryPath: String, CaseIterable, CustomTestStringConvertible {

        /// 畫面還在時由元素送出 `.delegate`
        case delegate = "經 delegate 送出"

        /// 元素移除後，關閉 Store 之前補送
        case removal = "移除元素時補送"
    }
}

// MARK: - Computed Properties

extension RootFeatureTabStoresTests.DeliveryPath {

    /// 顯示在測試結果裡的情境名稱
    var testDescription: String {
        rawValue
    }

    /// 送達之後 Store 應該關閉幾次
    var expectedCloseCount: Int {
        switch self {
        case .delegate:
            0

        case .removal:
            1
        }
    }
}

// MARK: - Private Method

private extension RootFeatureTabStoresTests {

    /// 逐層走訪狀態的值，計算放在裡面的 Store 元素
    ///
    /// - Parameter value: 要走訪的狀態；不進入參考型別
    /// - Returns: 元素的個數
    func countSharedElements(in value: Any) -> Int {
        let typeName = String(reflecting: type(of: value))
        guard !typeName.hasPrefix("BuyLedger.SharedStoreElementFeature<") else {
            return 1
        }
        let mirror = Mirror(reflecting: value)
        guard mirror.displayStyle != .class else {
            return 0
        }
        return mirror.children.reduce(0) { $0 + countSharedElements(in: $1.value) }
    }

    /// 建立主檔、訂單與開團都已載入的根功能測試 `store`，常駐分頁的 Store 由替身工廠建立
    ///
    /// - Parameters:
    ///   - launchGate: 一開始的關卡
    ///   - hasTabStores: 是否已經放入總覽、開團清單與分析的元素，預設沒有
    ///   - currencyRelease: 幣別刷新等待的閘門；沒有傳入時刷新不會執行到
    /// - Returns: 使用獨立記憶體儲存的測試 `store`
    func makeStore(
        launchGate: MigrationStatus.LaunchGate,
        hasTabStores: Bool = false,
        currencyRelease: AsyncStream<Void>? = nil
    ) -> TestStoreOf<RootFeature> {
        var initial = RootFeatureTestSupport.makeIsolatedRootState {
            RootFeature.State(launchGate: launchGate)
        }
        initial.more.catalog.hasLoaded = true
        initial.orders.load.$hasLoaded.withLock {
            $0 = true
        }
        initial.campaignLoad.hasLoaded = true
        if hasTabStores {
            initial.dashboard = RootFeature.DashboardElement.State(
                handle: dashboardFactory.makeHandle()
            )
            initial.campaigns.list = CampaignFeature.ListElement.State(
                handle: campaignFactory.makeHandle()
            )
            initial.insights = RootFeature.InsightsElement.State(
                handle: insightsFactory.makeHandle()
            )
        }
        return TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.dashboardStoreFactory = dashboardFactory.factory
            $0.campaignStoreFactory = campaignFactory.factory
            $0.insightsStoreFactory = insightsFactory.factory
            guard let currencyRelease else {
                return
            }
            $0.currencyMetadataService.refreshIfStale = { _ in
                var iterator = currencyRelease.makeAsyncIterator()
                _ = await iterator.next()
                return false
            }
            $0.currencyMetadataService.fetchCodes = {
                []
            }
            $0.migrationService.send = { _ in }
            $0.significantTimeChangeService.changes = {
                AsyncStream {
                    $0.finish()
                }
            }
        }
    }

    /// 把工廠最後建立的三個 handle 放進預期狀態
    ///
    /// - Parameter state: 預期狀態
    /// - Throws: 任一個工廠沒有建立 handle 時由 `#require` 丟出
    func placeCreatedStores(in state: inout RootFeature.State) throws {
        let dashboardHandle = try #require(dashboardFactory.handles.last)
        let campaignsHandle = try #require(campaignFactory.handles.last)
        let insightsHandle = try #require(insightsFactory.handles.last)
        state.dashboard = RootFeature.DashboardElement.State(handle: dashboardHandle)
        state.campaigns.list = CampaignFeature.ListElement.State(handle: campaignsHandle)
        state.insights = RootFeature.InsightsElement.State(handle: insightsHandle)
    }

    /// 讓關卡離開就緒，三個元素在同一次更新移除
    ///
    /// - Parameter store: 已放入三個元素的測試 `store`
    func leaveReady(_ store: TestStoreOf<RootFeature>) async {
        await store.send(.launch(.gateChanged(.preparing))) {
            $0.launch.updateGate(to: .preparing)
            $0.dashboard = nil
            $0.campaigns.list = nil
            $0.insights = nil
        }
    }

    /// 以指定路徑送出一個總覽頁的輸出
    ///
    /// - Parameters:
    ///   - output: 要送達根層的輸出
    ///   - path: 送達的路徑
    ///   - store: 已放入三個元素的測試 `store`
    func deliver(
        _ output: DashboardViewOutput,
        by path: DeliveryPath,
        in store: TestStoreOf<RootFeature>
    ) async {
        switch path {
        case .delegate:
            await store.send(.dashboard(.delegate(output)))

        case .removal:
            dashboardFactory.pendingOutputs = [output]
            await leaveReady(store)
        }
    }

    /// 以指定路徑送出一個分析頁的輸出
    ///
    /// - Parameters:
    ///   - output: 要送達根層的輸出
    ///   - path: 送達的路徑
    ///   - store: 已放入三個元素的測試 `store`
    func deliver(
        _ output: InsightsViewOutput,
        by path: DeliveryPath,
        in store: TestStoreOf<RootFeature>
    ) async {
        switch path {
        case .delegate:
            await store.send(.insights(.delegate(output)))

        case .removal:
            insightsFactory.pendingOutputs = [output]
            await leaveReady(store)
        }
    }

    /// 依序接收開團、主檔與訂單的載入請求；三者都已載入，不再讀取資料
    ///
    /// - Parameter store: 已處理重新整理輸出的測試 `store`
    func receiveLoadRequests(in store: TestStoreOf<RootFeature>) async {
        await store.receive(\.campaignLoad.loadRequested)
        await store.receive(\.more.catalogLoadRequested)
        await store.receive(\.more.catalog.loadRequested)
        await store.receive(\.more.catalog.delegate.loadFinished)
        await store.receive(\.more.delegate.catalogLoadFinished)
        await store.receive(\.orders.rootRequest.load)
        await store.receive(\.orders.load.loadRequested)
    }
}
