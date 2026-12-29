@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 詳情的 [StoreTester] */
private typealias DetailTester = StoreTester<OrderDetailState, OrderDetailIntent, OrderDetailOutput>

/** 測試訂單詳情的 Store：讀取、關閉、狀態變更、刪除與輸出 */
class OrderDetailStoreTest {

    /** 由測試送出結果的訂單查詢 */
    private val source = FakeLedgerQuerySource<List<LedgerOrder>>()

    /** 決定寫入結果的訂單操作 */
    private val edits = FakeOrderEdits()

    /** 詳情顯示的訂單 */
    private val order = testOrder(id = "A", status = OrderStatus.CONFIRMED, itemCost = "100")

    /** 驗證讀到訂單後顯示它的內容 */
    @Test
    fun results_讀到訂單_顯示內容() = testDetail {
        // Given / When / Then
        load(order)
    }

    /** 驗證訂單改變後換成新的內容與選項 */
    @Test
    fun results_訂單改變_換成新的內容() = testDetail {
        // Given
        load(order)
        val changed = order.copy(status = OrderStatus.CANCELLED, itemCost = amount("200"))
        val detail = changed.toDetailData(numericCollator)

        // When
        source.succeed(listOf(changed))

        // Then
        receive(OrdersReceived(listOf(changed)))
        receive(DetailBuilt(detail)) { copy(content = OrderDetailContent.Loaded(detail)) }
        assertEquals(false, detail.canMerge)
    }

    /** 驗證第一次讀取失敗時顯示讀取失敗，不要求關閉 */
    @Test
    fun results_第一次讀取失敗_顯示讀取失敗() = testDetail {
        // Given
        send(Started)

        // When
        source.fail()

        // Then
        receive(OrdersLoadFailed) { copy(content = OrderDetailContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 驗證已經有內容時讀取失敗保留內容，不當成訂單不在 */
    @Test
    fun results_顯示中讀取失敗_保留內容() = testDetail {
        // Given
        load(order)

        // When
        source.fail()

        // Then
        receive(OrdersLoadFailed)
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 驗證重試回到載入中並要求查詢重新讀取 */
    @Test
    fun send_重試_重新讀取() = testDetail {
        // Given
        send(Started)
        source.fail()
        receive(OrdersLoadFailed) { copy(content = OrderDetailContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(OrderDetailIntent.RetryRequested) { copy(content = OrderDetailContent.Loading) }
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, source.reloadCount)
    }

    /** 驗證按下重試之前已經讀到內容時保留內容，重讀失敗也不蓋掉它 */
    @Test
    fun send_已有內容時重試又失敗_保留內容() = testDetail {
        // Given
        load(order)
        send(OrderDetailIntent.RetryRequested)
        testScope.testScheduler.runCurrent()

        // When
        source.fail()

        // Then
        receive(OrdersLoadFailed)
        expectFault(StoreFaultKind.LOAD_FAILED)
        assertEquals(1, source.reloadCount)
    }

    /** 驗證清單沒有這筆訂單、重新讀取也確認不在時，只要求關閉一次 */
    @Test
    fun results_訂單已經不在_只要求關閉一次() = testDetail {
        // Given
        load(order)
        edits.stored.clear()

        // When
        source.succeed(emptyList())

        // Then
        receive(OrdersReceived(emptyList()))
        receive(OrderMissingConfirmed) { copy(isClosing = true) }
        expectOutputs(OrderDetailOutput.CloseRequested)
        source.succeed(emptyList())
        receive(OrdersReceived(emptyList()))
        expectOutputs()
    }

    /** 驗證清單比寫入舊、重新讀取仍有這筆訂單時不要求關閉 */
    @Test
    fun results_清單暫時沒有這筆訂單_不要求關閉() = testDetail {
        // Given
        edits.storeOrders(order)
        send(Started)

        // When
        source.succeed(emptyList())

        // Then
        receive(OrdersReceived(emptyList()))
        expectOutputs()
    }

    /** 驗證還沒有內容而確認用的讀取失敗時，不當成訂單不在，顯示讀取失敗而且可以重試 */
    @Test
    fun results_第一次確認訂單時讀取失敗_顯示讀取失敗並可重試() = testDetail {
        // Given
        edits.fetchFailure = PersistenceFailure.DatabaseUnavailable
        send(Started)

        // When
        source.succeed(emptyList())

        // Then
        receive(OrdersReceived(emptyList()))
        receive(OrdersLoadFailed) { copy(content = OrderDetailContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)
        expectOutputs()
        send(OrderDetailIntent.RetryRequested) { copy(content = OrderDetailContent.Loading) }
        testScope.testScheduler.runCurrent()
        assertEquals(1, source.reloadCount)
    }

    /** 驗證已經有內容而確認用的讀取失敗時保留內容，不要求關閉 */
    @Test
    fun results_顯示中確認訂單時讀取失敗_保留內容() = testDetail {
        // Given
        load(order)
        edits.fetchFailure = PersistenceFailure.DatabaseUnavailable

        // When
        source.succeed(emptyList())

        // Then
        receive(OrdersReceived(emptyList()))
        receive(OrdersLoadFailed)
        expectFault(StoreFaultKind.LOAD_FAILED)
        expectOutputs()
    }

    /** 驗證選擇新狀態時帶著畫面看到的狀態寫入，完成後顯示新內容 */
    @Test
    fun send_選擇新狀態_寫入並顯示結果() = testDetail {
        // Given
        load(order)
        val detail = order.copy(status = OrderStatus.ARRIVED).toDetailData(numericCollator)

        // When
        send(OrderDetailIntent.StatusSelected(OrderStatus.ARRIVED)) { copy(isSaving = true) }

        // Then
        receive(StatusUpdated(detail)) { copy(isSaving = false, content = OrderDetailContent.Loaded(detail)) }
        assertEquals(
            listOf(listOf("updateStatus", listOf(SeenOrder("A", OrderStatus.CONFIRMED)), OrderStatus.ARRIVED)),
            edits.calls,
        )
    }

    /** 驗證寫入完成時正在整理更新的內容，最後顯示更新的內容而不是寫入當下的內容 */
    @Test
    fun send_寫入完成時正在整理更新的內容_最後顯示更新的內容() = testDetail {
        // Given
        load(order)
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        val saved = order.copy(status = OrderStatus.ARRIVED).toDetailData(numericCollator)
        val newer = order.copy(status = OrderStatus.DELIVERED)
        val newerDetail = newer.toDetailData(numericCollator)
        send(OrderDetailIntent.StatusSelected(OrderStatus.ARRIVED)) { copy(isSaving = true) }
        testScope.testScheduler.runCurrent()

        // When
        gate.complete(Unit)
        source.succeed(listOf(newer))

        // Then
        receive(OrdersReceived(listOf(newer)))
        receive(StatusUpdated(saved)) { copy(isSaving = false, content = OrderDetailContent.Loaded(saved)) }
        receive(DetailBuilt(newerDetail)) { copy(content = OrderDetailContent.Loaded(newerDetail)) }
    }

    /** 驗證選擇目前的狀態時不寫入 */
    @Test
    fun send_選擇目前的狀態_不寫入() = testDetail {
        // Given
        load(order)

        // When
        send(OrderDetailIntent.StatusSelected(OrderStatus.CONFIRMED))

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證選擇已合併時不寫入並說明 */
    @Test
    fun send_選擇已合併_拒絕() = testDetail {
        // Given
        load(order)

        // When
        send(OrderDetailIntent.StatusSelected(OrderStatus.MERGED)) {
            copy(notice = OrderDetailNotice.MERGED_STATUS_REJECTED)
        }

        // Then
        send(OrderDetailIntent.NoticeDismissed) { copy(notice = null) }
        assertEquals(emptyList(), edits.calls)
    }

    // spectra-scenario: order-write-ordering / Changing the status of an order that was merged in another window
    /** 驗證訂單已在別處合併時沒有儲存，顯示目前的內容並說明 */
    @Test
    fun send_訂單已在別處合併_顯示目前內容() = testDetail {
        // Given
        load(order)
        val merged = order.copy(status = OrderStatus.MERGED)
        val detail = merged.toDetailData(numericCollator)
        edits.updateResult = PersistenceResult.Success(OrderUpdateOutcome.Conflict(listOf(merged)))

        // When
        send(OrderDetailIntent.StatusSelected(OrderStatus.PURCHASED)) { copy(isSaving = true) }

        // Then
        receive(StatusConflicted(detail)) {
            copy(
                isSaving = false,
                content = OrderDetailContent.Loaded(detail),
                notice = OrderDetailNotice.CHANGED_ELSEWHERE,
            )
        }
    }

    /** 驗證變更狀態時訂單已經刪除，說明沒有儲存並要求關閉 */
    @Test
    fun send_變更狀態時訂單已刪除_說明並關閉() = testDetail {
        // Given
        load(order)
        edits.updateResult = PersistenceResult.Success(OrderUpdateOutcome.Updated(emptyList()))

        // When
        send(OrderDetailIntent.StatusSelected(OrderStatus.ARRIVED)) { copy(isSaving = true) }

        // Then
        receive(StatusTargetMissing) {
            copy(isSaving = false, notice = OrderDetailNotice.REMOVED_ELSEWHERE, isClosing = true)
        }
        expectOutputs(
            OrderDetailOutput.NoticeRaised(OrderDetailNotice.REMOVED_ELSEWHERE),
            OrderDetailOutput.CloseRequested,
        )
    }

    // spectra-scenario: destructive-action-safeguard / Non-deletion write paths follow the same ordering
    /** 驗證狀態寫入失敗時內容不變並說明 */
    @Test
    fun send_狀態寫入失敗_保留內容並說明() = testDetail {
        // Given
        load(order)
        edits.updateResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        send(OrderDetailIntent.StatusSelected(OrderStatus.ARRIVED)) { copy(isSaving = true) }

        // Then
        receive(StatusUpdateFailed) { copy(isSaving = false, notice = OrderDetailNotice.STATUS_UPDATE_FAILED) }
    }

    /** 驗證寫入途中再選狀態或刪除都不會寫第二次 */
    @Test
    fun send_寫入途中再操作_只寫一次() = testDetail {
        // Given
        load(order)
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        val detail = order.copy(status = OrderStatus.ARRIVED).toDetailData(numericCollator)
        send(OrderDetailIntent.StatusSelected(OrderStatus.ARRIVED)) { copy(isSaving = true) }

        // When
        send(OrderDetailIntent.StatusSelected(OrderStatus.PURCHASED))
        send(OrderDetailIntent.DeleteTapped)
        gate.complete(Unit)

        // Then
        receive(StatusUpdated(detail)) { copy(isSaving = false, content = OrderDetailContent.Loaded(detail)) }
        assertEquals(1, edits.calls.size)
    }

    /** 驗證送出狀態變更後同一輪關閉仍寫入一次 */
    @Test
    fun close_送出狀態後立刻關閉_仍寫入一次() = runTest {
        // Given
        val store = openStore(makeTestRuntime())

        // When
        store.send(OrderDetailIntent.StatusSelected(OrderStatus.ARRIVED))
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, edits.calls.size)
        assertEquals(
            OrderStatus.ARRIVED,
            edits.stored
                .getValue("A")
                .order.status,
        )
    }

    /** 驗證關閉後才失敗的寫入計一次 */
    @Test
    fun close_寫入在關閉後失敗_計一次() = runTest {
        // Given
        val runtime = makeTestRuntime()
        val store = openStore(runtime)
        edits.updateResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        store.send(OrderDetailIntent.StatusSelected(OrderStatus.ARRIVED))
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
    }

    /** 驗證確認後刪除訂單並要求關閉 */
    @Test
    fun send_確認刪除_刪除並要求關閉() = testDetail {
        // Given
        load(order)
        send(OrderDetailIntent.DeleteTapped) { copy(isConfirmingDeletion = true) }

        // When
        send(OrderDetailIntent.DeletionConfirmed) { copy(isConfirmingDeletion = false, isSaving = true) }

        // Then
        receive(OrderDeleted) { copy(isSaving = false, isClosing = true) }
        expectOutputs(OrderDetailOutput.CloseRequested)
        assertEquals(listOf(listOf<Any>("removeOrder", "A")), edits.calls)
    }

    /** 驗證放棄刪除後不寫入 */
    @Test
    fun send_放棄刪除_不寫入() = testDetail {
        // Given
        load(order)
        send(OrderDetailIntent.DeleteTapped) { copy(isConfirmingDeletion = true) }

        // When
        send(OrderDetailIntent.DeletionDismissed) { copy(isConfirmingDeletion = false) }
        send(OrderDetailIntent.DeletionConfirmed)

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    // spectra-scenario: destructive-action-safeguard / Failed deletion leaves the item visible
    /** 驗證刪除失敗時保留內容、說明，而且可以再刪一次 */
    @Test
    fun send_刪除失敗_保留內容並可重試() = testDetail {
        // Given
        load(order)
        edits.removeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(OrderDetailIntent.DeleteTapped) { copy(isConfirmingDeletion = true) }

        // When
        send(OrderDetailIntent.DeletionConfirmed) { copy(isConfirmingDeletion = false, isSaving = true) }

        // Then
        receive(DeletionFailed) { copy(isSaving = false, notice = OrderDetailNotice.DELETE_FAILED) }
        send(OrderDetailIntent.DeleteTapped) { copy(isConfirmingDeletion = true) }
    }

    /** 驗證刪除途中再按確認不會刪第二次 */
    @Test
    fun send_刪除途中再操作_只刪一次() = testDetail {
        // Given
        load(order)
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        send(OrderDetailIntent.DeleteTapped) { copy(isConfirmingDeletion = true) }
        send(OrderDetailIntent.DeletionConfirmed) { copy(isConfirmingDeletion = false, isSaving = true) }

        // When
        send(OrderDetailIntent.DeleteTapped)
        send(OrderDetailIntent.DeletionConfirmed)
        gate.complete(Unit)

        // Then
        receive(OrderDeleted) { copy(isSaving = false, isClosing = true) }
        expectOutputs(OrderDetailOutput.CloseRequested)
        assertEquals(1, edits.calls.size)
    }

    // spectra-scenario: order-merge / Entry from the order detail page
    /** 驗證編輯與合併各要求開啟對應的畫面，不寫入 */
    @Test
    fun send_編輯與合併_要求開啟畫面() = testDetail {
        // Given
        load(order)

        // When / Then
        send(OrderDetailIntent.EditTapped)
        expectOutputs(OrderDetailOutput.Navigate(Destination.OrderForm(OrderEditSeed.Existing("A"))))
        send(OrderDetailIntent.MergeTapped)
        expectOutputs(OrderDetailOutput.Navigate(Destination.OrderMerge("A")))
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證不能合併的訂單按合併沒有作用 */
    @Test
    fun send_已取消訂單按合併_沒有作用() = testDetail {
        // Given
        load(order.copy(status = OrderStatus.CANCELLED))

        // When
        send(OrderDetailIntent.MergeTapped)

        // Then
        expectOutputs()
    }

    /** 驗證還沒讀到訂單時所有操作都沒有作用 */
    @Test
    fun send_還沒有內容時操作_沒有作用() = testDetail {
        // Given
        send(Started)

        // When
        send(OrderDetailIntent.StatusSelected(OrderStatus.ARRIVED))
        send(OrderDetailIntent.DeleteTapped)
        send(OrderDetailIntent.EditTapped)
        send(OrderDetailIntent.MergeTapped)

        // Then
        expectOutputs()
        assertEquals(emptyList(), edits.calls)
    }

    /**
     * 以窮舉方式測試詳情的 reducer
     *
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testDetail(body: suspend DetailTester.() -> Unit): TestResult = testStore(
        makeReducer = { OrderDetailReducer("A", source, OrderDetailEffects("A", edits, numericCollator)) },
        runningEffects = setOf(OrderDetailEffectKey.OBSERVE_ORDERS),
        body = body,
    )

    /**
     * 開始讀取並讀到訂單 `A`，同時保存它供寫入使用
     *
     * @param loaded 讀到的訂單，編號是 `A`
     */
    private fun DetailTester.load(loaded: LedgerOrder) {
        edits.storeOrders(loaded)
        send(Started)
        source.succeed(listOf(loaded))
        receive(OrdersReceived(listOf(loaded)))
        val detail = loaded.toDetailData(numericCollator)
        receive(DetailBuilt(detail)) { copy(content = OrderDetailContent.Loaded(detail)) }
    }

    /**
     * 以公開的工廠建立 Store 並讀到 [order]
     *
     * @param runtime 執行環境
     * @return 已經顯示訂單的 Store
     */
    private fun TestScope.openStore(
        runtime: StoreRuntime,
    ): Store<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
        edits.storeOrders(order)
        val store = makeOrderDetailStore(runtime, "A", source, edits, numericCollator)
        source.succeed(listOf(order))
        testScheduler.runCurrent()
        return store
    }
}
