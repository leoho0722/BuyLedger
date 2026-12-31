//
//  OrdersCoordinatorSheetTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `OrdersCoordinator` 呈現佇列與 sheet 關閉順序的單元測試
@MainActor
@Suite(.timeLimit(.hangLimit))
struct OrdersCoordinatorSheetTests {

    /// 資料可以使用的訂單分頁
    private let environment = OrdersCoordinatorTestEnvironment()

    /// 驗證沒有其他 sheet 時立即呈現表單，Store 收到同樣的開啟方式
    @Test("沒有其他 sheet 時立即呈現表單")
    func present_表單_立即呈現() {
        // Given
        let seed = environment.editing(environment.firstOrderID)

        // When
        coordinator.present(.edit(seed))

        // Then
        #expect(environment.stores.orderEdit.requests == [seed])
        #expect(coordinator.sheet?.id == environment.stores.orderEdit.stores.first?.handle.id)
        #expect(coordinator.isPresentingModal)
    }

    /// 驗證沒有其他 sheet 時立即呈現合併流程，Store 收到主訂單的編號
    @Test("沒有其他 sheet 時立即呈現合併流程")
    func present_合併流程_立即呈現() {
        // When
        coordinator.present(.merge(primaryID: environment.firstOrderID))

        // Then
        #expect(environment.stores.orderMerge.requests == [environment.firstOrderID])
        #expect(coordinator.sheet?.id == environment.stores.orderMerge.stores.first?.handle.id)
    }

    /// 驗證已經有 sheet 時不開第二張，也不留到之後
    @Test("已經有 sheet 時不開第二張")
    func present_已經有sheet_不開第二張() {
        // Given
        coordinator.present(.edit(environment.newOrder))

        // When
        coordinator.present(.merge(primaryID: environment.firstOrderID))

        // Then
        #expect(coordinator.queuedRequest == nil)
        #expect(environment.stores.orderMerge.requests.isEmpty)
        #expect(environment.stores.orderEdit.closeCounts == [0])
    }

    /// 驗證篩選面板開著時不開 sheet
    @Test("篩選面板開著時不開其他 sheet")
    func present_篩選面板開著_不開sheet() {
        // Given
        environment.listStore.viewStateOnIntent = .makeSample(
            filterSheet: OrderFilterPreviewFixtures().makeSheet()
        )
        coordinator.sendToList(OrderListIntent.FilterSheetTapped.shared)

        // When
        coordinator.present(.edit(environment.newOrder))

        // Then
        #expect(coordinator.sheet == nil)
        #expect(environment.stores.orderEdit.requests.isEmpty)
    }

    /// 驗證資料不能使用時不呈現
    @Test("資料不能使用時不呈現 sheet")
    func present_沒有清單_不呈現() {
        // Given
        coordinator.close()

        // When
        coordinator.present(.edit(environment.newOrder))

        // Then
        #expect(coordinator.sheet == nil)
        #expect(coordinator.queuedRequest == nil)
        #expect(environment.stores.orderEdit.requests.isEmpty)
    }

    /// 驗證前一張的關閉動畫結束之後才呈現下一張，期間只留最後一個要求
    @Test("關閉動畫期間的要求等動畫結束才呈現，只留最後一個")
    func present_前一張還在關閉_等關閉後呈現最後一個() throws {
        // Given
        coordinator.present(.merge(primaryID: environment.firstOrderID))
        let handle = try #require(environment.stores.orderMerge.stores.first).handle
        coordinator.receive(.merge(.closeRequested, from: handle.id))

        // When
        coordinator.present(.edit(environment.newOrder))
        coordinator.present(.edit(environment.editing(environment.firstOrderID)))
        let isWaiting = coordinator.sheet == nil && environment.stores.orderEdit.requests.isEmpty
        coordinator.sheetDidDismiss()

        // Then
        #expect(isWaiting)
        #expect(coordinator.sheet != nil)
        #expect(coordinator.queuedRequest == nil)
        #expect(
            environment.stores.orderEdit.requests == [environment.editing(environment.firstOrderID)]
        )
    }

    /// 驗證篩選面板的關閉動畫結束之後才呈現等待中的 sheet
    @Test("篩選面板關閉動畫結束後才呈現等待中的 sheet")
    func listSheetDidDismiss_有等待中的sheet_呈現它() {
        // Given
        environment.listStore.viewStateOnIntent = .makeSample(
            filterSheet: OrderFilterPreviewFixtures().makeSheet()
        )
        coordinator.sendToList(OrderListIntent.FilterSheetTapped.shared)
        environment.listStore.viewStateOnIntent = .sample
        coordinator.sendToList(OrderListIntent.RetryRequested.shared)

        // When
        coordinator.present(.edit(environment.newOrder))
        let isWaiting = coordinator.sheet == nil
        coordinator.listSheetDidDismiss()

        // Then
        #expect(isWaiting)
        #expect(environment.stores.orderEdit.requests == [environment.newOrder])
        #expect(coordinator.sheet != nil)
    }

    /// 驗證離開訂單分頁時放棄還沒呈現的要求，回來之後不會突然出現
    @Test("離開訂單分頁時放棄還沒呈現的 sheet")
    func tabDeselected_有等待中的sheet_放棄() throws {
        // Given
        coordinator.present(.edit(environment.newOrder))
        let handle = try #require(environment.stores.orderEdit.stores.first).handle
        coordinator.receive(.edit(.closeRequested, from: handle.id))
        coordinator.present(.merge(primaryID: environment.firstOrderID))

        // When
        coordinator.tabDeselected()
        coordinator.screenAppeared()

        // Then
        #expect(coordinator.sheet == nil)
        #expect(environment.stores.orderMerge.requests.isEmpty)
    }

    /// 驗證表單的關閉動畫途中離開分頁時，不再佔用畫面，其他分頁才能顯示通知
    @Test("表單關閉動畫途中離開分頁時不再佔用畫面")
    func tabDeselected_表單關閉動畫途中_不再佔用畫面() throws {
        // Given
        coordinator.present(.edit(environment.newOrder))
        let handle = try #require(environment.stores.orderEdit.stores.first).handle
        coordinator.receive(.edit(.closeRequested, from: handle.id))
        let wasPresenting = coordinator.isPresentingModal

        // When
        coordinator.tabDeselected()

        // Then
        #expect(wasPresenting)
        #expect(!coordinator.isPresentingModal)
    }

    /// 驗證篩選面板的關閉動畫途中離開分頁時，不再佔用畫面
    @Test("篩選面板關閉動畫途中離開分頁時不再佔用畫面")
    func tabDeselected_篩選面板關閉動畫途中_不再佔用畫面() {
        // Given
        environment.listStore.viewStateOnIntent = .makeSample(
            filterSheet: OrderFilterPreviewFixtures().makeSheet()
        )
        coordinator.sendToList(OrderListIntent.FilterSheetTapped.shared)
        environment.listStore.viewStateOnIntent = .sample
        coordinator.sendToList(OrderListIntent.RetryRequested.shared)
        let wasPresenting = coordinator.isPresentingModal

        // When
        coordinator.tabDeselected()

        // Then
        #expect(wasPresenting)
        #expect(!coordinator.isPresentingModal)
    }

    /// 驗證離開畫面而沒收到關閉動畫結束時，回來之後仍能呈現
    @Test("沒收到關閉動畫結束時，回到畫面後補上")
    func screenAppeared_沒收到關閉動畫結束_補上並呈現() throws {
        // Given
        coordinator.present(.edit(environment.newOrder))
        let handle = try #require(environment.stores.orderEdit.stores.first).handle
        coordinator.receive(.edit(.closeRequested, from: handle.id))
        coordinator.present(.merge(primaryID: environment.firstOrderID))

        // When
        coordinator.screenAppeared()

        // Then
        #expect(!coordinator.isSheetClosing)
        #expect(coordinator.sheet?.id == environment.stores.orderMerge.stores.first?.handle.id)
    }

    /// 驗證往下滑關閉表單時請 Store 關閉，並在同一次操作內移除與關閉一次
    @Test("往下滑關閉表單時請 Store 關閉並移除")
    func dismissSheet_表單可以關閉_移除並關閉一次() throws {
        // Given
        coordinator.present(.edit(environment.newOrder))
        let store = try #require(environment.stores.orderEdit.stores.first)
        store.outputsOnIntent = [.closeRequested]

        // When
        coordinator.dismissSheet()

        // Then
        #expect(store.hasReceived([OrderEditIntent.CancelTapped.shared]))
        #expect(coordinator.sheet == nil)
        #expect(coordinator.isSheetClosing)
        #expect(store.closeCount == 1)
    }

    /// 驗證 Store 沒有要求關閉時留著表單，例如有還沒儲存的修改或正在儲存
    @Test("Store 沒有要求關閉時留著表單")
    func dismissSheet_表單不要關閉_留著表單() throws {
        // Given
        coordinator.present(.edit(environment.newOrder))
        let store = try #require(environment.stores.orderEdit.stores.first)

        // When
        coordinator.dismissSheet()

        // Then
        #expect(coordinator.sheet?.id == store.handle.id)
        #expect(!coordinator.isSheetClosing)
        #expect(store.closeCount == 0)
    }

    /// 驗證往下滑關閉合併流程時請 Store 關閉
    @Test("往下滑關閉合併流程時請 Store 關閉並移除")
    func dismissSheet_合併流程_移除並關閉一次() throws {
        // Given
        coordinator.present(.merge(primaryID: environment.firstOrderID))
        let store = try #require(environment.stores.orderMerge.stores.first)
        store.outputsOnIntent = [.closeRequested]

        // When
        coordinator.dismissSheet()

        // Then
        #expect(store.hasReceived([OrderMergeIntent.CancelTapped.shared]))
        #expect(coordinator.sheet == nil)
        #expect(store.closeCount == 1)
    }

    /// 驗證新增與儲存之後關閉表單，不自動開啟詳情
    ///
    /// - Parameter output: 表單完成時的輸出
    @Test(
        "新增或儲存之後關閉表單，不自動開啟詳情",
        arguments: [OrderEditViewOutput.orderCreated(orderID: "A1"), .orderUpdated(orderID: "A1")]
    )
    func receive_表單完成_關閉表單且不開啟詳情(output: OrderEditViewOutput) throws {
        // Given
        coordinator.present(.edit(environment.newOrder))
        let store = try #require(environment.stores.orderEdit.stores.first)

        // When
        coordinator.receive(.edit(output, from: store.handle.id))

        // Then
        #expect(coordinator.sheet == nil)
        #expect(coordinator.path.isEmpty)
        #expect(store.closeCount == 1)
    }

    /// 驗證開著詳情時新增或儲存，關閉表單後仍停在原本的詳情，不改選剛存檔的訂單
    ///
    /// - Parameter output: 表單完成時的輸出
    @Test(
        "開著詳情時新增或儲存，仍停在原本的詳情",
        arguments: [OrderEditViewOutput.orderCreated(orderID: "A1"), .orderUpdated(orderID: "A1")]
    )
    func receive_開著詳情時表單完成_保留原本的詳情(output: OrderEditViewOutput) throws {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        let path = coordinator.path
        coordinator.present(.edit(environment.newOrder))
        let store = try #require(environment.stores.orderEdit.stores.first)

        // When
        coordinator.receive(.edit(output, from: store.handle.id))

        // Then
        #expect(coordinator.sheet == nil)
        #expect(coordinator.path == path)
        #expect(coordinator.selectedOrderID == environment.firstOrderID)
        #expect(environment.stores.orderDetail.closeCounts == [0])
    }

    /// 驗證已經換成另一張表單後，舊表單晚到的關閉要求不影響新的
    @Test("舊表單晚到的關閉要求不影響目前的表單")
    func receive_舊表單晚到的關閉要求_不影響目前的表單() throws {
        // Given
        coordinator.present(.edit(environment.newOrder))
        let previous = try #require(environment.stores.orderEdit.stores.first).handle
        coordinator.receive(.edit(.closeRequested, from: previous.id))
        coordinator.sheetDidDismiss()
        coordinator.present(.edit(environment.editing(environment.firstOrderID)))

        // When
        coordinator.receive(.edit(.closeRequested, from: previous.id))

        // Then
        #expect(coordinator.sheet?.id == environment.stores.orderEdit.stores.last?.handle.id)
        #expect(environment.stores.orderEdit.closeCounts == [1, 0])
    }

    /// 驗證刪除訂單時關閉正在編輯它的表單，其他訂單的表單留著
    @Test("刪除訂單時只關閉正在編輯它的表單")
    func receive_訂單移除_只關閉編輯它的表單() {
        // Given
        coordinator.present(.edit(environment.editing(environment.firstOrderID)))

        // When
        coordinator.receive(.list(.orderRemoved(orderID: environment.secondOrderID)))
        let closeCountsAfterOther = environment.stores.orderEdit.closeCounts
        coordinator.receive(.list(.orderRemoved(orderID: environment.firstOrderID)))

        // Then
        #expect(closeCountsAfterOther == [0])
        #expect(environment.stores.orderEdit.closeCounts == [1])
        #expect(coordinator.sheet == nil)
    }

    /// 驗證選好要合併的訂單後，候選的關閉動畫結束才呈現確認表單
    @Test("選好合併的訂單後，候選關閉動畫結束才呈現確認表單")
    func receive_選好合併的訂單_候選關閉後才呈現確認表單() throws {
        // Given
        coordinator.present(.merge(primaryID: environment.firstOrderID))
        let store = try #require(environment.stores.orderMerge.stores.first)
        let seed = environment.confirmingMerge()

        // When
        coordinator.receive(.merge(.sourcesSelected(seed: seed), from: store.handle.id))
        let isWaiting = coordinator.sheet == nil && environment.stores.orderEdit.requests.isEmpty
        coordinator.sheetDidDismiss()

        // Then
        #expect(isWaiting)
        #expect(store.closeCount == 1)
        #expect(environment.stores.orderEdit.requests == [seed])
        #expect(coordinator.sheet?.id == environment.stores.orderEdit.stores.first?.handle.id)
    }

    /// 驗證使用者離開合併流程之後，晚到的結果不會開啟確認表單
    @Test("離開合併流程後晚到的結果不開啟確認表單")
    func receive_已離開合併流程_不開啟確認表單() throws {
        // Given
        coordinator.present(.merge(primaryID: environment.firstOrderID))
        let handle = try #require(environment.stores.orderMerge.stores.first).handle
        coordinator.receive(.merge(.closeRequested, from: handle.id))

        // When
        coordinator.receive(
            .merge(.sourcesSelected(seed: environment.confirmingMerge()), from: handle.id)
        )
        coordinator.sheetDidDismiss()

        // Then
        #expect(coordinator.sheet == nil)
        #expect(environment.stores.orderEdit.requests.isEmpty)
    }

    /// 驗證合併完成後關閉來源訂單的詳情，其他訂單與合併結果的詳情留著
    ///
    /// - Parameter scenario: 合併前開著的詳情與預期的結果
    @Test("合併完成後只關閉來源訂單的詳情", arguments: MergeScenario.allCases)
    func receive_合併完成_只關閉來源訂單的詳情(scenario: MergeScenario) throws {
        // Given
        coordinator.selectOrder(scenario.openedOrderID)
        coordinator.present(.edit(environment.confirmingMerge()))
        let handle = try #require(environment.stores.orderEdit.stores.first).handle

        // When
        coordinator.receive(
            .edit(.ordersMerged(orderID: "A9", sourceIDs: ["A1", "A2"]), from: handle.id)
        )

        // Then
        #expect(coordinator.sheet == nil)
        #expect(coordinator.selectedOrderID == scenario.expectedOrderID)
    }

    /// 驗證資料不能使用時關閉清單、詳情與 sheet 各一次，並放棄等待中的呈現
    @Test("資料不能使用時關閉所有 Store 並放棄等待中的呈現")
    func close_有詳情與sheet_全部關閉() throws {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        coordinator.present(.merge(primaryID: environment.firstOrderID))
        let mergeStore = try #require(environment.stores.orderMerge.stores.first)
        mergeStore.emit(.sourcesSelected(seed: environment.confirmingMerge()))

        // When
        coordinator.close()
        coordinator.sheetDidDismiss()

        // Then
        #expect(coordinator.list == nil)
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.sheet == nil)
        #expect(coordinator.queuedRequest == nil)
        #expect(!coordinator.isPresentingModal)
        #expect(environment.stores.orderList.closeCounts == [1])
        #expect(environment.stores.orderDetail.closeCounts == [1])
        #expect(environment.stores.orderMerge.closeCounts == [1])
        #expect(environment.stores.orderEdit.requests.isEmpty)
    }

    /// 驗證已經有清單時不重新建立
    @Test("已經有清單時不重新建立")
    func open_已經有清單_不重新建立() {
        // When
        coordinator.open()

        // Then
        #expect(environment.stores.orderList.closeCounts == [0])
    }
}

// MARK: - Nested Types

extension OrdersCoordinatorSheetTests {

    /// 合併 A1 與 A2 成 A9 之前開著的詳情
    struct MergeScenario: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的詳情
        static let allCases: [MergeScenario] = [
            Self(testDescription: "來源訂單", openedOrderID: "A2", expectedOrderID: nil),
            // 合併後的訂單沿用主訂單的編號時會遇到
            Self(testDescription: "合併結果", openedOrderID: "A9", expectedOrderID: "A9"),
            Self(testDescription: "其他訂單", openedOrderID: "A5", expectedOrderID: "A5"),
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 合併前開著的詳情
        let openedOrderID: LedgerOrder.ID

        /// 合併後仍開著的詳情
        let expectedOrderID: LedgerOrder.ID?
    }
}

private extension OrdersCoordinatorSheetTests {

    /// 清單收到的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent

    /// 表單收到的意圖
    typealias OrderEditIntent = SharedPresentation.orderedit.OrderEditIntent

    /// 合併流程收到的意圖
    typealias OrderMergeIntent = SharedPresentation.ordermerge.OrderMergeIntent
}

// MARK: - Computed Properties

private extension OrdersCoordinatorSheetTests {

    /// 受測的 Coordinator
    var coordinator: OrdersCoordinator {
        environment.coordinator
    }
}
