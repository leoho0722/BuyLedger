@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import com.leoho.buyledger.shared.domain.OrderSourceRejection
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

/** 測試訂單來源編輯表單的意圖、存檔結果、合併、衝突與關閉 */
class OrderSourceEditStoreTest {

    /** 由測試決定結果的主檔操作；每個測試各有一個 */
    private val edits = FakeLookupEdits(sourceCatalog)

    /** 改名為 Store 中的狀態 */
    private val renaming = editingSources { copy(name = "Store") }

    /** 驗證各個修改意圖改到對應的輸入，讀不懂的數值忽略 */
    @Test
    fun send_修改意圖_套用到對應的輸入() = testOrderSources(edits) {
        // Given
        openEditing(edits, insta)

        // When / Then
        sendDraft(OrderSourceManagementIntent.FeeAddTapped) { addingFee(orderSourceCollator) }
        sendDraft(OrderSourceManagementIntent.FeeItemSelected("Alpha", "Gamma")) {
            selectingFeeItem("Alpha", "Gamma")
        }
        sendDraft(OrderSourceManagementIntent.FeeValueChanged("Gamma", "40")) {
            typingFee("Gamma", sourceDecimal("40"))
        }
        sendToEditForm(OrderSourceManagementIntent.FeeValueChanged("Gamma", "abc"))
        sendDraft(OrderSourceManagementIntent.FeeRemoved("Gamma")) { removingFee("Gamma") }
        sendDraft(OrderSourceManagementIntent.PaymentMethodAddTapped) { addingPaymentMethod(orderSourceCollator) }
        sendDraft(OrderSourceManagementIntent.PaymentMethodSelected("Card", "Wallet")) {
            selectingPaymentMethod("Card", "Wallet")
        }
        sendDraft(OrderSourceManagementIntent.PaymentFeeAddTapped("Wallet")) {
            addingPaymentFee(orderSourceCollator, "Wallet")
        }
        sendDraft(OrderSourceManagementIntent.PaymentFeeItemSelected("Wallet", "Alpha", "Beta")) {
            selectingPaymentFeeItem("Wallet", "Alpha", "Beta")
        }
        sendDraft(OrderSourceManagementIntent.PaymentFeeValueChanged("Wallet", "Beta", "3")) {
            typingPaymentFee("Wallet", "Beta", sourceDecimal("3"))
        }
        sendDraft(OrderSourceManagementIntent.PaymentFeeRemoved("Wallet", "Beta")) {
            removingPaymentFee("Wallet", "Beta")
        }
        sendDraft(OrderSourceManagementIntent.PaymentMethodRemoved("Wallet")) { removingPaymentMethod("Wallet") }
    }

    // spectra-scenario: lookup-management / Configure a platform fee and an accepted payment method
    /** 驗證配置自身費用與接受的付款方式後整筆寫入，比例保存小數 */
    @Test
    fun send_配置自身費用與付款方式_寫入整筆設定() = testOrderSources(edits) {
        // Given
        openEditing(edits, insta)
        sendDraft(OrderSourceManagementIntent.FeeAddTapped) { addingFee(orderSourceCollator) }
        sendDraft(OrderSourceManagementIntent.PaymentMethodAddTapped) { addingPaymentMethod(orderSourceCollator) }
        sendDraft(OrderSourceManagementIntent.PaymentFeeAddTapped("Card")) {
            addingPaymentFee(orderSourceCollator, "Card")
        }

        // When
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val edited = insta.copy(
            fees = listOf(feeValue("Alpha", "0.05")),
            acceptedPaymentMethods = listOf(AcceptedPaymentMethod("Card", listOf(feeValue("Beta", "0.02")))),
        )
        assertEquals(
            listOf<Any>("updateOrderSource", insta, edited, OrderSourceCollisionPolicy.REFUSE),
            edits.calls.last(),
        )
    }

    // spectra-scenario: lookup-management / Renaming without a collision keeps the configuration
    /** 驗證改名不撞名時直接寫入，設定保持不變 */
    @Test
    fun send_改名不撞名_設定不變直接寫入() = testOrderSources(edits, renaming) {
        // Given / When
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val renamed = shop.copy(name = "Store")
        assertEquals(
            listOf(listOf<Any>("updateOrderSource", shop, renamed, OrderSourceCollisionPolicy.REFUSE)),
            edits.calls,
        )
    }

    // spectra-scenario: lookup-management / Declining the merge changes nothing
    /** 驗證改名撞名時詢問合併，取消後不寫入，確認後以合併方式寫入 */
    @Test
    fun send_改名撞名_取消不寫入確認後合併() = testOrderSources(edits, editingSources { copy(name = "Insta") }) {
        // Given
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isMergeConfirmationPresented = true) }
        sendToEditForm(OrderSourceManagementIntent.MergeCancelled) { copy(isMergeConfirmationPresented = false) }
        sendToEditForm(OrderSourceManagementIntent.MergeConfirmed)
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), edits.calls)
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isMergeConfirmationPresented = true) }

        // When
        sendToEditForm(OrderSourceManagementIntent.MergeConfirmed) {
            copy(isMergeConfirmationPresented = false, isSaving = true)
        }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val merged = shop.copy(name = "Insta")
        assertEquals(
            listOf(listOf<Any>("updateOrderSource", shop, merged, OrderSourceCollisionPolicy.MERGE)),
            edits.calls,
        )
    }

    /** 驗證預檢擋下時不寫入，修改任一欄位後清掉原因 */
    @Test
    fun send_預檢擋下後修改欄位_清掉原因() = testOrderSources(edits, editingSources()) {
        // Given
        sendDraft(OrderSourceManagementIntent.FeeValueChanged("Alpha", "120")) {
            typingFee("Alpha", sourceDecimal("120"))
        }
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) {
            copy(rejection = OrderSourceFormRejection.InvalidFeeValue("Alpha"))
        }

        // When
        sendDraft(OrderSourceManagementIntent.FeeRemoved("Alpha")) { removingFee("Alpha") }

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    // spectra-scenario: lookup-management / A failed configuration write leaves the source unchanged
    /** 驗證寫入失敗時清單不變，表單保留輸入並顯示原因 */
    @Test
    fun send_寫入失敗_保留輸入並可再送() = testOrderSources(edits, renaming) {
        // Given
        edits.orderSourceResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true) }
        receiveOnEditForm(SaveFailed) { copy(isSaving = false, problem = LookupFormProblem.SAVE_FAILED) }

        // When
        edits.orderSourceResult = null
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true, problem = null) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(2, edits.calls.size)
    }

    /** 驗證寫入時才被業務規則拒絕的原因顯示在表單上 */
    @Test
    fun send_寫入時被拒絕_表單顯示原因() = testOrderSources(edits, renaming) {
        // Given
        edits.orderSourceResult =
            PersistenceResult.Success(OrderSourceWriteOutcome.Rejected(OrderSourceRejection.NameAlreadyUsed))

        // When
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receiveOnEditForm(SaveRejected(OrderSourceFormRejection.NameAlreadyUsed)) {
            copy(isSaving = false, rejection = OrderSourceFormRejection.NameAlreadyUsed)
        }
    }

    /** 驗證表單開著時別處新增同名項目，存檔被拒絕後以最新名稱重新判斷，再送出時詢問合併 */
    @Test
    fun send_改名被拒絕後讀到同名項目_再送出時詢問合併() {
        val lookups = FakeLedgerQuerySource<LookupCatalogReadResult>()
        val store = OrderSourceInfo("Store", emptyList(), emptyList())
        val latest = sourceCatalog.copy(orderSourceInfos = listOf(shop, insta, store))
        testOrderSources(edits, renaming, lookups, setOf(OrderSourceEffectKey.OBSERVE_CATALOG)) {
            // Given
            val rejected = OrderSourceWriteOutcome.Rejected(OrderSourceRejection.NameAlreadyUsed)
            edits.orderSourceResult = PersistenceResult.Success(rejected)
            send(Started)
            sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true) }
            receiveOnEditForm(SaveRejected(OrderSourceFormRejection.NameAlreadyUsed)) {
                copy(isSaving = false, rejection = OrderSourceFormRejection.NameAlreadyUsed)
            }

            // When
            lookups.succeed(sourceReadResult(latest))
            receive(CatalogReceived(sourceReadResult(latest))) {
                copy(names = latest.orderSources)
                    .updatingEditForm { copy(draft = draft.copy(orderSourceNames = latest.orderSources)) }
            }
            sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) {
                copy(rejection = null, isMergeConfirmationPresented = true)
            }

            // Then
            edits.orderSourceResult = null
            sendToEditForm(OrderSourceManagementIntent.MergeConfirmed) {
                copy(isMergeConfirmationPresented = false, isSaving = true)
            }
            receive(SaveSucceeded) { copy(form = null) }
            val merged = shop.copy(name = "Store")
            assertEquals(
                listOf<Any>("updateOrderSource", shop, merged, OrderSourceCollisionPolicy.MERGE),
                edits.calls.last(),
            )
        }
    }

    /** 驗證衝突後不能再送出，載入最新內容後以新的內容為基底 */
    @Test
    fun send_衝突後載入最新內容_以新內容為基底() {
        val changed = shop.copy(fees = listOf(feeValue("Alpha", "0.06")))
        val latest = sourceCatalog.copy(orderSourceInfos = listOf(changed, insta))
        testOrderSources(edits, renaming) {
            // Given
            edits.orderSourceResult = PersistenceResult.Success(OrderSourceWriteOutcome.Conflict(changed))
            sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true) }
            receiveOnEditForm(SaveConflicted(isRemoved = false)) {
                copy(isSaving = false, problem = LookupFormProblem.CHANGED_ELSEWHERE)
            }
            sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped)

            // When
            edits.catalog = latest
            send(OrderSourceManagementIntent.LatestContentRequested)

            // Then
            receive(LatestCatalogReceived("Shop", sourceReadResult(latest))) {
                copy(form = OrderSourceForm.Editing(editingOrderSourceForm(changed, latest, orderSourceCollator)))
            }
            assertEquals(2, edits.calls.size)
        }
    }

    /** 驗證儲存時訂單來源已經刪除只能關閉 */
    @Test
    fun send_儲存時已刪除_只能關閉() = testOrderSources(edits, renaming) {
        // Given
        edits.orderSourceResult = PersistenceResult.Success(OrderSourceWriteOutcome.Conflict(current = null))
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true) }
        receiveOnEditForm(SaveConflicted(isRemoved = true)) {
            copy(isSaving = false, problem = LookupFormProblem.REMOVED_ELSEWHERE)
        }

        // When
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped)
        sendToEditForm(OrderSourceManagementIntent.LatestContentRequested)

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(1, edits.calls.size)
    }

    /** 驗證載入最新內容失敗時保留輸入可以再載入，載入時項目不在了只能關閉 */
    @Test
    fun send_載入最新內容失敗後重試_項目不在時只能關閉() {
        val form = (renaming.form as OrderSourceForm.Editing).form
        val conflicted = renaming.copy(
            form = OrderSourceForm.Editing(form.copy(problem = LookupFormProblem.CHANGED_ELSEWHERE)),
        )
        testOrderSources(edits, conflicted) {
            // Given
            val failed = LookupCatalogReadResult(
                LookupCatalog(),
                mapOf(LookupCatalogKind.ORDER_SOURCE to PersistenceFailure.DatabaseUnavailable),
            )
            edits.readResult = failed
            send(OrderSourceManagementIntent.LatestContentRequested)
            receiveOnEditForm(LatestCatalogReceived("Shop", failed)) {
                copy(problem = LookupFormProblem.RELOAD_FAILED)
            }
            expectFault(StoreFaultKind.LOAD_FAILED)

            // When
            edits.readResult = sourceReadResult(LookupCatalog())
            sendToEditForm(OrderSourceManagementIntent.LatestContentRequested) {
                copy(problem = LookupFormProblem.CHANGED_ELSEWHERE)
            }

            // Then
            receiveOnEditForm(LatestCatalogReceived("Shop", sourceReadResult(LookupCatalog()))) {
                copy(problem = LookupFormProblem.REMOVED_ELSEWHERE)
            }
        }
    }

    /** 驗證存檔途中不能再送出、修改或關閉，只寫入一次 */
    @Test
    fun send_存檔途中再操作_只寫入一次() = testOrderSources(edits, renaming) {
        // Given
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // When
        sendToEditForm(OrderSourceManagementIntent.SaveButtonTapped)
        sendToEditForm(OrderSourceManagementIntent.NameChanged("其他"))
        sendToEditForm(OrderSourceManagementIntent.FeeAddTapped)
        sendToEditForm(OrderSourceManagementIntent.CancelButtonTapped)
        sendToEditForm(OrderSourceManagementIntent.DiscardConfirmed)

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(1, edits.calls.size)
    }

    /** 驗證沒有變更時直接關閉，有變更時先確認 */
    @Test
    fun send_取消編輯表單_有變更時先確認() = testOrderSources(edits) {
        // Given
        openEditing(edits)
        send(OrderSourceManagementIntent.CancelButtonTapped) { copy(form = null) }
        openEditing(edits)
        sendDraft(OrderSourceManagementIntent.NameChanged("Store")) { copy(name = "Store") }

        // When / Then
        sendToEditForm(OrderSourceManagementIntent.CancelButtonTapped) { copy(isDiscardConfirmationPresented = true) }
        sendToEditForm(OrderSourceManagementIntent.DiscardCancelled) { copy(isDiscardConfirmationPresented = false) }
        sendToEditForm(OrderSourceManagementIntent.CancelButtonTapped) { copy(isDiscardConfirmationPresented = true) }
        send(OrderSourceManagementIntent.DiscardConfirmed) { copy(form = null) }
    }

    /** 驗證送出後同一輪關閉 Store 仍寫入一次，成功時不告知失敗 */
    @Test
    fun send_送出後立刻關閉_仍寫入一次() = runTest {
        // 不用 `StoreTester`：受測的是關閉 Store 之後的寫入
        // Given
        val runtime = makeTestRuntime()
        val store = openStore(runtime)

        // When
        store.send(OrderSourceManagementIntent.SaveButtonTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, edits.calls.size)
        assertEquals(0L, runtime.lateFailureCount.value)
    }

    /** 驗證關閉後寫入失敗時告知次數加一 */
    @Test
    fun send_關閉後寫入失敗_告知次數加一() = runTest {
        // 不用 `StoreTester`：受測的是關閉 Store 之後的失敗
        // Given
        edits.orderSourceResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        val runtime = makeTestRuntime()
        val store = openStore(runtime)

        // When
        store.send(OrderSourceManagementIntent.SaveButtonTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
    }

    /**
     * 建立停在改名中的編輯表單的 Store
     *
     * @param runtime 測試用的執行環境
     * @return 新的 Store
     */
    private fun openStore(
        runtime: StoreRuntime,
    ): Store<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
        Store(startingSourceReducer(edits, renaming), runtime)
}
