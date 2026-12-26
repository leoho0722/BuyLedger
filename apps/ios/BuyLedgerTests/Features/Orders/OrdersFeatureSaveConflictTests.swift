//
//  OrdersFeatureSaveConflictTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，驗證訂單已在別處改過或刪除時不儲存、換成目前保存的內容並說明原因
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct OrdersFeatureSaveConflictTests {

    // MARK: - Properties

    /// 使用者打開畫面時看到的訂單
    private let original = LedgerOrder.fixture(
        id: "A0001",
        categories: ["Beauty"],
        notes: "原本的備註"
    )

    /// 別處改過類別之後保存的訂單
    private let current = LedgerOrder.fixture(
        id: "A0001",
        categories: ["Food"],
        notes: "原本的備註"
    )

    /// 訂單已在別處更新的通知
    private let changedNotice = OrdersPresentationFeatureTestSupport.failureNotice(
        "orders.general.message.orderChangedElsewhere"
    )

    /// 訂單已不存在的通知
    private let deletedNotice = OrdersPresentationFeatureTestSupport.failureNotice(
        "orders.general.message.orderNoLongerExists"
    )

    // MARK: - 編輯存檔

    // spectra-scenario: order-write-ordering / Saving a form after the order changed elsewhere
    // spectra-scenario: order-write-ordering / The orders were read again while the form was open
    /// 驗證表單開啟後訂單在別處改過時，以開啟時的內容當基底而被拒絕，清單換成目前的內容；清單已經重新載入時也一樣
    ///
    /// - Parameter isReloaded: 存檔之前清單是否已經顯示目前的內容
    @Test(arguments: [false, true])
    func saveRequested_表單開啟後訂單被改過_不儲存並換成目前的內容(isReloaded: Bool) async {
        // Given
        let gate = WriteGate()
        let calls = LockIsolated<[SaveCall]>([])
        let conflictingSave: OrderService.SaveOrder = { [current] order, base throws(OrderError) in
            calls.withValue { $0.append(SaveCall(order: order, base: base)) }
            await gate.wait()
            throw .conflict(current: current)
        }
        var edit = OrdersPresentationFeatureTestSupport.editState(original: original)
        edit.draft.notes = "新的備註"
        let store = TestStore(
            initialState: makeState(orders: [isReloaded ? current : original], detail: original.id)
        ) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrder = conflictingSave
        }

        // When
        await store.send(.presentation(.delegate(.saveRequested(edit))))
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = ["A0001": 1]
        }
        gate.open()

        // Then
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [current] }
        }
        await store.receive(\.writes.delegate, .failed(.conflict(isDeleted: false)))
        await store.receive(\.presentation.noticeRequested, changedNotice) {
            $0.presentation.notice = changedNotice
        }
        await store.finish()
        let expected = LedgerOrder.fixture(
            id: "A0001",
            categories: ["Beauty"],
            notes: "新的備註"
        )
        #expect(calls.value == [SaveCall(order: expected, base: original)])
        #expect(store.state.selectedOrderID == "A0001")
    }

    // spectra-scenario: order-write-ordering / Saving a form after the order was deleted
    /// 驗證表單開啟後訂單在別處刪除時，不會建立新的訂單，清單移除這一筆、關閉它的詳情並說明訂單已不存在
    @Test
    func saveRequested_表單開啟後訂單被刪除_移除訂單並關閉詳情() async {
        // Given
        let gate = WriteGate()
        let conflictingSave: OrderService.SaveOrder = { _, _ throws(OrderError) in
            await gate.wait()
            throw .conflict(current: nil)
        }
        var edit = OrdersPresentationFeatureTestSupport.editState(original: original)
        edit.draft.notes = "新的備註"
        let store = TestStore(
            initialState: makeState(orders: [original], detail: original.id)
        ) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrder = conflictingSave
        }

        // When
        await store.send(.presentation(.delegate(.saveRequested(edit))))
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = ["A0001": 1]
        }
        gate.open()

        // Then
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [] }
        }
        await store.receive(\.writes.delegate, .failed(.conflict(isDeleted: true))) {
            $0.detail.path = StackState()
        }
        await store.receive(\.presentation.noticeRequested, deletedNotice) {
            $0.presentation.notice = deletedNotice
        }
        await store.finish()
    }

    // MARK: - 狀態更新

    /// 驗證改單筆狀態時訂單已在別處被合併，清單換成已合併的內容並說明沒有儲存
    @Test
    func changeStatus_訂單已在別處合併_顯示已合併並說明沒有儲存() async {
        // Given
        let merged = original.withStatus(.merged)
        let gate = WriteGate()
        let calls = LockIsolated<[[SeenOrder]]>([])
        let conflictingUpdate: OrderService.UpdateStatus = { orders, _ throws(OrderError) in
            calls.withValue { $0.append(orders) }
            await gate.wait()
            throw .statusConflict(current: [merged])
        }
        let store = TestStore(
            initialState: makeState(orders: [original], detail: original.id)
        ) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.updateStatus = conflictingUpdate
        }

        // When
        await store.send(.list(.delegate(.requested(.changeStatus(id: "A0001", status: .arrived)))))
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts = ["A0001": 1]
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [merged] }
        }
        await store.receive(\.writes.delegate, .failed(.conflict(isDeleted: false)))
        await store.receive(\.presentation.noticeRequested, changedNotice) {
            $0.presentation.notice = changedNotice
        }
        await store.finish()
        #expect(calls.value == [[SeenOrder(id: "A0001", status: .confirmed)]])
        #expect(store.state.selectedOrderID == "A0001")
    }

    /// 驗證改單筆狀態時訂單已在別處刪除，清單移除這一筆、關閉它的詳情並說明訂單已不存在
    @Test
    func changeStatus_訂單已在別處刪除_移除訂單並關閉詳情() async {
        // Given
        let gate = WriteGate()
        let skippedUpdate: OrderService.UpdateStatus = { _, _ in
            await gate.wait()
            return []
        }
        let store = TestStore(
            initialState: makeState(orders: [original], detail: original.id)
        ) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.updateStatus = skippedUpdate
        }

        // When
        await store.send(.list(.delegate(.requested(.changeStatus(id: "A0001", status: .arrived)))))
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts = ["A0001": 1]
        }
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [] }
        }
        await store.receive(\.writes.delegate, .failed(.conflict(isDeleted: true))) {
            $0.detail.path = StackState()
        }
        await store.receive(\.presentation.noticeRequested, deletedNotice) {
            $0.presentation.notice = deletedNotice
        }
        await store.finish()
    }

    // MARK: - 批次狀態

    // spectra-scenario: order-batch-status-update / A selected order was merged in the meantime
    /// 驗證選取之後其中一筆在別處被合併，整批都不改狀態，合併的那一筆顯示已合併並說明沒有儲存
    @Test
    func batchStatusChange_其中一筆已在別處合併_整批不變並說明沒有儲存() async {
        // Given
        let orders = makeSelectedOrders()
        let currentOrders = Array(orders.dropLast()) + [orders[3].withStatus(.merged)]
        let gate = WriteGate()
        let conflictingUpdate: OrderService.UpdateStatus = { _, _ throws(OrderError) in
            await gate.wait()
            throw .statusConflict(current: currentOrders)
        }
        let store = TestStore(initialState: makeState(orders: orders, detail: nil)) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.updateStatus = conflictingUpdate
        }

        // When
        await store.send(.list(.delegate(.requested(makeBatchRequest(orders)))))
        await store.receive(\.writes.batchStatusChangeRequested) {
            $0.writes.pendingWriteCounts = makePendingCounts(orders)
        }
        gate.open()

        // Then
        await store.receive(\.writes.batchStatusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = currentOrders }
        }
        await store.receive(\.writes.delegate, .failed(.conflict(isDeleted: false)))
        await store.receive(\.presentation.noticeRequested, changedNotice) {
            $0.presentation.notice = changedNotice
        }
        await store.finish()
    }

    // spectra-scenario: order-batch-status-update / A selected order was deleted in the meantime
    /// 驗證選取之後其中一筆在別處刪除，其餘三筆照常更新，刪除的那一筆移除並關閉詳情，不顯示失敗
    @Test
    func batchStatusChange_其中一筆已在別處刪除_其餘照常更新() async {
        // Given
        let orders = makeSelectedOrders()
        let updatedOrders = orders.dropLast().map { $0.withStatus(.purchased) }
        let gate = WriteGate()
        let partialUpdate: OrderService.UpdateStatus = { _, _ in
            await gate.wait()
            return updatedOrders
        }
        let store = TestStore(initialState: makeState(orders: orders, detail: "A0004")) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.updateStatus = partialUpdate
        }

        // When
        await store.send(.list(.delegate(.requested(makeBatchRequest(orders)))))
        await store.receive(\.writes.batchStatusChangeRequested) {
            $0.writes.pendingWriteCounts = makePendingCounts(orders)
        }
        gate.open()

        // Then
        await store.receive(\.writes.batchStatusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = updatedOrders }
        }
        await store.receive(\.writes.delegate, .deleted("A0004")) {
            $0.detail.path = StackState()
        }
        await store.finish()
        #expect(store.state.presentation.notice == nil)
    }

    // MARK: - 合併

    // spectra-scenario: order-write-ordering / A merge source changed before the merge was saved
    // spectra-scenario: order-merge / A source order changed after the draft was calculated
    /// 驗證計算草稿之後來源在別處改過或刪除，合併不儲存，新訂單消失，來源換成目前的內容並說明原因
    ///
    /// - Parameter isDeleted: 第二筆來源是否已刪除，否則是改過金額
    @Test(arguments: [false, true])
    func saveRequested_合併的來源已在別處改過_復原並換成目前的內容(isDeleted: Bool) async {
        // Given
        let primary = LedgerOrder.fixture(id: "A0001", chargedAmount: 1_200)
        let secondary = LedgerOrder.fixture(id: "A0002", chargedAmount: 300)
        let changedSecondary = LedgerOrder.fixture(id: "A0002", chargedAmount: 500)
        let currentSources = isDeleted ? [primary] : [primary, changedSecondary]
        let notice = isDeleted ? deletedNotice : changedNotice
        let gate = WriteGate()
        let receivedSources = LockIsolated<[LedgerOrder]>([])
        let conflictingMerge: OrderService.MergeOrders = { _, sources throws(OrderError) in
            receivedSources.setValue(sources)
            await gate.wait()
            throw .mergeSourcesChanged(current: currentSources)
        }
        let edit = makeMergeEdit(primary: primary, secondary: secondary)
        let plan = OrderMergeSavePlan(edit: edit, orders: [primary, secondary]) {
            UUID(0).uuidString
        }
        let store = TestStore(
            initialState: makeState(orders: [primary, secondary], detail: nil)
        ) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
            $0.orderService.mergeOrders = conflictingMerge
        }

        // When
        await store.send(.presentation(.delegate(.saveRequested(edit)))) {
            $0.$orders.withLock { $0 = plan.updatedOrders }
        }
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [plan.order.id: 1, "A0001": 1, "A0002": 1]
            $0.writes.pendingMergeCount = 1
            $0.load.refreshGate.isHoldingRefreshes = true
        }
        await store.receive(\.writes.delegate, .merged(id: plan.order.id))
        gate.open()

        // Then
        await store.receive(\.writes.mergeResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = currentSources }
            $0.writes.pendingMergeCount = 0
            $0.load.refreshGate.isHoldingRefreshes = false
        }
        await store.receive(\.writes.delegate, .failed(.conflict(isDeleted: isDeleted)))
        await store.receive(\.presentation.noticeRequested, notice) {
            $0.presentation.notice = notice
        }
        await store.finish()
        #expect(receivedSources.value == [primary, secondary])
    }

    // MARK: - 寫入回應與重新讀取

    // spectra-scenario: shared-presentation-store / A refresh that started before a write
    /// 驗證寫入回應套用時取消較舊的讀取並重新讀取，寫入前開始的讀取結果不蓋掉回應
    ///
    /// - Parameter isConflict: 寫入是否因為訂單已在別處合併而沒有儲存
    @Test("寫入回應取消較舊的讀取並重新讀取", .timeLimit(.minutes(1)), arguments: [false, true])
    func changeStatus_較舊的讀取進行中_寫入回應取消它並重新讀取(isConflict: Bool) async {
        // Given
        let original = self.original
        let stored = original.withStatus(isConflict ? .merged : .purchased)
        let reads = LockIsolated(0)
        let firstStarted = Signal()
        let firstCancelled = Signal()
        let secondRelease = Signal()
        let gate = WriteGate()
        let changes = FakeLedgerChanges()
        let fetchOrders: OrderService.FetchOrders = { () throws(PersistenceError) in
            let read = reads.withValue {
                $0 += 1
                return $0
            }
            guard read == 1 else {
                await secondRelease.wait()
                return [stored]
            }
            firstStarted.send()
            try? await firstCancelled.sleepUntilCancelled() // 只等取消，取消錯誤不用處理
            return [original]
        }
        let update: OrderService.UpdateStatus = { _, _ throws(OrderError) in
            await gate.wait()
            changes.advance()
            guard !isConflict else {
                throw .statusConflict(current: [stored])
            }
            return [stored]
        }
        let initial = makeState(orders: [original], detail: nil)
        initial.load.$hasLoaded.withLock {
            $0 = true
        }
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.orderService.fetchOrders = fetchOrders
            $0.orderService.updateStatus = update
        }
        changes.advance()
        await store.send(.rootRequest(.refresh(sequence: 1)))
        await store.receive(\.load.refreshRequested) {
            $0.load.refreshGate.beginRead(sequence: 1)
        }
        await firstStarted.wait()
        await store.send(
            .list(.delegate(.requested(.changeStatus(id: "A0001", status: .purchased))))
        )
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts = ["A0001": 1]
        }

        // When
        gate.open()

        // Then
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0 = [stored]
            }
            $0.load.refreshGate.beginRead(sequence: 2)
        }
        if isConflict {
            await store.receive(\.writes.delegate, .failed(.conflict(isDeleted: false)))
            await store.receive(\.presentation.noticeRequested, changedNotice) {
                $0.presentation.notice = changedNotice
            }
        }
        await firstCancelled.wait()
        secondRelease.send()
        await store.receive(\.load.loadResponse)
        await store.receive(\.load.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 2)
        #expect(store.state.orders == [stored])
    }
}

// MARK: - Nested Types

private extension OrdersFeatureSaveConflictTests {

    /// 一次存檔收到的參數
    struct SaveCall: Equatable, Sendable {

        /// 要儲存的內容
        let order: LedgerOrder

        /// 核對用的基底
        let base: LedgerOrder
    }
}

// MARK: - Private Method

private extension OrdersFeatureSaveConflictTests {

    /// 建立訂單分頁的狀態
    ///
    /// - Parameters:
    ///   - orders: 清單上的訂單
    ///   - detail: 開啟詳情的訂單編號，`nil` 代表沒有開啟詳情
    /// - Returns: 日期脈絡已就緒的訂單分頁狀態
    func makeState(orders: [LedgerOrder], detail: LedgerOrder.ID?) -> OrdersFeature.State {
        var state = OrdersFeatureTestSupport.makeState(orders: orders)
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        if let detail {
            state.detail.showDetail(orderID: detail)
        }
        return state
    }

    /// 建立已選取的四筆訂單
    ///
    /// - Returns: 編號由 `A0001` 到 `A0004` 的訂單
    func makeSelectedOrders() -> [LedgerOrder] {
        ["A0001", "A0002", "A0003", "A0004"].map { LedgerOrder.fixture(id: $0) }
    }

    /// 建立把訂單改為已採購的批次請求
    ///
    /// - Parameter orders: 已選取的訂單
    /// - Returns: 批次狀態的請求
    func makeBatchRequest(_ orders: [LedgerOrder]) -> OrderRequest {
        .batchStatusChange(orders: orders.map { SeenOrder($0) }, status: .purchased)
    }

    /// 建立每筆訂單各有一次寫入還沒回應的紀錄
    ///
    /// - Parameter orders: 寫入中的訂單
    /// - Returns: 以編號對應的數量
    func makePendingCounts(_ orders: [LedgerOrder]) -> [LedgerOrder.ID: Int] {
        Dictionary(uniqueKeysWithValues: orders.map { ($0.id, 1) })
    }

    /// 建立合併確認表單
    ///
    /// - Parameters:
    ///   - primary: 主訂單
    ///   - secondary: 副訂單
    /// - Returns: 以兩筆來源計算的表單狀態
    func makeMergeEdit(primary: LedgerOrder, secondary: LedgerOrder) -> OrderEditFeature.State {
        let merged = primary.merged(with: secondary, now: TestEnvironment.fixedNow) { _ in false }
        return OrderEditFeature.State(
            id: UUID(1),
            currentDate: TestEnvironment.fixedNow,
            prefill: OrderEditFeature.State.Prefill(
                draft: OrderDraft(original: merged, currentDate: TestEnvironment.fixedNow),
                mergeSources: [primary, secondary],
                keptPhotos: []
            )
        )
    }
}
