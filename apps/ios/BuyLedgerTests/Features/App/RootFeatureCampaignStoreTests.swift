//
//  RootFeatureCampaignStoreTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 `TestStore` 驗證開團清單、詳情與表單的共用 Store 何時關閉，以及輸出如何送達根層
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged),
    .dependencies(LateWriteFailureClient.reportNoFailures)
)
struct RootFeatureCampaignStoreTests {

    // MARK: - Properties

    /// 記下清單 Store 建立與關閉次數的工廠
    private let lists = MockCampaignStoreFactory()

    /// 記下詳情 Store 建立與關閉次數的工廠
    private let details = MockCampaignDetailStoreFactory()

    /// 記下表單 Store 建立與關閉次數的工廠
    private let forms = MockCampaignEditFormStoreFactory()

    /// 建立總覽頁固定替身的工廠，關卡改變時和開團清單一起建立與移除
    private let dashboards = MockDashboardStoreFactory()

    /// 建立分析頁固定替身的工廠，關卡改變時和開團清單一起建立與移除
    private let insights = MockInsightsStoreFactory()

    /// 驗證關卡離開就緒時清單、詳情與表單的 Store 各關閉一次，之後再就緒時只建立常駐分頁的 Store，不還原詳情與表單
    @Test("關卡離開就緒時清單、詳情與表單的 Store 各關閉一次")
    func gateChanged_離開就緒再回來_關閉全部並建立新的清單() async {
        // Given
        let store = makeStore()

        // When
        await leaveReady(store)
        await store.finish()
        let closeCounts = [lists.closeCounts, details.closeCounts, forms.closeCounts]
        await store.send(.launch(.gateChanged(.ready))) {
            $0.launch.updateGate(to: .ready)
            $0.launch.isObservingLedgerChanges = true
            try placeCreatedTabStores(in: &$0)
        }

        // Then
        await store.finish()
        #expect(closeCounts == [[1], [1], [1]])
        #expect(lists.closeCounts == [1, 0])
        #expect(store.state.sharedStores.entries.count == 3)
    }

    /// 驗證前往另一個開團時關閉前一個詳情的 Store，返回清單時關閉目前的詳情，清單與表單都不關閉
    @Test("離開詳情時只關閉該詳情的 Store")
    func campaigns_換詳情與返回清單_只關閉離開的詳情() async {
        // Given
        let store = makeStore()

        // When
        await store.send(
            .campaigns(.navigationRequested(.campaignDetail(campaignID: "C2")))
        ) {
            let handle = try #require(details.handles.last)
            $0.campaigns.path.removeAll()
            $0.campaigns.path[id: 1] = .detail(CampaignFeature.DetailElement.State(handle: handle))
        }
        let closeCountsAfterSwitching = details.closeCounts
        await store.send(.campaigns(.view(.detailClosed))) {
            $0.campaigns.path.removeAll()
        }

        // Then
        await store.finish()
        #expect(closeCountsAfterSwitching == [1, 0])
        #expect(details.closeCounts == [1, 1])
        #expect(lists.closeCounts == [0])
        #expect(forms.closeCounts == [0])
    }

    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    /// 驗證清單與詳情刪除開團的輸出，經 `.delegate` 與移除元素時補送都成為同一個事件，並要求訂單清除歸屬
    ///
    /// - Parameters:
    ///   - element: 送出輸出的元素
    ///   - path: 輸出送達根層的路徑
    @Test(
        "刪除開團的輸出經兩條路徑得到同一個事件",
        arguments: DeletingElement.allCases,
        DeliveryPath.allCases
    )
    func campaigns_刪除開團_兩條路徑得到同一個事件(
        element: DeletingElement,
        path: DeliveryPath
    ) async {
        // Given
        let cascade = OrdersCascadeRequest.campaignDeleted("四月韓國團")
        let store = makeStore()

        // When
        switch (path, element) {
        case (.delegate, .list):
            await store.send(
                .campaigns(.list(.delegate(.campaignDeleted(name: "四月韓國團"))))
            )

        case (.delegate, .detail):
            await store.send(
                .campaigns(
                    .path(
                        .element(
                            id: 0,
                            action: .detail(.delegate(.campaignDeleted(name: "四月韓國團")))
                        )
                    )
                )
            )

        case (.removal, .list):
            lists.pendingOutputs = [.campaignDeleted(name: "四月韓國團")]
            await leaveReady(store)

        case (.removal, .detail):
            details.pendingOutputs = [.campaignDeleted(name: "四月韓國團")]
            await leaveReady(store)
        }

        // Then
        await store.receive(\.campaigns.delegate.campaignDeleted, "四月韓國團")
        await store.receive(\.orders.rootRequest.cascade, cascade)
        await store.receive(\.orders.writes.cascadeRequested, cascade)
        await store.finish()
        #expect(lists.closeCounts == [path.expectedCloseCount])
        #expect(details.closeCounts == [path.expectedCloseCount])
    }

    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    /// 驗證表單改名的輸出，經 `.delegate` 與移除元素時補送都成為同一個事件，並要求訂單換成新名稱
    ///
    /// - Parameter path: 輸出送達根層的路徑
    @Test("表單改名的輸出經兩條路徑得到同一個事件", arguments: DeliveryPath.allCases)
    func campaigns_表單改名_兩條路徑得到同一個事件(path: DeliveryPath) async {
        // Given
        let output = CampaignEditFormViewOutput.campaignRenamed(
            previousName: "三月日本團",
            name: "四月韓國團"
        )
        let cascade = OrdersCascadeRequest.campaignRenamed(from: "三月日本團", to: "四月韓國團")
        let store = makeStore()

        // When
        switch path {
        case .delegate:
            await store.send(.campaigns(.presentation(.form(.delegate(output)))))

        case .removal:
            forms.pendingOutputs = [output]
            await leaveReady(store)
        }

        // Then
        await store.receive(\.campaigns.presentation.delegate.campaignRenamed)
        await store.receive(\.campaigns.delegate.campaignRenamed)
        await store.receive(\.orders.rootRequest.cascade, cascade)
        await store.receive(\.orders.writes.cascadeRequested, cascade)
        await store.finish()
        #expect(forms.closeCounts == [path.expectedCloseCount])
    }
}

// MARK: - Nested Types

extension RootFeatureCampaignStoreTests {

    /// 會送出刪除輸出的元素
    enum DeletingElement: String, CaseIterable, CustomTestStringConvertible {

        /// 開團清單
        case list = "清單"

        /// 開團詳情
        case detail = "詳情"
    }

    /// 輸出送達根層的路徑
    enum DeliveryPath: String, CaseIterable, CustomTestStringConvertible {

        /// 畫面還在時由元素送出 `.delegate`
        case delegate = "經 delegate 送出"

        /// 元素移除後，關閉 Store 之前補送
        case removal = "移除元素時補送"
    }
}

// MARK: - Computed Properties

extension RootFeatureCampaignStoreTests.DeletingElement {

    /// 顯示在測試結果裡的情境名稱
    var testDescription: String {
        rawValue
    }
}

extension RootFeatureCampaignStoreTests.DeliveryPath {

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

private extension RootFeatureCampaignStoreTests {

    /// 建立已放入清單、詳情、表單與其他常駐分頁元素的根功能測試 `store`，Store 由替身工廠建立
    ///
    /// - Returns: 使用獨立記憶體儲存而且關卡就緒的測試 `store`
    func makeStore() -> TestStoreOf<RootFeature> {
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.dashboard = RootFeature.DashboardElement.State(handle: dashboards.makeHandle())
        initial.campaigns.list = CampaignFeature.ListElement.State(handle: lists.makeHandle())
        initial.campaigns.showDetail(details.makeHandle(campaignID: "C1"))
        initial.campaigns.presentation.presentForm(forms.makeHandle())
        initial.insights = RootFeature.InsightsElement.State(handle: insights.makeHandle())
        return TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.dashboardStoreFactory = dashboards.factory
            $0.campaignStoreFactory = lists.factory
            $0.campaignDetailStoreFactory = details.factory
            $0.insightsStoreFactory = insights.factory
        }
    }

    /// 把三個常駐分頁的工廠最後建立的 handle 放進預期狀態
    ///
    /// - Parameter state: 預期狀態
    /// - Throws: 任一個工廠沒有建立 handle 時由 `#require` 丟出
    func placeCreatedTabStores(in state: inout RootFeature.State) throws {
        let dashboardHandle = try #require(dashboards.handles.last)
        let listHandle = try #require(lists.handles.last)
        let insightsHandle = try #require(insights.handles.last)
        state.dashboard = RootFeature.DashboardElement.State(handle: dashboardHandle)
        state.campaigns.list = CampaignFeature.ListElement.State(handle: listHandle)
        state.insights = RootFeature.InsightsElement.State(handle: insightsHandle)
    }

    /// 讓關卡離開就緒，所有元素在同一次更新移除
    ///
    /// - Parameter store: 已放入所有元素的測試 `store`
    func leaveReady(_ store: TestStoreOf<RootFeature>) async {
        await store.send(.launch(.gateChanged(.preparing))) {
            $0.launch.updateGate(to: .preparing)
            $0.dashboard = nil
            $0.campaigns.list = nil
            $0.campaigns.path.removeAll()
            $0.campaigns.presentation.form = nil
            $0.insights = nil
        }
    }
}
