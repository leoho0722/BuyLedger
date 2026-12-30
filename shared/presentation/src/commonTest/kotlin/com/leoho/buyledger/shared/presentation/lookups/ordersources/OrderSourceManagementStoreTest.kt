@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.lookups.FakeLookupEdits
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice
import com.leoho.buyledger.shared.presentation.lookups.emptyLookupAddForm
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試訂單來源管理的清單、新增表單、刪除與失敗通知 */
class OrderSourceManagementStoreTest {

    /** 由測試決定結果的主檔操作；每個測試各有一個 */
    private val edits = FakeLookupEdits(sourceCatalog)

    /** 由測試送出結果的主檔查詢；每個測試各有一個 */
    private val lookups = FakeLedgerQuerySource<LookupCatalogReadResult>()

    /** 尚未讀取時的狀態 */
    private val unloaded = loadedSources().copy(content = OrderSourceManagementContent.Loading)

    /** 讀到過 [sourceCatalog]、最近一次讀取失敗的清單 */
    private val refreshFailed =
        OrderSourceManagementContent.Loaded(sourceCatalog.orderSourceNames, isRefreshFailed = true)

    /** 送出開始的意圖後一直執行的副作用 */
    private val observing = setOf(OrderSourceEffectKey.OBSERVE_CATALOG)

    /** 沒有任何輸入的新增表單 */
    private val emptyAddition = emptyLookupAddForm(hasClassification = false)

    /** 驗證開始讀取後清單依主檔讀到的順序 */
    @Test
    fun send_開始讀取_清單依主檔順序() = testOrderSources(
        edits = edits,
        initial = unloaded,
        lookups = lookups,
        runningEffects = observing,
    ) {
        // Given
        lookups.succeed(sourceReadResult(sourceCatalog))

        // When
        send(Started)

        // Then
        receive(CatalogReceived(sourceReadResult(sourceCatalog))) {
            copy(content = OrderSourceManagementContent.Loaded(listOf("Shop", "Insta"), isRefreshFailed = false))
        }
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /** 驗證訂單來源讀取失敗時標示失敗並留下紀錄，之後讀取成功才清掉 */
    @Test
    fun results_訂單來源讀取失敗後成功_失敗標示保留到成功() = testOrderSources(
        edits = edits,
        initial = unloaded,
        lookups = lookups,
        runningEffects = observing,
    ) {
        // Given
        val failed = LookupCatalogReadResult(
            LookupCatalog(),
            mapOf(LookupCatalogKind.ORDER_SOURCE to PersistenceFailure.DatabaseUnavailable),
        )
        lookups.succeed(failed)
        send(Started)
        receive(CatalogReceived(failed)) { copy(content = OrderSourceManagementContent.Failed) }
        expectFault(
            StoreFaultKind.LOAD_FAILED,
            detail = "RecordingReducer：OBSERVE_CATALOG，ORDER_SOURCE，DatabaseUnavailable",
        )

        // When
        lookups.succeed(sourceReadResult(sourceCatalog))

        // Then
        receive(CatalogReceived(sourceReadResult(sourceCatalog))) { loadedSources() }
    }

    /** 驗證已經有清單時只有訂單來源讀取失敗，保留清單並標示失敗 */
    @Test
    fun results_有清單後訂單來源讀取失敗_保留清單() = testOrderSources(
        edits = edits,
        initial = unloaded,
        lookups = lookups,
        runningEffects = observing,
    ) {
        // Given
        lookups.succeed(sourceReadResult(sourceCatalog))
        send(Started)
        receive(CatalogReceived(sourceReadResult(sourceCatalog))) { loadedSources() }

        // When
        val failed = LookupCatalogReadResult(
            LookupCatalog(),
            mapOf(LookupCatalogKind.ORDER_SOURCE to PersistenceFailure.DatabaseUnavailable),
        )
        lookups.succeed(failed)

        // Then
        receive(CatalogReceived(failed)) { copy(content = refreshFailed) }
        expectFault(
            StoreFaultKind.LOAD_FAILED,
            detail = "RecordingReducer：OBSERVE_CATALOG，ORDER_SOURCE，DatabaseUnavailable",
        )
    }

    /** 驗證其他種類讀取失敗不影響清單，整個查詢失敗時保留已顯示的清單 */
    @Test
    fun results_其他種類失敗與整個查詢失敗_清單保留() = testOrderSources(
        edits = edits,
        initial = unloaded,
        lookups = lookups,
        runningEffects = observing,
    ) {
        // Given
        val otherFailed = LookupCatalogReadResult(
            sourceCatalog,
            mapOf(LookupCatalogKind.FEE_ITEM to PersistenceFailure.DatabaseUnavailable),
        )
        lookups.succeed(otherFailed)
        send(Started)
        receive(CatalogReceived(otherFailed)) { loadedSources() }

        // When
        lookups.fail()

        // Then
        receive(CatalogLoadFailed) { copy(content = refreshFailed) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 驗證要求重試時讓查詢重新讀取 */
    @Test
    fun send_要求重試_查詢重新讀取() = testOrderSources(edits = edits, lookups = lookups) {
        // Given / When
        send(OrderSourceManagementIntent.RetryRequested)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, lookups.reloadCount)
    }

    // spectra-scenario: lookup-management / Add a lookup item
    /** 驗證新增時名稱去掉頭尾空白後寫入一次並關閉表單 */
    @Test
    fun send_新增名稱含前後空白_寫入修剪後名稱() = testOrderSources(edits) {
        // Given
        openAdding()
        sendToAddForm(OrderSourceManagementIntent.NameChanged(" 蝦皮 ")) { copy(name = " 蝦皮 ") }

        // When
        sendToAddForm(OrderSourceManagementIntent.SaveTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val addition = LookupItemAddition("蝦皮", PaymentMethodFlags(isCardless = false, isBankTransfer = false))
        assertEquals(listOf(listOf<Any>("addItem", LookupKind.ORDER_SOURCE, addition)), edits.calls)
    }

    /** 驗證名稱空白時不能送出，表單保持開啟 */
    @Test
    fun send_新增名稱為空白_表單保持開啟() = testOrderSources(edits) {
        // Given
        openAdding()
        sendToAddForm(OrderSourceManagementIntent.NameChanged("  ")) { copy(name = "  ") }

        // When
        sendToAddForm(OrderSourceManagementIntent.SaveTapped)

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證新增失敗時保留輸入，可以再送出 */
    @Test
    fun send_新增寫入失敗_保留輸入並可再送() = testOrderSources(edits) {
        // Given
        edits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        openAdding()
        sendToAddForm(OrderSourceManagementIntent.NameChanged("蝦皮")) { copy(name = "蝦皮") }
        sendToAddForm(OrderSourceManagementIntent.SaveTapped) { copy(isSaving = true) }
        val kept = emptyAddition.copy(name = "蝦皮", problem = LookupFormProblem.SAVE_FAILED)
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) { copy(form = OrderSourceManagementForm.Add(kept)) }

        // When
        edits.catalogResult = null
        sendToAddForm(OrderSourceManagementIntent.SaveTapped) { copy(isSaving = true, problem = null) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(2, edits.calls.size)
    }

    /** 驗證新增途中不能再送出、改名或關閉，只寫入一次 */
    @Test
    fun send_新增途中再操作_只寫入一次() = testOrderSources(edits) {
        // Given
        openAdding()
        sendToAddForm(OrderSourceManagementIntent.NameChanged("蝦皮")) { copy(name = "蝦皮") }
        sendToAddForm(OrderSourceManagementIntent.SaveTapped) { copy(isSaving = true) }

        // When
        sendToAddForm(OrderSourceManagementIntent.SaveTapped)
        sendToAddForm(OrderSourceManagementIntent.NameChanged("其他"))
        sendToAddForm(OrderSourceManagementIntent.CancelTapped)
        sendToAddForm(OrderSourceManagementIntent.DiscardConfirmed)

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(1, edits.calls.size)
    }

    /** 驗證有輸入時關閉新增表單要先確認，可以繼續編輯或捨棄 */
    @Test
    fun send_取消新增表單_有輸入時先確認() = testOrderSources(edits) {
        // Given
        openAdding()
        send(OrderSourceManagementIntent.CancelTapped) { copy(form = null) }
        openAdding()
        sendToAddForm(OrderSourceManagementIntent.NameChanged("蝦皮")) { copy(name = "蝦皮") }

        // When / Then
        sendToAddForm(OrderSourceManagementIntent.CancelTapped) { copy(isDiscardConfirmationPresented = true) }
        sendToAddForm(OrderSourceManagementIntent.DiscardCancelled) { copy(isDiscardConfirmationPresented = false) }
        sendToAddForm(OrderSourceManagementIntent.CancelTapped) { copy(isDiscardConfirmationPresented = true) }
        send(OrderSourceManagementIntent.DiscardConfirmed) { copy(form = null) }
    }

    // spectra-scenario: lookup-management / Delete a lookup item
    /** 驗證取消刪除不寫入，確認後寫入一次 */
    @Test
    fun send_刪除確認_取消不寫入確認後寫入一次() = testOrderSources(edits) {
        // Given
        send(OrderSourceManagementIntent.DeleteTapped("Insta")) { copy(deletionCandidate = "Insta") }
        send(OrderSourceManagementIntent.DeleteCancelled) { copy(deletionCandidate = null) }
        send(OrderSourceManagementIntent.DeleteConfirmed)
        send(OrderSourceManagementIntent.DeleteTapped("Insta")) { copy(deletionCandidate = "Insta") }

        // When
        send(OrderSourceManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }

        // Then
        receive(DeleteSucceeded)
        assertEquals(listOf(listOf<Any>("removeItem", LookupKind.ORDER_SOURCE, "Insta")), edits.calls)
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    // spectra-scenario: lookup-management / Dismissing a failure notice clears it
    /** 驗證刪除失敗時清單不變並通知，關閉通知後清掉 */
    @Test
    fun send_刪除失敗_清單不變並通知() = testOrderSources(edits) {
        // Given
        edits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(OrderSourceManagementIntent.DeleteTapped("Insta")) { copy(deletionCandidate = "Insta") }

        // When
        send(OrderSourceManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }

        // Then
        receive(DeleteFailed) { copy(notice = LookupNotice.DELETE_FAILED) }
        send(OrderSourceManagementIntent.NoticeDismissed) { copy(notice = null) }
    }

    /** 驗證正在顯示的通知，以及表單開著時等待顯示的通知，都不被之後的失敗蓋掉 */
    @Test
    fun send_已有通知時又失敗_保留原本那一則() = testOrderSources(
        edits = edits,
        initial = loadedSources().copy(notice = LookupNotice.OPEN_FAILED),
    ) {
        // Given
        edits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(OrderSourceManagementIntent.DeleteTapped("Insta")) { copy(deletionCandidate = "Insta") }
        send(OrderSourceManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }

        // When / Then
        receive(DeleteFailed)
        send(OrderSourceManagementIntent.DeleteTapped("Insta")) { copy(deletionCandidate = "Insta") }
        send(OrderSourceManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }
        openAdding()
        receive(DeleteFailed)
        send(OrderSourceManagementIntent.CancelTapped) { copy(form = null) }
    }

    /** 驗證刪除確認開著時不開啟表單、不讀取，也不換成另一個要刪除的項目 */
    @Test
    fun send_刪除確認開著時再操作_忽略() = testOrderSources(edits) {
        // Given
        send(OrderSourceManagementIntent.DeleteTapped("Insta")) { copy(deletionCandidate = "Insta") }

        // When
        send(OrderSourceManagementIntent.AddTapped)
        send(OrderSourceManagementIntent.EditTapped("Shop"))
        send(OrderSourceManagementIntent.DeleteTapped("Shop"))

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證任一種編輯需要的主檔讀不到時通知無法開啟，訂單來源已經不在時通知已刪除 */
    @Test
    fun send_開啟時讀不到或已刪除_顯示通知() = testOrderSources(edits) {
        // Given
        val failed = LookupCatalogReadResult(
            sourceCatalog,
            mapOf(LookupCatalogKind.PAYMENT_METHOD to PersistenceFailure.DatabaseUnavailable),
        )
        edits.readResult = failed
        send(OrderSourceManagementIntent.EditTapped("Shop"))
        receive(EditCatalogReceived("Shop", failed)) { copy(notice = LookupNotice.OPEN_FAILED) }
        expectFault(StoreFaultKind.LOAD_FAILED)
        send(OrderSourceManagementIntent.NoticeDismissed) { copy(notice = null) }

        // When
        edits.readResult = sourceReadResult(LookupCatalog())
        send(OrderSourceManagementIntent.EditTapped("Shop"))

        // Then
        receive(EditCatalogReceived("Shop", sourceReadResult(LookupCatalog()))) {
            copy(notice = LookupNotice.REMOVED_ELSEWHERE)
        }
    }

    /** 驗證讀取途中改點另一個訂單來源時只讀取並開啟最後點的 */
    @Test
    fun send_讀取途中改點另一項_只開啟最後點的() = testOrderSources(edits) {
        // Given
        send(OrderSourceManagementIntent.EditTapped("Shop"))

        // When
        send(OrderSourceManagementIntent.EditTapped("Insta"))

        // Then
        receive(EditCatalogReceived("Insta", sourceReadResult(sourceCatalog))) { editingSources(insta) }
        assertEquals(listOf(listOf<Any>("fetchCurrentCatalog")), edits.calls)
    }

    /**
     * 開啟新增表單
     *
     * @receiver 測試工具
     */
    private fun OrderSourceTester.openAdding() {
        send(OrderSourceManagementIntent.AddTapped) { copy(form = OrderSourceManagementForm.Add(emptyAddition)) }
    }

    /**
     * 送出意圖並說明新增表單的變化
     *
     * @receiver 測試工具
     * @param intent 要送出的意圖
     * @param change 由目前的表單算出預期的表單；不傳代表不變
     * @throws ClassCastException 開啟的不是新增表單時
     */
    private fun OrderSourceTester.sendToAddForm(
        intent: OrderSourceManagementIntent,
        change: LookupAddForm.() -> LookupAddForm = { this },
    ) {
        send(intent) {
            copy(form = OrderSourceManagementForm.Add((form as OrderSourceManagementForm.Add).form.change()))
        }
    }
}
