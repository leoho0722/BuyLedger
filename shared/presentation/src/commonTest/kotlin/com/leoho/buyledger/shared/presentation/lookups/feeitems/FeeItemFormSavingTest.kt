@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.FeeItemRejection
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.lookups.FakeLookupEdits
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runTest

/** 測試費用項目表單的開啟、存檔結果、衝突與關閉 */
class FeeItemFormSavingTest {

    /** 由測試決定結果的主檔操作；每個測試各有一個 */
    private val edits = FakeLookupEdits(feeCatalog)

    /** 由測試送出結果的主檔查詢；每個測試各有一個 */
    private val lookups = FakeLedgerQuerySource<LookupCatalogReadResult>()

    /** 送出開始的意圖後一直執行的副作用 */
    private val observing = setOf(FeeItemEffectKey.OBSERVE_CATALOG)

    /** 別處新增了郵資的主檔 */
    private val postageCatalog = feeCatalog.copy(
        feeItems = feeCatalog.feeItems + makeFeeItemFixture("郵資", FeeCalculation.FIXED_AMOUNT, "20"),
    )

    /** 運費改名後的內容 */
    private val renamedShipping = shippingFee.copy(name = "郵資")

    /** 打開運費並改名後的狀態 */
    private val editingShipping =
        loadedState().copy(form = editingFeeItemForm(shippingFee, feeCatalog).copy(name = "郵資"))

    /** 驗證讀取途中改點另一個費用項目時只讀取並開啟最後點的 */
    @Test
    fun send_讀取途中改點另一項_只開啟最後點的() = testFeeItems(edits) {
        // Given
        send(FeeItemManagementIntent.EditButtonTapped("包材費"))

        // When
        send(FeeItemManagementIntent.EditButtonTapped("運費"))

        // Then
        receive(EditCatalogReceived("運費", readResult(feeCatalog))) {
            copy(form = editingFeeItemForm(shippingFee, feeCatalog))
        }
        assertEquals(listOf(listOf<Any>("fetchCurrentCatalog")), edits.calls)
    }

    /** 驗證讀取途中開啟新增表單時忽略讀取結果 */
    @Test
    fun send_讀取途中開新增表單_不讀取編輯內容() = testFeeItems(edits) {
        // Given
        send(FeeItemManagementIntent.EditButtonTapped("包材費"))

        // When
        openAddingForm()

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證開啟時讀到的主檔已經沒有這個項目或讀不到費用項目時改顯示通知 */
    @Test
    fun send_開啟時項目不在或讀不到_顯示通知() = testFeeItems(edits) {
        // Given
        edits.catalog = LookupCatalog()
        send(FeeItemManagementIntent.EditButtonTapped("包材費"))
        receive(EditCatalogReceived("包材費", readResult(LookupCatalog()))) {
            copy(notice = FeeItemNotice.REMOVED_ELSEWHERE)
        }
        send(FeeItemManagementIntent.NoticeDismissed) { copy(notice = null) }

        // When
        val failed = LookupCatalogReadResult(
            LookupCatalog(),
            mapOf(LookupCatalogKind.FEE_ITEM to PersistenceFailure.DatabaseUnavailable),
        )
        edits.readResult = failed
        send(FeeItemManagementIntent.EditButtonTapped("包材費"))

        // Then
        receive(EditCatalogReceived("包材費", failed)) { copy(notice = FeeItemNotice.CANNOT_OPEN) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    // spectra-scenario: shared-presentation-store / A failed write on an open form
    /** 驗證寫入失敗時保留輸入並可以再送出 */
    @Test
    fun send_寫入失敗_保留輸入並可再送() = testFeeItems(edits, editingShipping) {
        // Given
        edits.feeItemResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }
        receive(SaveFailed) { copy(form = form!!.copy(isSaving = false, problem = LookupFormProblem.SAVE_FAILED)) }

        // When
        edits.feeItemResult = null
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true, problem = null) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val write = listOf<Any>("updateFeeItem", shippingFee, renamedShipping, FeeItemCollisionPolicy.REFUSE)
        assertEquals(listOf(write, write), edits.calls)
    }

    /** 驗證寫入時才被業務規則拒絕的原因顯示在表單上 */
    @Test
    fun send_寫入時被拒絕_表單顯示原因() = testFeeItems(edits, editingShipping) {
        // Given
        val rejection = FeeItemRejection.CalculationLocked(listOf("蝦皮"))
        edits.feeItemResult = PersistenceResult.Success(FeeItemWriteOutcome.Rejected(rejection))

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        val shown = FeeItemFormRejection.CalculationLocked(listOf("蝦皮"))
        receive(SaveRejected(shown)) { copy(form = form!!.copy(isSaving = false, rejection = shown)) }
    }

    /** 驗證表單開著時別處新增同名項目，存檔被拒絕後以最新主檔重新判斷，再送出時詢問合併 */
    @Test
    fun send_改名被拒絕後讀到同名項目_再送出時詢問合併() =
        testFeeItems(edits, editingShipping, lookups, observing) {
            // Given
            val rejected = FeeItemWriteOutcome.Rejected(FeeItemRejection.NameAlreadyUsed)
            edits.feeItemResult = PersistenceResult.Success(rejected)
            send(Started)
            sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }
            receive(SaveRejected(FeeItemFormRejection.NameAlreadyUsed)) {
                copy(form = form!!.copy(isSaving = false, rejection = FeeItemFormRejection.NameAlreadyUsed))
            }

            // When
            receiveCatalog(postageCatalog)
            sendToForm(FeeItemManagementIntent.SaveButtonTapped) {
                copy(rejection = null, isMergeConfirmationPresented = true)
            }

            // Then
            edits.feeItemResult = null
            sendToForm(FeeItemManagementIntent.MergeKeepingExistingConfirmed) {
                copy(isMergeConfirmationPresented = false, isSaving = true)
            }
            receive(SaveSucceeded) { copy(form = null) }
            val policy = FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING
            assertEquals(listOf<Any>("updateFeeItem", shippingFee, renamedShipping, policy), edits.calls.last())
        }

    /** 驗證新增表單開著時，名稱有沒有被使用以最新主檔判斷 */
    @Test
    fun send_新增表單開著時主檔改變_以最新主檔判斷撞名() =
        testFeeItems(edits, lookups = lookups, runningEffects = observing) {
            // Given
            send(Started)
            openAddingForm()
            sendToForm(FeeItemManagementIntent.NameChanged("郵資")) { copy(name = "郵資") }

            // When
            receiveCatalog(postageCatalog)
            sendToForm(FeeItemManagementIntent.SaveButtonTapped) {
                copy(rejection = FeeItemFormRejection.NameAlreadyUsed)
            }
            assertEquals(emptyList(), edits.calls)
            receiveCatalog(feeCatalog)
            sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(rejection = null, isSaving = true) }

            // Then
            receive(SaveSucceeded) { copy(form = null) }
            val added = makeFeeItemFixture("郵資", FeeCalculation.FIXED_AMOUNT, "0")
            assertEquals(listOf(listOf<Any>("addFeeItem", added)), edits.calls)
        }

    // spectra-scenario: shared-presentation-store / Loading the current content after a conflict
    /** 驗證衝突後保留輸入且不能再送出，載入最新內容後改名寫入時保留別處改過的費率 */
    @Test
    fun send_衝突後載入最新內容再改名_保留別處改過的費率() {
        val changed = platformFee.copy(defaultValue = decimal("0.06"))
        val latest = feeCatalog.copy(feeItems = listOf(packagingFee, changed, shippingFee))
        val editing = loadedState().copy(form = editingFeeItemForm(platformFee, feeCatalog).copy(name = "平台費用"))
        testFeeItems(edits, editing) {
            // Given
            edits.feeItemResult = PersistenceResult.Success(FeeItemWriteOutcome.Conflict(changed))
            sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }
            receive(SaveConflicted(isRemoved = false)) {
                copy(form = form!!.copy(isSaving = false, problem = LookupFormProblem.CHANGED_ELSEWHERE))
            }
            sendToForm(FeeItemManagementIntent.SaveButtonTapped)
            assertEquals(1, edits.calls.size)

            // When
            edits.catalog = latest
            send(FeeItemManagementIntent.LatestContentRequested)
            receive(LatestCatalogReceived("平台手續費", readResult(latest))) {
                copy(form = editingFeeItemForm(changed, latest))
            }
            sendToForm(FeeItemManagementIntent.NameChanged("平台費用")) { copy(name = "平台費用") }
            edits.feeItemResult = null
            sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

            // Then
            receive(SaveSucceeded) { copy(form = null) }
            val renamed = changed.copy(name = "平台費用")
            assertEquals(
                listOf<Any>("updateFeeItem", changed, renamed, FeeItemCollisionPolicy.REFUSE),
                edits.calls.last(),
            )
        }
    }

    // spectra-scenario: shared-presentation-store / The record was removed
    /** 驗證儲存時項目已經刪除只能關閉表單 */
    @Test
    fun send_儲存時項目已刪除_只能關閉() = testFeeItems(edits, editingShipping) {
        // Given
        edits.feeItemResult = PersistenceResult.Success(FeeItemWriteOutcome.Conflict(current = null))
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }
        receive(SaveConflicted(isRemoved = true)) {
            copy(form = form!!.copy(isSaving = false, problem = LookupFormProblem.REMOVED_ELSEWHERE))
        }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped)
        send(FeeItemManagementIntent.LatestContentRequested)

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(1, edits.calls.size)
    }

    /** 驗證載入最新內容失敗時保留輸入可以再載入，載入時項目不在了只能關閉 */
    @Test
    fun send_載入最新內容失敗後重試_項目不在時只能關閉() {
        val conflicted = editingShipping.copy(
            form = editingShipping.form!!.copy(problem = LookupFormProblem.CHANGED_ELSEWHERE),
        )
        testFeeItems(edits, conflicted) {
            // Given
            val failed = LookupCatalogReadResult(
                LookupCatalog(),
                mapOf(LookupCatalogKind.FEE_ITEM to PersistenceFailure.DatabaseUnavailable),
            )
            edits.readResult = failed
            send(FeeItemManagementIntent.LatestContentRequested)
            receive(LatestCatalogReceived("運費", failed)) {
                copy(form = form!!.copy(problem = LookupFormProblem.RELOAD_FAILED))
            }
            expectFault(StoreFaultKind.LOAD_FAILED)

            // When
            edits.readResult = readResult(LookupCatalog())
            sendToForm(FeeItemManagementIntent.LatestContentRequested) {
                copy(problem = LookupFormProblem.CHANGED_ELSEWHERE)
            }

            // Then
            receive(LatestCatalogReceived("運費", readResult(LookupCatalog()))) {
                copy(form = form!!.copy(problem = LookupFormProblem.REMOVED_ELSEWHERE))
            }
        }
    }

    /** 驗證存檔途中不能再送出、修改或關閉，只寫入一次 */
    @Test
    fun send_存檔途中再操作_只寫入一次() = testFeeItems(edits, editingShipping) {
        // Given
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped)
        sendToForm(FeeItemManagementIntent.NameChanged("其他"))
        sendToForm(FeeItemManagementIntent.CancelButtonTapped)
        sendToForm(FeeItemManagementIntent.DiscardConfirmed)

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(1, edits.calls.size)
    }

    /** 驗證送出後同一輪關閉 Store 仍寫入一次，成功時不告知失敗 */
    @Test
    fun send_送出後立刻關閉_仍寫入一次() = runTest {
        // 不用 `StoreTester`：受測的是關閉 Store 之後的寫入
        // Given
        val runtime = makeTestRuntime()
        val store = openStore(runtime = runtime)

        // When
        store.send(FeeItemManagementIntent.SaveButtonTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, edits.calls.size)
        assertEquals(0L, runtime.lateFailureCount.value)
    }

    // spectra-scenario: shared-presentation-store / Leaving a form while the save is running
    /** 驗證關閉後寫入失敗時告知次數加一 */
    @Test
    fun send_關閉後寫入失敗_告知次數加一() = runTest {
        // 不用 `StoreTester`：受測的是關閉 Store 之後的失敗
        // Given
        edits.feeItemResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        val runtime = makeTestRuntime()
        val store = openStore(runtime = runtime)

        // When
        store.send(FeeItemManagementIntent.SaveButtonTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
    }

    /**
     * 讓查詢讀到 [catalog]，清單與開啟中的表單都換成它
     *
     * @receiver 測試工具
     * @param catalog 讀到的主檔，費用項目要已經依名稱排序
     */
    private fun FeeItemTester.receiveCatalog(catalog: LookupCatalog) {
        lookups.succeed(readResult(catalog))
        receive(CatalogReceived(readResult(catalog))) {
            loadedState(catalog).copy(form = form!!.copy(catalog = catalog))
        }
    }

    /**
     * 建立停在改名中的運費表單的 Store
     *
     * @param runtime 測試用的執行環境
     * @return 新的 Store
     */
    private fun openStore(
        runtime: StoreRuntime,
    ): Store<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> =
        Store(startingReducer(edits, editingShipping), runtime)
}
