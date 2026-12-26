@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.lookups.FakeLookupEdits
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.ExperimentalCoroutinesApi

/** 測試費用項目管理的清單：讀取、重試、刪除與失敗通知 */
class FeeItemManagementStoreTest {

    /** 由測試決定結果的主檔操作；每個測試各有一個 */
    private val edits = FakeLookupEdits(feeCatalog)

    /** 由測試送出結果的主檔查詢；每個測試各有一個 */
    private val lookups = FakeLedgerQuerySource<LookupCatalogReadResult>()

    /** 尚未讀取時的狀態 */
    private val unloaded = loadedState(LookupCatalog()).copy(hasLoaded = false)

    /** 送出開始的意圖後一直執行的副作用 */
    private val observing = setOf(FeeItemEffectKey.OBSERVE_CATALOG)

    /** 驗證開始讀取後清單依名稱排序，比例保存小數、固定金額保存新台幣 */
    @Test
    fun send_開始讀取_清單依名稱排序() = testFeeItems(
        edits = edits,
        initial = unloaded,
        lookups = lookups,
        runningEffects = observing,
    ) {
        // Given
        val catalog = LookupCatalog(feeItems = listOf(shippingFee, packagingFee, platformFee))
        lookups.succeed(readResult(catalog))

        // When
        send(Started)

        // Then
        receive(CatalogReceived(readResult(catalog))) {
            copy(
                items = listOf(
                    FeeItemRow("包材費", FeeCalculation.FIXED_AMOUNT, "30"),
                    FeeItemRow("平台手續費", FeeCalculation.RATE, "0.05"),
                    FeeItemRow("運費", FeeCalculation.FIXED_AMOUNT, "15"),
                ),
                hasLoaded = true,
                catalog = catalog,
            )
        }
    }

    // spectra-scenario: lookup-management / Empty fee item list
    /** 驗證讀到沒有費用項目的主檔時清單是空的，而且已經讀到 */
    @Test
    fun send_目錄沒有費用項目_清單為空且已讀到() = testFeeItems(
        edits = edits,
        initial = unloaded,
        lookups = lookups,
        runningEffects = observing,
    ) {
        // Given
        lookups.succeed(LookupCatalogReadResult(LookupCatalog(), emptyMap()))

        // When
        send(Started)

        // Then
        receive(CatalogReceived(readResult(LookupCatalog()))) { copy(hasLoaded = true) }
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /** 驗證費用項目讀取失敗時標示失敗並留下紀錄，之後讀取成功才清掉；讀過之後再失敗時清單保留 */
    @Test
    fun results_費用項目讀取失敗後成功_失敗標示保留到成功() = testFeeItems(
        edits = edits,
        initial = unloaded,
        lookups = lookups,
        runningEffects = observing,
    ) {
        // Given
        val failed = LookupCatalogReadResult(
            LookupCatalog(),
            mapOf(LookupCatalogKind.FEE_ITEM to PersistenceFailure.DatabaseUnavailable),
        )
        lookups.succeed(failed)
        send(Started)
        receive(CatalogReceived(failed)) { copy(hasLoadFailed = true) }
        expectFault(
            StoreFaultKind.LOAD_FAILED,
            detail = "RecordingReducer：OBSERVE_CATALOG，FEE_ITEM，DatabaseUnavailable",
        )

        // When
        lookups.succeed(readResult(feeCatalog))

        // Then
        receive(CatalogReceived(readResult(feeCatalog))) { loadedState() }

        // When
        lookups.succeed(failed)

        // Then
        receive(CatalogReceived(failed)) { copy(hasLoadFailed = true) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 驗證其他種類讀取失敗不影響費用項目，整個查詢失敗時保留已顯示的清單 */
    @Test
    fun results_其他種類失敗與整個查詢失敗_清單保留() = testFeeItems(
        edits = edits,
        initial = unloaded,
        lookups = lookups,
        runningEffects = observing,
    ) {
        // Given
        val otherFailed = LookupCatalogReadResult(
            feeCatalog,
            mapOf(LookupCatalogKind.CATEGORY to PersistenceFailure.DatabaseUnavailable),
        )
        lookups.succeed(otherFailed)
        send(Started)
        receive(CatalogReceived(otherFailed)) { loadedState() }

        // When
        lookups.fail()

        // Then
        receive(CatalogLoadFailed) { copy(hasLoadFailed = true) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 驗證要求重試時讓查詢重新讀取 */
    @Test
    fun send_要求重試_查詢重新讀取() = testFeeItems(edits = edits, lookups = lookups) {
        // Given / When
        send(FeeItemManagementIntent.RetryRequested)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, lookups.reloadCount)
    }

    /** 驗證要求刪除時先詢問，取消後不寫入 */
    @Test
    fun send_要求刪除後取消_不寫入() = testFeeItems(edits) {
        // Given
        send(FeeItemManagementIntent.DeleteButtonTapped("包材費")) { copy(deletionCandidate = "包材費") }

        // When
        send(FeeItemManagementIntent.DeletionCancelled) { copy(deletionCandidate = null) }
        send(FeeItemManagementIntent.DeletionConfirmed)

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證確認刪除後寫入一次，清單由查詢的訂閱更新 */
    @Test
    fun send_確認刪除_寫入一次() = testFeeItems(edits) {
        // Given
        send(FeeItemManagementIntent.DeleteButtonTapped("包材費")) { copy(deletionCandidate = "包材費") }

        // When
        send(FeeItemManagementIntent.DeletionConfirmed) { copy(deletionCandidate = null) }

        // Then
        receive(DeletionSucceeded)
        assertEquals(listOf(listOf<Any>("removeFeeItem", "包材費")), edits.calls)
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    // spectra-scenario: lookup-management / Dismissing a failure notice clears it
    /** 驗證刪除失敗時清單不變並通知，關閉通知後清掉 */
    @Test
    fun send_刪除失敗_清單不變並通知() = testFeeItems(edits) {
        // Given
        edits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(FeeItemManagementIntent.DeleteButtonTapped("包材費")) { copy(deletionCandidate = "包材費") }

        // When
        send(FeeItemManagementIntent.DeletionConfirmed) { copy(deletionCandidate = null) }

        // Then
        receive(DeletionFailed) { copy(notice = FeeItemNotice.DELETE_FAILED) }
        send(FeeItemManagementIntent.NoticeDismissed) { copy(notice = null) }
    }

    /** 驗證表單開著時刪除失敗的通知保留在狀態裡，關閉表單後仍在 */
    @Test
    fun send_表單開著時刪除失敗_通知保留到表單關閉() = testFeeItems(edits) {
        // Given
        edits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(FeeItemManagementIntent.DeleteButtonTapped("包材費")) { copy(deletionCandidate = "包材費") }
        send(FeeItemManagementIntent.DeletionConfirmed) { copy(deletionCandidate = null) }
        openAddingForm()

        // When
        receive(DeletionFailed) { copy(notice = FeeItemNotice.DELETE_FAILED) }

        // Then
        send(FeeItemManagementIntent.CancelButtonTapped) { copy(form = null) }
    }

    /** 驗證正在顯示的通知不被之後的失敗蓋掉 */
    @Test
    fun send_通知顯示中又失敗_保留原本那一則() = testFeeItems(
        edits = edits,
        initial = loadedState().copy(notice = FeeItemNotice.CANNOT_OPEN),
    ) {
        // Given
        edits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(FeeItemManagementIntent.DeleteButtonTapped("包材費")) { copy(deletionCandidate = "包材費") }

        // When
        send(FeeItemManagementIntent.DeletionConfirmed) { copy(deletionCandidate = null) }

        // Then
        receive(DeletionFailed)
    }

    /** 驗證表單開著、通知還沒顯示時，之後的失敗也不蓋掉它 */
    @Test
    fun send_通知等待顯示時又失敗_保留原本那一則() = testFeeItems(
        edits = edits,
        initial = loadedState().copy(notice = FeeItemNotice.CANNOT_OPEN),
    ) {
        // Given
        edits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(FeeItemManagementIntent.DeleteButtonTapped("包材費")) { copy(deletionCandidate = "包材費") }
        send(FeeItemManagementIntent.DeletionConfirmed) { copy(deletionCandidate = null) }

        // When
        openAddingForm()

        // Then
        receive(DeletionFailed)
    }

    /** 驗證刪除確認開著時不開啟表單、不讀取，也不換成另一個要刪除的項目 */
    @Test
    fun send_刪除確認開著時再操作_忽略() = testFeeItems(edits) {
        // Given
        send(FeeItemManagementIntent.DeleteButtonTapped("包材費")) { copy(deletionCandidate = "包材費") }

        // When
        send(FeeItemManagementIntent.AddButtonTapped)
        send(FeeItemManagementIntent.EditButtonTapped("運費"))
        send(FeeItemManagementIntent.DeleteButtonTapped("運費"))

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證表單開著時不接受刪除與另一次開啟表單 */
    @Test
    fun send_表單開著時刪除或再開表單_忽略() = testFeeItems(edits) {
        // Given
        openAddingForm()

        // When
        send(FeeItemManagementIntent.DeleteButtonTapped("包材費"))
        send(FeeItemManagementIntent.AddButtonTapped)
        send(FeeItemManagementIntent.EditButtonTapped("包材費"))

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), edits.calls)
    }
}
