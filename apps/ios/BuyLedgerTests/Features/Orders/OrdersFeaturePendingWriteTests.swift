//
//  OrdersFeaturePendingWriteTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Clocks
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，驗證訂單還有寫入沒有回應時，編輯與合併等到回應之後才以最新的內容繼續
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct OrdersFeaturePendingWriteTests {

    // MARK: - Properties

    /// 改狀態之前的訂單
    private let original = LedgerOrder.fixture(id: "A0001", status: .confirmed)

    /// 改狀態之後的訂單
    private let updated = LedgerOrder.fixture(id: "A0001", status: .arrived)

    // MARK: - 編輯

    /// 驗證改狀態後立刻按編輯，表單在回應之後才開啟，內容與存檔的基底都是新的狀態
    @Test
    func edit_改狀態還沒回應_回應之後才以新的狀態開啟並存檔() async throws {
        // Given
        let gate = WriteGate()
        let savedBases = LockIsolated<[LedgerOrder]>([])
        let store = makeStore(orders: [original]) {
            $0.orderService.updateStatus = { [updated] _, _ in
                await gate.wait()
                return [updated]
            }
            $0.orderService.saveOrder = { _, base in
                savedBases.withValue { $0.append(base) }
            }
        }
        await requestStatusChange(of: original.id, in: store)

        // When
        await store.send(.list(.delegate(.requested(.edit("A0001"))))) {
            $0.pendingRequest = .edit("A0001")
        }
        #expect(store.state.presentation.destination == nil)
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [updated] }
            $0.pendingRequest = nil
            $0.presentation.destination = .edit(makeEdit(of: updated, in: $0))
        }
        let edit = try #require(store.state.presentation.destination?.edit)
        await store.send(.presentation(.delegate(.saveRequested(edit))))
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = ["A0001": 1]
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate, .saved(id: "A0001", isNewOrder: false))
        await store.finish()
        #expect(savedBases.value == [updated])
        #expect(store.state.orders == [updated])
    }

    /// 驗證改狀態失敗時仍以目前的內容開啟表單，失敗通知等表單關閉後才呈現
    @Test
    func edit_改狀態失敗_仍開啟表單並暫存通知() async {
        // Given
        let gate = WriteGate()
        let notice = OrdersPresentationFeatureTestSupport.failureNotice(
            "orders.general.message.orderStatusUpdated"
        )
        let failingUpdate: OrderService.UpdateStatus = { _, _ throws(OrderError) in
            await gate.wait()
            throw .storage(.saveFailed(underlying: TestErrors.makeUnderlyingError(message: "失敗")))
        }
        let store = makeStore(orders: [original]) {
            $0.orderService.updateStatus = failingUpdate
        }
        await requestStatusChange(of: original.id, in: store)

        // When
        await store.send(.list(.delegate(.requested(.edit("A0001"))))) {
            $0.pendingRequest = .edit("A0001")
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.pendingRequest = nil
            $0.presentation.destination = .edit(makeEdit(of: original, in: $0))
        }
        await store.receive(\.writes.delegate, .failed(.status))
        await store.receive(\.presentation.noticeRequested, notice) {
            $0.presentation.queue.pendingNotice = notice
        }
        await store.finish()
    }

    /// 驗證兩筆訂單都還沒回應時先後按編輯，只保留最後一個請求，先回應的那一筆不開啟表單
    @Test
    func edit_兩筆先後要求編輯_只開啟最後一筆() async {
        // Given
        let other = LedgerOrder.fixture(id: "A0002", status: .confirmed)
        let updatedOther = LedgerOrder.fixture(id: "A0002", status: .arrived)
        let gates = ["A0001": WriteGate(), "A0002": WriteGate()]
        let store = makeStore(orders: [original, other]) {
            $0.orderService.updateStatus = { orders, status in
                await gates[orders[0].id]?.wait()
                return [LedgerOrder.fixture(id: orders[0].id, status: status)]
            }
        }
        await requestStatusChange(of: "A0001", in: store)
        await store.send(.list(.delegate(.requested(.changeStatus(id: "A0002", status: .arrived)))))
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts = ["A0001": 1, "A0002": 1]
        }

        // When
        await store.send(.list(.delegate(.requested(.edit("A0001"))))) {
            $0.pendingRequest = .edit("A0001")
        }
        await store.send(.list(.delegate(.requested(.edit("A0002"))))) {
            $0.pendingRequest = .edit("A0002")
        }
        gates["A0001"]?.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = ["A0002": 1]
            $0.$orders.withLock { $0 = [updated, other] }
        }
        gates["A0002"]?.open()
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [updated, updatedOther] }
            $0.pendingRequest = nil
            $0.presentation.destination = .edit(makeEdit(of: updatedOther, in: $0))
        }
        await store.finish()
    }

    /// 驗證等待期間使用者改開刪除確認，記下的編輯就放棄，回應之後不會取代它
    @Test
    func edit_等待期間開啟其他呈現_放棄編輯() async {
        // Given
        let gate = WriteGate()
        let confirmation = OrdersPresentationFeatureTestSupport.deletionConfirmation(
            orderID: "A0001",
            customerName: original.customer.name
        )
        let store = makeStore(orders: [original]) {
            $0.orderService.updateStatus = { [updated] _, _ in
                await gate.wait()
                return [updated]
            }
        }
        await requestStatusChange(of: original.id, in: store)
        await store.send(.list(.delegate(.requested(.edit("A0001"))))) {
            $0.pendingRequest = .edit("A0001")
        }

        // When
        await store.send(.list(.delegate(.requested(.delete("A0001"))))) {
            $0.pendingRequest = nil
            $0.presentation.destination = .alert(confirmation)
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [updated] }
        }
        await store.finish()
        #expect(store.state.presentation.destination?.alert == confirmation)
    }

    /// 驗證回應到達時已有失敗通知在畫面上，記下的編輯就放棄，不會蓋住通知
    @Test
    func edit_回應到達時已有通知_放棄編輯() async {
        // Given
        let gate = WriteGate()
        let notice = OrdersPresentationFeatureTestSupport.failureNotice("另一次操作失敗")
        let store = makeStore(orders: [original]) {
            $0.orderService.updateStatus = { [updated] _, _ in
                await gate.wait()
                return [updated]
            }
        }
        await requestStatusChange(of: original.id, in: store)
        await store.send(.list(.delegate(.requested(.edit("A0001"))))) {
            $0.pendingRequest = .edit("A0001")
        }

        // When
        await store.send(.presentation(.noticeRequested(notice))) {
            $0.presentation.notice = notice
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [updated] }
            $0.pendingRequest = nil
        }
        await store.finish()
        #expect(store.state.presentation.destination == nil)
    }

    /// 驗證回應說明訂單已刪除時，記下的編輯就放棄，只說明訂單已不存在
    @Test
    func edit_回應到達時訂單已刪除_放棄編輯() async {
        // Given
        let gate = WriteGate()
        let notice = OrdersPresentationFeatureTestSupport.failureNotice(
            "orders.general.message.orderNoLongerExists"
        )
        let store = makeStore(orders: [original]) {
            $0.orderService.updateStatus = { _, _ in
                await gate.wait()
                return []
            }
        }
        await requestStatusChange(of: original.id, in: store)

        // When
        await store.send(.list(.delegate(.requested(.edit("A0001"))))) {
            $0.pendingRequest = .edit("A0001")
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [] }
            $0.pendingRequest = nil
        }
        await store.receive(\.writes.delegate, .failed(.conflict(isDeleted: true)))
        await store.receive(\.presentation.noticeRequested, notice) {
            $0.presentation.notice = notice
        }
        await store.finish()
        #expect(store.state.presentation.destination == nil)
    }

    // MARK: - 合併

    /// 驗證任何訂單還有寫入沒有回應時先不開啟合併候選，全部回應之後才以最新的內容開啟
    ///
    /// - Parameter pendingID: 還在寫入的訂單編號
    @Test(arguments: ["A0001", "A0002"])
    func merge_任一筆還沒回應_回應之後以最新的內容開啟候選(pendingID: String) async throws {
        // Given
        let gate = WriteGate()
        let primary = LedgerOrder.fixture(id: "A0001", chargedAmount: 1_200)
        let secondary = LedgerOrder.fixture(id: "A0002", chargedAmount: 300)
        let latestOrders = [primary, secondary].map { order in
            order.id == pendingID
                ? LedgerOrder.fixture(id: order.id, status: .arrived, chargedAmount: 2_000) : order
        }
        let store = makeStore(orders: [primary, secondary]) {
            $0.orderService.updateStatus = { orders, _ in
                await gate.wait()
                return latestOrders.filter { $0.id == orders[0].id }
            }
        }
        await requestStatusChange(of: pendingID, in: store)

        // When
        await store.send(.list(.delegate(.requested(.merge("A0001"))))) {
            $0.pendingRequest = .merge("A0001")
        }
        #expect(store.state.presentation.destination == nil)
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = latestOrders }
            $0.pendingRequest = nil
            $0.presentation.destination = .merge(makeMerge(of: latestOrders))
        }
        await store.finish()
        let merge = try #require(store.state.presentation.destination?.merge)
        #expect(merge.primary == latestOrders[0])
    }

    /// 驗證等待合併期間使用者改開刪除確認，記下的合併就放棄，回應之後不會取代它
    @Test
    func merge_等待期間開啟其他呈現_放棄合併() async {
        // Given
        let gate = WriteGate()
        let confirmation = OrdersPresentationFeatureTestSupport.deletionConfirmation(
            orderID: "A0001",
            customerName: original.customer.name
        )
        let store = makeStore(orders: [original]) {
            $0.orderService.updateStatus = { [updated] _, _ in
                await gate.wait()
                return [updated]
            }
        }
        await requestStatusChange(of: original.id, in: store)
        await store.send(.list(.delegate(.requested(.merge("A0001"))))) {
            $0.pendingRequest = .merge("A0001")
        }

        // When
        await store.send(.list(.delegate(.requested(.delete("A0001"))))) {
            $0.pendingRequest = nil
            $0.presentation.destination = .alert(confirmation)
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [updated] }
        }
        await store.finish()
        #expect(store.state.presentation.destination?.alert == confirmation)
    }

    // MARK: - 更換詳情

    /// 驗證等待期間使用者改看另一筆訂單或離開詳情時，記下的編輯與合併就放棄，回應之後不開啟表單
    ///
    /// - Parameters:
    ///   - isMerge: 等待的是合併還是編輯
    ///   - nextOrderID: 改看的訂單編號，離開詳情時為 `nil`
    @Test("等待期間更換詳情就放棄", arguments: [false, true], ["A0002", nil])
    func requested_等待期間更換詳情_放棄請求(
        isMerge: Bool,
        nextOrderID: LedgerOrder.ID?
    ) async {
        // Given
        let gate = WriteGate()
        let other = LedgerOrder.fixture(id: "A0002")
        let store = makeStore(orders: [original, other]) {
            $0.orderService.updateStatus = { [updated] _, _ in
                await gate.wait()
                return [updated]
            }
        }
        await store.send(.view(.detailSelectionChanged("A0001"))) {
            $0.detail.showDetail(orderID: "A0001")
        }
        await requestStatusChange(of: original.id, in: store)
        await store.send(
            .list(.delegate(.requested(isMerge ? .merge("A0001") : .edit("A0001"))))
        ) {
            $0.pendingRequest = isMerge ? .merge("A0001") : .edit("A0001")
        }

        // When
        await store.send(.view(.detailSelectionChanged(nextOrderID))) {
            if let nextOrderID {
                $0.detail.showDetail(orderID: nextOrderID)
            } else {
                $0.detail.clearDetail()
            }
            $0.pendingRequest = nil
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [updated, other] }
        }
        await store.finish()
        #expect(store.state.presentation.destination == nil)
    }

    // MARK: - 清單的篩選面板

    /// 驗證等待期間清單開著篩選面板時，記下的編輯與合併就放棄，不會同時呈現兩張表單
    ///
    /// - Parameter isMerge: 等待的是合併還是編輯
    @Test(arguments: [false, true])
    func pendingRequest_回應到達時開著篩選面板_放棄請求(isMerge: Bool) async {
        // Given
        let gate = WriteGate()
        let store = makeStore(orders: [original]) {
            $0.orderService.updateStatus = { [updated] _, _ in
                await gate.wait()
                return [updated]
            }
        }
        await requestStatusChange(of: original.id, in: store)
        let request = isMerge ? OrderRequest.merge("A0001") : .edit("A0001")
        await store.send(.list(.delegate(.requested(request)))) {
            $0.pendingRequest = isMerge ? .merge("A0001") : .edit("A0001")
        }

        // When
        await store.send(.list(.view(.filterSheetTapped))) {
            $0.list.destination = .filterSheet(makeFilter(in: $0))
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [updated] }
            $0.pendingRequest = nil
        }
        await store.finish()
        #expect(store.state.presentation.destination == nil)
    }
}

// MARK: - Private Method

private extension OrdersFeaturePendingWriteTests {

    /// 建立注入固定識別值的訂單分頁 `TestStore`
    ///
    /// - Parameters:
    ///   - orders: 清單上的訂單
    ///   - prepare: 設定寫入的替身
    /// - Returns: 日期脈絡已就緒的 store
    func makeStore(
        orders: [LedgerOrder],
        prepare: (inout DependencyValues) -> Void
    ) -> TestStoreOf<OrdersFeature> {
        var initial = OrdersFeatureTestSupport.makeState(orders: orders)
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        return TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(1))
            prepare(&$0)
        }
    }

    /// 要求把一筆訂單改為已到貨，停在寫入還沒回應的時候
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - store: 訂單分頁的 store
    func requestStatusChange(
        of id: LedgerOrder.ID,
        in store: TestStoreOf<OrdersFeature>
    ) async {
        await store.send(.list(.delegate(.requested(.changeStatus(id: id, status: .arrived)))))
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts = [id: 1]
        }
    }

    /// 建立預期開啟的編輯表單
    ///
    /// - Parameters:
    ///   - order: 開啟時的訂單內容
    ///   - state: 提供表單選項的訂單分頁狀態
    /// - Returns: 預期的表單狀態
    func makeEdit(of order: LedgerOrder, in state: OrdersFeature.State) -> OrderEditFeature.State {
        OrderEditFeature.State(
            original: order,
            id: UUID(1),
            options: state.makeEditOptions(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
    }

    /// 建立預期開啟的合併候選
    ///
    /// - Parameter orders: 開啟時的訂單，主訂單在前
    /// - Returns: 預期的候選狀態
    func makeMerge(of orders: [LedgerOrder]) -> OrderMergeFeature.State {
        withDependencies {
            $0.uuid = .constant(UUID(1))
        } operation: {
            OrderMergeFeature.State(
                primary: orders[0],
                orders: orders,
                dateContext: OrderDateContext(
                    now: TestEnvironment.fixedNow,
                    calendar: TestEnvironment.fixedCalendar()
                )
            )
        }
    }

    /// 建立預期開啟的篩選面板
    ///
    /// - Parameter state: 提供訂單與選項的訂單分頁狀態
    /// - Returns: 預期的面板狀態
    func makeFilter(in state: OrdersFeature.State) -> OrderFilterFeature.State {
        OrderFilterFeature.State(
            orders: state.list.$orders,
            campaigns: state.list.$campaigns,
            lookupCatalog: state.list.$lookupCatalog,
            committedFilterSelection: state.list.committedFilterSelection,
            dateContext: OrderDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
        )
    }
}
