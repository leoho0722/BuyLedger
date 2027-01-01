@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.paymentmethods

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PaymentMethodEditResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.MockLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice
import com.leoho.buyledger.shared.presentation.lookups.MockLookupEdits
import com.leoho.buyledger.shared.presentation.lookups.emptyLookupAddForm
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試付款方式管理畫面的 Store：讀取、新增、編輯、回溯更正、刪除與失敗 */
class PaymentMethodManagementStoreTest {

    /** 由測試送出結果的主檔查詢；每個測試各有一個 */
    private val source = MockLedgerQuerySource<LookupCatalogReadResult>()

    /** 沒有任何分類的付款方式 */
    private val creditCard = method("信用卡")

    /** 銀行匯款分類的付款方式 */
    private val transfer = method("匯款", isBankTransfer = true)

    /** 測試使用的主檔 */
    private val catalog = LookupCatalog(paymentMethods = listOf(creditCard, transfer))

    /** 記下讀寫的替身 */
    private val edits = MockLookupEdits(catalog)

    /** 讀寫失敗時的原因 */
    private val failure = PersistenceFailure.DatabaseUnavailable

    /** 驗證開始讀取後、查詢還沒有結果時是載入中，而且訂閱還在 */
    @Test
    fun send_開始讀取後還沒有結果_顯示載入中() = testReading {
        // Given / When
        send(Started)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, source.subscriberCount)
    }

    /** 驗證讀到主檔時依順序列出名稱與分類 */
    @Test
    fun results_讀到主檔_列出付款方式與分類() = testReading {
        // Given
        send(Started)

        // When / Then
        receiveCatalog(catalog) {
            copy(content = loaded(item("信用卡"), item("匯款", isBankTransfer = true)))
        }
    }

    // spectra-scenario: lookup-management / Duplicate payment method names do not terminate the screen
    /** 驗證同名的付款方式都列出，而且都顯示第一筆的分類 */
    @Test
    fun results_付款方式同名_都顯示第一筆的分類() = testReading {
        // Given
        send(Started)
        val duplicated = LookupCatalog(paymentMethods = listOf(method("匯款", isCardless = true), transfer))

        // When / Then
        receiveCatalog(duplicated) {
            copy(content = loaded(item("匯款", isCardless = true), item("匯款", isCardless = true)))
        }
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /** 驗證第一次讀取付款方式就失敗時顯示載入失敗，之後讀到時恢復 */
    @Test
    fun results_第一次讀取失敗_顯示載入失敗直到之後讀到() = testReading {
        // Given
        send(Started)

        // When
        receiveFailedKind(LookupCatalogKind.PAYMENT_METHOD) {
            copy(content = PaymentMethodManagementContent.Failed)
        }

        // Then
        receiveCatalog(LookupCatalog()) { copy(content = loaded()) }
    }

    /** 驗證讀過之後付款方式讀取失敗時保留項目並標示失敗 */
    @Test
    fun results_讀過之後讀取失敗_保留項目並標示失敗() = testReading {
        // Given
        send(Started)
        receiveCatalog(LookupCatalog(paymentMethods = listOf(creditCard))) { copy(content = loaded(item("信用卡"))) }

        // When / Then
        receiveFailedKind(LookupCatalogKind.PAYMENT_METHOD) {
            copy(content = loaded(item("信用卡"), isRefreshFailed = true))
        }
    }

    /** 驗證其他種類讀取失敗不影響這個畫面 */
    @Test
    fun results_其他種類讀取失敗_自己的種類照常載入() = testReading {
        // Given
        send(Started)
        val result = LookupCatalogReadResult(
            LookupCatalog(paymentMethods = listOf(creditCard)),
            mapOf(LookupCatalogKind.CATEGORY to failure),
        )

        // When
        source.succeed(result)

        // Then
        receive(CatalogReceived(result)) { copy(content = loaded(item("信用卡"))) }
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /** 驗證整次讀取失敗後重試會要求查詢重新讀取，失敗的訊息留到讀取成功才消失 */
    @Test
    fun results_整次讀取失敗後重試_失敗保留到讀取成功() = testReading {
        // Given
        send(Started)
        source.fail()
        receive(CatalogLoadFailed) { copy(content = PaymentMethodManagementContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(PaymentMethodManagementIntent.RetryRequested)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, source.reloadCount)
        receiveCatalog(LookupCatalog(paymentMethods = listOf(creditCard))) { copy(content = loaded(item("信用卡"))) }
    }

    // spectra-scenario: lookup-management / Add a lookup item
    /** 驗證新增寫入去掉頭尾空白的名稱與分類，成功後關閉表單 */
    @Test
    fun send_新增付款方式_寫入修剪名稱與分類並關閉表單() = testForms {
        // Given
        send(PaymentMethodManagementIntent.AddTapped) { copy(form = adding()) }
        send(PaymentMethodManagementIntent.NameChanged(" 超商 ")) { copy(form = adding(" 超商 ")) }
        send(PaymentMethodManagementIntent.CardlessChanged(true)) {
            copy(form = adding(" 超商 ", isCardless = true))
        }
        send(PaymentMethodManagementIntent.BankTransferChanged(true)) {
            copy(form = adding(" 超商 ", isCardless = true, isBankTransfer = true))
        }

        // When
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = adding(" 超商 ", isCardless = true, isBankTransfer = true, isSaving = true))
        }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val addition = LookupItemAddition("超商", flags(isCardless = true, isBankTransfer = true))
        assertCalls(listOf("addItem", LookupKind.PAYMENT_METHOD, addition))
    }

    /** 驗證新增名稱只有空白時不寫入，表單保持開啟 */
    @Test
    fun send_新增名稱為空白_不寫入且表單保持開啟() = testForms {
        // Given
        send(PaymentMethodManagementIntent.AddTapped) { copy(form = adding()) }
        send(PaymentMethodManagementIntent.NameChanged(" ")) { copy(form = adding(" ")) }

        // When
        send(PaymentMethodManagementIntent.SaveTapped)

        // Then
        assertCalls()
    }

    /** 驗證新增寫入失敗時表單保持開啟、保留輸入與分類 */
    @Test
    fun send_新增寫入失敗_保留輸入() = testForms {
        // Given
        edits.catalogResult = PersistenceResult.Failure(failure)
        send(PaymentMethodManagementIntent.AddTapped) { copy(form = adding()) }
        send(PaymentMethodManagementIntent.NameChanged("超商")) { copy(form = adding("超商")) }

        // When
        send(PaymentMethodManagementIntent.SaveTapped) { copy(form = adding("超商", isSaving = true)) }

        // Then
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) {
            copy(form = adding("超商", problem = LookupFormProblem.SAVE_FAILED))
        }
    }

    /** 驗證新增表單只切換分類也算有輸入；取消時先確認，確認後才關閉 */
    @Test
    fun send_取消只切換分類的新增表單_確認後才關閉() = testForms {
        // Given
        send(PaymentMethodManagementIntent.AddTapped) { copy(form = adding()) }
        send(PaymentMethodManagementIntent.BankTransferChanged(true)) {
            copy(form = adding(isBankTransfer = true))
        }

        // When
        send(PaymentMethodManagementIntent.CancelTapped) {
            copy(form = adding(isBankTransfer = true, isConfirming = true))
        }
        send(PaymentMethodManagementIntent.DiscardCancelled) { copy(form = adding(isBankTransfer = true)) }
        send(PaymentMethodManagementIntent.CancelTapped) {
            copy(form = adding(isBankTransfer = true, isConfirming = true))
        }

        // Then
        send(PaymentMethodManagementIntent.DiscardConfirmed) { copy(form = null) }
    }

    /** 驗證編輯表單以目前讀到的付款方式開啟 */
    @Test
    fun send_點擊編輯_以目前主檔開啟表單() = testForms {
        // Given / When / Then
        openEditForm(transfer)
        assertCalls()
    }

    /** 驗證同名的付款方式以第一筆的分類開啟表單 */
    @Test
    fun send_編輯同名的付款方式_使用第一筆() = testForms {
        // Given
        val first = method("匯款", isCardless = true)
        edits.catalog = LookupCatalog(paymentMethods = listOf(first, transfer))

        // When / Then
        openEditForm(first)
    }

    /** 驗證要編輯的付款方式已經不在時不開表單，改以通知說明 */
    @Test
    fun send_要編輯的項目已不在_顯示通知() = testForms {
        // Given
        edits.catalog = LookupCatalog()

        // When
        send(PaymentMethodManagementIntent.EditTapped("信用卡"))

        // Then
        receive(EditCatalogReceived("信用卡", read(LookupCatalog()))) {
            copy(notice = LookupNotice.REMOVED_ELSEWHERE)
        }
        send(PaymentMethodManagementIntent.NoticeDismissed) { copy(notice = null) }
    }

    /** 驗證開啟表單時讀不到付款方式不開表單，改以通知說明 */
    @Test
    fun send_開啟表單時讀取失敗_顯示無法開啟() = testForms {
        // Given
        val failed = LookupCatalogReadResult(LookupCatalog(), mapOf(LookupCatalogKind.PAYMENT_METHOD to failure))
        edits.readResult = failed

        // When
        send(PaymentMethodManagementIntent.EditTapped("信用卡"))

        // Then
        receive(EditCatalogReceived("信用卡", failed)) { copy(notice = LookupNotice.OPEN_FAILED) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 驗證讀取途中改開新增表單時取消讀取，不會被編輯表單取代 */
    @Test
    fun send_讀取途中改開新增表單_忽略讀取() = testForms {
        // Given
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        send(PaymentMethodManagementIntent.EditTapped("信用卡"))
        testScope.testScheduler.runCurrent()

        // When
        send(PaymentMethodManagementIntent.AddTapped) { copy(form = adding()) }
        gate.complete(Unit)

        // Then
        testScope.testScheduler.runCurrent()
    }

    /** 驗證讀取途中點另一個項目時只開最後點的那一個 */
    @Test
    fun send_讀取途中點另一個項目_只開啟後者() = testForms {
        // Given
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        send(PaymentMethodManagementIntent.EditTapped("信用卡"))
        testScope.testScheduler.runCurrent()

        // When
        send(PaymentMethodManagementIntent.EditTapped("匯款"))
        gate.complete(Unit)

        // Then
        receive(EditCatalogReceived("匯款", read(catalog))) { copy(form = editing(transfer)) }
    }

    // spectra-scenario: condition-readability / Payment flags are compared as one value
    /** 驗證分類沒有改變時不查筆數，直接寫入去掉頭尾空白的新名稱 */
    @Test
    fun send_只改名稱_不查筆數直接寫入() = testForms {
        // Given
        edits.orderCount = PersistenceResult.Success(3)
        openEditForm(creditCard)
        send(PaymentMethodManagementIntent.NameChanged(" 簽帳卡 ")) {
            copy(form = editing(creditCard, name = " 簽帳卡 "))
        }

        // When
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, name = " 簽帳卡 ", isSaving = true))
        }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertCalls(applied(creditCard, "簽帳卡"))
    }

    /** 驗證分類改變但沒有訂單使用時不要求確認，直接寫入 */
    @Test
    fun send_分類改變但沒有訂單_直接寫入() = testForms {
        // Given
        openEditForm(creditCard)
        send(PaymentMethodManagementIntent.CardlessChanged(true)) {
            copy(form = editing(creditCard, isCardless = true))
        }

        // When
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, isCardless = true, isSaving = true))
        }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertCalls(counted("信用卡"), applied(creditCard, "信用卡", isCardless = true))
    }

    // spectra-scenario: lookup-management / Recomputation reads the orders stored when the write runs / orders not yet loaded into memory
    // spectra-scenario: lookup-management / Confirmation states the blast radius
    // spectra-scenario: condition-readability / Existing feature flows remain unchanged
    // spectra-scenario: condition-readability / Payment flags are compared as one value
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table / Targeted rule truth table
    /** 驗證任一分類改變且有訂單使用時，先要求確認並帶出筆數，確認後才寫入一次 */
    @Test
    fun send_分類改變且有訂單_確認後才寫入() = testForms {
        edits.orderCount = PersistenceResult.Success(2)
        for (changed in listOf(flags(isCardless = true), flags(isBankTransfer = true))) {
            // Given
            edits.calls.clear()
            openEditForm(creditCard)
            val typed = { isSaving: Boolean ->
                editing(
                    creditCard,
                    isCardless = changed.isCardless,
                    isBankTransfer = changed.isBankTransfer,
                    isSaving = isSaving,
                )
            }
            if (changed.isCardless) {
                send(PaymentMethodManagementIntent.CardlessChanged(true)) { copy(form = typed(false)) }
            } else {
                send(PaymentMethodManagementIntent.BankTransferChanged(true)) { copy(form = typed(false)) }
            }
            send(PaymentMethodManagementIntent.SaveTapped) { copy(form = typed(true)) }
            receive(CorrectionRequired(2)) {
                copy(form = typed(false).withEdit { it.copy(correction = PaymentMethodCorrection(2)) })
            }
            assertCalls(counted("信用卡"))

            // When
            send(PaymentMethodManagementIntent.CorrectionConfirmed) { copy(form = typed(true)) }
            send(PaymentMethodManagementIntent.CorrectionConfirmed)
            send(PaymentMethodManagementIntent.CancelTapped)

            // Then
            receive(SaveSucceeded) { copy(form = null) }
            assertCalls(
                counted("信用卡"),
                applied(creditCard, "信用卡", changed.isCardless, changed.isBankTransfer),
            )
        }
    }

    // spectra-scenario: lookup-management / Declining leaves everything unchanged
    /** 驗證取消回溯更正後不寫入，表單與輸入還在而且可以再次送出 */
    @Test
    fun send_取消回溯更正_保留表單與輸入並可以再次送出() = testForms {
        // Given
        requireConfirmation()

        // When
        send(PaymentMethodManagementIntent.CorrectionCancelled) {
            copy(form = editing(creditCard, isCardless = true))
        }
        send(PaymentMethodManagementIntent.CorrectionConfirmed)

        // Then
        assertCalls(counted("信用卡"))
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, isCardless = true, isSaving = true))
        }
        receive(CorrectionRequired(2)) {
            copy(form = editing(creditCard, isCardless = true, affectedOrderCount = 2))
        }
    }

    /** 驗證確認框開啟時，修改欄位、再次送出與關閉表單都沒有作用，也不會寫入 */
    @Test
    fun send_確認框開啟時_不能修改關閉或再次送出() = testForms {
        // Given
        requireConfirmation()

        // When
        send(PaymentMethodManagementIntent.NameChanged("簽帳卡"))
        send(PaymentMethodManagementIntent.CardlessChanged(false))
        send(PaymentMethodManagementIntent.BankTransferChanged(true))
        send(PaymentMethodManagementIntent.SaveTapped)
        send(PaymentMethodManagementIntent.CancelTapped)
        send(PaymentMethodManagementIntent.DiscardConfirmed)

        // Then
        testScope.testScheduler.runCurrent()
        assertCalls(counted("信用卡"))
    }

    /** 驗證讀不到筆數時不寫入，表單保持開啟並保留輸入 */
    @Test
    fun send_查詢筆數失敗_保留輸入且不寫入() = testForms {
        // Given
        edits.orderCount = PersistenceResult.Failure(failure)
        openEditForm(creditCard)
        send(PaymentMethodManagementIntent.CardlessChanged(true)) {
            copy(form = editing(creditCard, isCardless = true))
        }

        // When
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, isCardless = true, isSaving = true))
        }

        // Then
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) {
            copy(form = editing(creditCard, isCardless = true, problem = LookupFormProblem.SAVE_FAILED))
        }
        assertCalls(counted("信用卡"))
    }

    /** 驗證不需確認的寫入失敗時保留輸入，可以再送出 */
    @Test
    fun send_編輯寫入失敗_保留輸入並可以再次送出() = testForms {
        // Given
        edits.paymentMethodResult = PersistenceResult.Failure(failure)
        openEditForm(creditCard)
        send(PaymentMethodManagementIntent.NameChanged("簽帳卡")) {
            copy(form = editing(creditCard, name = "簽帳卡"))
        }
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, name = "簽帳卡", isSaving = true))
        }

        // When
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) {
            copy(form = editing(creditCard, name = "簽帳卡", problem = LookupFormProblem.SAVE_FAILED))
        }

        // Then
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, name = "簽帳卡", isSaving = true))
        }
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) {
            copy(form = editing(creditCard, name = "簽帳卡", problem = LookupFormProblem.SAVE_FAILED))
        }
    }

    /** 驗證確認後的寫入失敗時表單保持開啟、保留輸入，再送出會重新要求確認 */
    @Test
    fun send_確認後寫入失敗_保留輸入並可以再次送出() = testForms {
        // Given
        edits.paymentMethodResult = PersistenceResult.Failure(failure)
        requireConfirmation()
        send(PaymentMethodManagementIntent.CorrectionConfirmed) {
            copy(form = editing(creditCard, isCardless = true, isSaving = true))
        }

        // When
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) {
            copy(form = editing(creditCard, isCardless = true, problem = LookupFormProblem.SAVE_FAILED))
        }

        // Then
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, isCardless = true, isSaving = true))
        }
        receive(CorrectionRequired(2)) {
            copy(form = editing(creditCard, isCardless = true, affectedOrderCount = 2))
        }
        assertCalls(counted("信用卡"), applied(creditCard, "信用卡", isCardless = true), counted("信用卡"))
    }

    /** 驗證確認後的寫入遇到別處的修改或刪除時，在表單上顯示原因、保留輸入而且不能再送出 */
    @Test
    fun send_確認後寫入衝突_依原因顯示在表單上() = testForms {
        val cases = listOf(
            transfer to LookupFormProblem.CHANGED_ELSEWHERE,
            null to LookupFormProblem.REMOVED_ELSEWHERE,
        )
        for ((current, problem) in cases) {
            // Given
            edits.paymentMethodResult = PersistenceResult.Success(PaymentMethodEditResult.Conflict(current))
            requireConfirmation()
            send(PaymentMethodManagementIntent.CorrectionConfirmed) {
                copy(form = editing(creditCard, isCardless = true, isSaving = true))
            }

            // When
            receive(SaveFailed(problem)) { copy(form = editing(creditCard, isCardless = true, problem = problem)) }
            send(PaymentMethodManagementIntent.SaveTapped)

            // Then
            send(PaymentMethodManagementIntent.CancelTapped) {
                copy(form = editing(creditCard, isCardless = true, isConfirming = true, problem = problem))
            }
            send(PaymentMethodManagementIntent.DiscardConfirmed) { copy(form = null) }
        }
    }

    /** 驗證衝突時保留輸入且不能再送出；載入最新內容後以它取代基底與輸入 */
    @Test
    fun send_衝突後載入最新內容_以最新內容取代() = testForms {
        // Given
        edits.paymentMethodResult = PersistenceResult.Success(PaymentMethodEditResult.Conflict(transfer))
        conflictOnRename()
        send(PaymentMethodManagementIntent.SaveTapped)
        val latest = method("信用卡", isBankTransfer = true)
        edits.catalog = LookupCatalog(paymentMethods = listOf(latest))

        // When
        send(PaymentMethodManagementIntent.LoadLatestTapped)
        receive(LatestCatalogReceived("信用卡", read(edits.catalog))) { copy(form = editing(latest)) }

        // Then
        edits.paymentMethodResult = null
        edits.calls.clear()
        send(PaymentMethodManagementIntent.SaveTapped) { copy(form = editing(latest, isSaving = true)) }
        receive(SaveSucceeded) { copy(form = null) }
        assertCalls(applied(latest, "信用卡", isBankTransfer = true))
    }

    /** 驗證載入最新內容失敗時保留輸入，之後可以再載入 */
    @Test
    fun send_載入最新內容失敗_保留輸入並可以再載入() = testForms {
        // Given
        edits.paymentMethodResult = PersistenceResult.Success(PaymentMethodEditResult.Conflict(transfer))
        conflictOnRename()
        val failed = LookupCatalogReadResult(LookupCatalog(), mapOf(LookupCatalogKind.PAYMENT_METHOD to failure))
        edits.readResult = failed

        // When
        send(PaymentMethodManagementIntent.LoadLatestTapped)
        receive(LatestCatalogReceived("信用卡", failed)) {
            copy(form = editing(creditCard, name = "簽帳卡", problem = LookupFormProblem.RELOAD_FAILED))
        }
        expectFault(StoreFaultKind.LOAD_FAILED)
        send(PaymentMethodManagementIntent.SaveTapped)

        // Then
        edits.readResult = null
        send(PaymentMethodManagementIntent.LoadLatestTapped) {
            copy(form = editing(creditCard, name = "簽帳卡", problem = LookupFormProblem.CHANGED_ELSEWHERE))
        }
        receive(LatestCatalogReceived("信用卡", read(catalog))) { copy(form = editing(creditCard)) }
    }

    /** 驗證衝突是因為項目已經不在時只能關閉 */
    @Test
    fun send_編輯時項目已刪除_保留輸入且只能關閉() = testForms {
        // Given
        edits.paymentMethodResult = PersistenceResult.Success(PaymentMethodEditResult.Conflict(current = null))
        openEditForm(creditCard)
        send(PaymentMethodManagementIntent.NameChanged("簽帳卡")) {
            copy(form = editing(creditCard, name = "簽帳卡"))
        }
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, name = "簽帳卡", isSaving = true))
        }
        val removed = editing(creditCard, name = "簽帳卡", problem = LookupFormProblem.REMOVED_ELSEWHERE)
        receive(SaveFailed(LookupFormProblem.REMOVED_ELSEWHERE)) { copy(form = removed) }

        // When
        send(PaymentMethodManagementIntent.SaveTapped)
        send(PaymentMethodManagementIntent.LoadLatestTapped)

        // Then
        send(PaymentMethodManagementIntent.CancelTapped) {
            copy(
                form = editing(
                    creditCard,
                    name = "簽帳卡",
                    isConfirming = true,
                    problem = LookupFormProblem.REMOVED_ELSEWHERE,
                ),
            )
        }
        send(PaymentMethodManagementIntent.DiscardConfirmed) { copy(form = null) }
    }

    /** 驗證載入最新內容時項目已經不在，表單改為顯示已在別處刪除 */
    @Test
    fun send_載入最新內容時項目已不在_顯示已在別處刪除() = testForms {
        // Given
        edits.paymentMethodResult = PersistenceResult.Success(PaymentMethodEditResult.Conflict(transfer))
        conflictOnRename()
        edits.catalog = LookupCatalog(paymentMethods = listOf(transfer))

        // When
        send(PaymentMethodManagementIntent.LoadLatestTapped)

        // Then
        receive(LatestCatalogReceived("信用卡", read(edits.catalog))) {
            copy(form = editing(creditCard, name = "簽帳卡", problem = LookupFormProblem.REMOVED_ELSEWHERE))
        }
    }

    // spectra-scenario: condition-readability / Editor dirty state is evaluated from snapshots
    /** 驗證沒有變更的編輯表單直接關閉 */
    @Test
    fun send_取消沒有變更的編輯表單_直接關閉() = testForms {
        // Given
        openEditForm(creditCard)

        // When / Then
        send(PaymentMethodManagementIntent.CancelTapped) { copy(form = null) }
    }

    // spectra-scenario: condition-readability / Editor dirty state is evaluated from snapshots
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table / Targeted rule truth table
    /** 驗證名稱或任一分類改變時先確認捨棄，選擇繼續編輯時保留輸入，名稱只多頭尾空白也算改變 */
    @Test
    fun send_取消有變更的編輯表單_確認後才關閉() = testForms {
        val cases = listOf(
            PaymentMethodManagementIntent.NameChanged("信用卡 ") to editing(creditCard, name = "信用卡 "),
            PaymentMethodManagementIntent.CardlessChanged(true) to editing(creditCard, isCardless = true),
            PaymentMethodManagementIntent.BankTransferChanged(true) to editing(creditCard, isBankTransfer = true),
        )
        for ((change, typed) in cases) {
            // Given
            openEditForm(creditCard)
            send(change) { copy(form = typed) }

            // When
            send(PaymentMethodManagementIntent.CancelTapped) {
                copy(form = typed.withEdit { it.copy(isDiscardConfirmationPresented = true) })
            }
            send(PaymentMethodManagementIntent.DiscardCancelled) { copy(form = typed) }
            send(PaymentMethodManagementIntent.CancelTapped) {
                copy(form = typed.withEdit { it.copy(isDiscardConfirmationPresented = true) })
            }

            // Then
            send(PaymentMethodManagementIntent.DiscardConfirmed) { copy(form = null) }
        }
    }

    /** 驗證名稱只有空白時不能送出 */
    @Test
    fun send_編輯名稱為空白_不寫入() = testForms {
        // Given
        openEditForm(creditCard)
        send(PaymentMethodManagementIntent.NameChanged("  ")) { copy(form = editing(creditCard, name = "  ")) }

        // When
        send(PaymentMethodManagementIntent.SaveTapped)

        // Then
        assertCalls()
    }

    /** 驗證編輯存檔途中不能修改、關閉或再次送出，只寫入一次 */
    @Test
    fun send_編輯存檔途中_不能修改關閉或再次送出() = testForms {
        // Given
        openEditForm(creditCard)
        edits.calls.clear()
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        send(PaymentMethodManagementIntent.SaveTapped) { copy(form = editing(creditCard, isSaving = true)) }
        testScope.testScheduler.runCurrent()

        // When
        send(PaymentMethodManagementIntent.NameChanged("別的"))
        send(PaymentMethodManagementIntent.CardlessChanged(true))
        send(PaymentMethodManagementIntent.BankTransferChanged(true))
        send(PaymentMethodManagementIntent.CancelTapped)
        send(PaymentMethodManagementIntent.DiscardConfirmed)
        send(PaymentMethodManagementIntent.SaveTapped)
        gate.complete(Unit)

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(1, edits.calls.size)
    }

    // spectra-scenario: lookup-management / Delete a lookup item
    /** 驗證確認後刪除一次，重複確認不會再寫 */
    @Test
    fun send_確認刪除_寫入一次() = testForms {
        // Given
        send(PaymentMethodManagementIntent.DeleteTapped("信用卡")) { copy(deletionCandidate = "信用卡") }

        // When
        send(PaymentMethodManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }
        send(PaymentMethodManagementIntent.DeleteConfirmed)

        // Then
        receive(DeleteSucceeded)
        assertCalls(listOf("removeItem", LookupKind.PAYMENT_METHOD, "信用卡"))
    }

    /** 驗證取消刪除後不寫入 */
    @Test
    fun send_取消刪除_不寫入() = testForms {
        // Given
        send(PaymentMethodManagementIntent.DeleteTapped("信用卡")) { copy(deletionCandidate = "信用卡") }

        // When
        send(PaymentMethodManagementIntent.DeleteCancelled) { copy(deletionCandidate = null) }
        send(PaymentMethodManagementIntent.DeleteConfirmed)

        // Then
        assertCalls()
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /** 驗證刪除失敗的通知還在時，之後的失敗不取代它 */
    @Test
    fun send_刪除寫入失敗_顯示通知且保留原通知() = testForms {
        // Given
        edits.catalogResult = PersistenceResult.Failure(failure)
        send(PaymentMethodManagementIntent.DeleteTapped("信用卡")) { copy(deletionCandidate = "信用卡") }
        send(PaymentMethodManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }
        receive(DeleteFailed) { copy(notice = LookupNotice.DELETE_FAILED) }
        edits.catalog = LookupCatalog()

        // When
        send(PaymentMethodManagementIntent.EditTapped("信用卡"))
        receive(EditCatalogReceived("信用卡", read(LookupCatalog())))

        // Then
        send(PaymentMethodManagementIntent.NoticeDismissed) { copy(notice = null) }
    }

    /** 驗證表單開著時才知道刪除失敗，通知留在狀態裡，表單不受影響 */
    @Test
    fun send_表單開著時刪除失敗_表單與通知並存() = testForms {
        // Given
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        edits.catalogResult = PersistenceResult.Failure(failure)
        send(PaymentMethodManagementIntent.DeleteTapped("信用卡")) { copy(deletionCandidate = "信用卡") }
        send(PaymentMethodManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }
        testScope.testScheduler.runCurrent()
        send(PaymentMethodManagementIntent.AddTapped) { copy(form = adding()) }

        // When
        gate.complete(Unit)

        // Then
        receive(DeleteFailed) { copy(notice = LookupNotice.DELETE_FAILED) }
        send(PaymentMethodManagementIntent.CancelTapped) { copy(form = null) }
    }

    /** 驗證新增、編輯與刪除送出後同一輪關閉，仍各寫入一次 */
    @Test
    fun close_送出後同一輪關閉_仍寫入一次() = runTest {
        // Given
        val addStore = openStore(makeTestRuntime())
        addStore.send(PaymentMethodManagementIntent.AddTapped)
        addStore.send(PaymentMethodManagementIntent.NameChanged("超商"))
        val editStore = openStore(makeTestRuntime())
        openAndChange(editStore, PaymentMethodManagementIntent.CardlessChanged(true))
        val deleteStore = openStore(makeTestRuntime())
        deleteStore.send(PaymentMethodManagementIntent.DeleteTapped("信用卡"))
        edits.calls.clear()

        // When
        listOf(addStore, editStore).forEach {
            it.send(PaymentMethodManagementIntent.SaveTapped)
            it.send(PaymentMethodManagementIntent.SaveTapped)
            it.close()
        }
        deleteStore.send(PaymentMethodManagementIntent.DeleteConfirmed)
        deleteStore.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(
            listOf("addItem", "applyPaymentMethodEdit", "countOrders", "removeItem"),
            edits.calls.map { it.first() as String }.sorted(),
        )
    }

    /** 驗證確認回溯更正後立刻關閉，仍寫入一次 */
    @Test
    fun close_確認更正後立刻關閉_仍寫入一次() = runTest {
        // Given
        edits.orderCount = PersistenceResult.Success(2)
        val store = openStore(makeTestRuntime())
        openAndChange(store, PaymentMethodManagementIntent.CardlessChanged(true))
        store.send(PaymentMethodManagementIntent.SaveTapped)
        testScheduler.runCurrent()
        edits.calls.clear()

        // When
        store.send(PaymentMethodManagementIntent.CorrectionConfirmed)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertCalls(applied(creditCard, "信用卡", isCardless = true))
    }

    /** 驗證關閉後才知道寫入失敗時，告知使用者的次數加一 */
    @Test
    fun close_寫入在關閉後失敗_告知使用者一次() = runTest {
        // Given
        edits.paymentMethodResult = PersistenceResult.Failure(failure)
        val runtime = makeTestRuntime(RecordingFaultReporter())
        val store = openStore(runtime)
        openAndChange(store, PaymentMethodManagementIntent.NameChanged("簽帳卡"))

        // When
        store.send(PaymentMethodManagementIntent.SaveTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
    }

    /** 驗證需要確認的編輯在關閉後才查到筆數時不寫入，並告知使用者修改沒有儲存 */
    @Test
    fun close_需要確認的編輯在關閉後才得知_不寫入並告知使用者() = runTest {
        // Given
        edits.orderCount = PersistenceResult.Success(2)
        val reporter = RecordingFaultReporter()
        val runtime = makeTestRuntime(reporter)
        val store = openStore(runtime)
        openAndChange(store, PaymentMethodManagementIntent.CardlessChanged(true))
        edits.calls.clear()

        // When
        store.send(PaymentMethodManagementIntent.SaveTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertCalls(counted("信用卡"))
        assertEquals(1L, runtime.lateFailureCount.value)
        assertEquals(
            listOf("PaymentMethodManagementReducer：EDIT_ITEM，PaymentMethodCorrectionUnconfirmed"),
            reporter.faults.map { it.detail },
        )
    }

    /**
     * 建立沒有開始讀取的 Store，讓測試在寫入結束前就能關閉
     *
     * @param runtime 執行環境
     * @return 新的 Store
     */
    private fun openStore(
        runtime: StoreRuntime,
    ): Store<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput> =
        Store(PaymentMethodManagementReducer(source, edits), runtime)

    /**
     * 開啟 [creditCard] 的編輯表單並改一個欄位
     *
     * @param store 要操作的 Store
     * @param change 改變欄位的意圖
     */
    private fun TestScope.openAndChange(
        store: Store<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput>,
        change: PaymentMethodManagementIntent,
    ) {
        store.send(PaymentMethodManagementIntent.EditTapped("信用卡"))
        testScheduler.runCurrent()
        store.send(change)
    }

    /**
     * 測試會訂閱主檔的流程，結束時訂閱還在
     *
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testReading(body: suspend PaymentTester.() -> Unit): TestResult = testStore(
        makeReducer = { PaymentMethodManagementReducer(source, edits) },
        runningEffects = setOf<EffectKey>(PaymentMethodManagementEffectKey.OBSERVE_CATALOG),
        body = body,
    )

    /**
     * 測試不需要訂閱主檔的表單與刪除流程
     *
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testForms(body: suspend PaymentTester.() -> Unit): TestResult =
        testStore(makeReducer = { PaymentMethodManagementReducer(source, edits) }, body = body)

    /**
     * 讓查詢讀到 [catalog] 並說明狀態變化
     *
     * @param catalog 讀到的主檔
     * @param change 由目前的狀態算出預期的狀態
     */
    private fun PaymentTester.receiveCatalog(
        catalog: LookupCatalog,
        change: PaymentMethodManagementState.() -> PaymentMethodManagementState,
    ) {
        source.succeed(read(catalog))
        receive(CatalogReceived(read(catalog)), change)
    }

    /**
     * 讓查詢回報一種主檔讀取失敗並說明狀態變化
     *
     * @param kind 讀取失敗的種類
     * @param change 由目前的狀態算出預期的狀態
     */
    private fun PaymentTester.receiveFailedKind(
        kind: LookupCatalogKind,
        change: PaymentMethodManagementState.() -> PaymentMethodManagementState,
    ) {
        val result = LookupCatalogReadResult(LookupCatalog(), mapOf(kind to failure))
        source.succeed(result)
        receive(CatalogReceived(result), change)
        expectFault(
            StoreFaultKind.LOAD_FAILED,
            detail = "RecordingReducer：OBSERVE_CATALOG，$kind，DatabaseUnavailable",
        )
    }

    /**
     * 開啟編輯表單
     *
     * @param method 要編輯的付款方式，也是讀到的基底
     */
    private fun PaymentTester.openEditForm(method: PaymentMethodInfo) {
        send(PaymentMethodManagementIntent.EditTapped(method.name))
        receive(EditCatalogReceived(method.name, read(edits.catalog))) { copy(form = editing(method)) }
    }

    /** 開啟 [creditCard] 的編輯表單、切換無卡分類並送出，停在等待確認 */
    private fun PaymentTester.requireConfirmation() {
        edits.orderCount = PersistenceResult.Success(2)
        edits.calls.clear()
        openEditForm(creditCard)
        send(PaymentMethodManagementIntent.CardlessChanged(true)) {
            copy(form = editing(creditCard, isCardless = true))
        }
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, isCardless = true, isSaving = true))
        }
        receive(CorrectionRequired(2)) {
            copy(form = editing(creditCard, isCardless = true, affectedOrderCount = 2))
        }
    }

    /** 把 [creditCard] 改名並送出，停在別處改過的衝突 */
    private fun PaymentTester.conflictOnRename() {
        openEditForm(creditCard)
        send(PaymentMethodManagementIntent.NameChanged("簽帳卡")) {
            copy(form = editing(creditCard, name = "簽帳卡"))
        }
        send(PaymentMethodManagementIntent.SaveTapped) {
            copy(form = editing(creditCard, name = "簽帳卡", isSaving = true))
        }
        receive(SaveFailed(LookupFormProblem.CHANGED_ELSEWHERE)) {
            copy(form = editing(creditCard, name = "簽帳卡", problem = LookupFormProblem.CHANGED_ELSEWHERE))
        }
    }

    /**
     * 比對依序發生的計算筆數與寫入，不含讀取主檔
     *
     * @param expected 預期的呼叫
     */
    private fun assertCalls(vararg expected: List<Any>) {
        assertEquals(expected.toList(), edits.writes)
    }

    /**
     * 計算筆數的呼叫
     *
     * @param name 付款方式名稱
     * @return 替身記下的內容
     */
    private fun counted(name: String): List<Any> = listOf("countOrders", name)

    /**
     * 寫入編輯的呼叫
     *
     * @param base 比對用的原本內容
     * @param newName 新名稱
     * @param isCardless 新的無卡分類
     * @param isBankTransfer 新的銀行匯款分類
     * @return 替身記下的內容
     */
    private fun applied(
        base: PaymentMethodInfo,
        newName: String,
        isCardless: Boolean = false,
        isBankTransfer: Boolean = false,
    ): List<Any> = listOf("applyPaymentMethodEdit", base, newName, flags(isCardless, isBankTransfer))

    /**
     * 讀取成功的結果
     *
     * @param catalog 讀到的主檔
     * @return 沒有失敗種類的結果
     */
    private fun read(catalog: LookupCatalog): LookupCatalogReadResult = LookupCatalogReadResult(catalog, emptyMap())

    /**
     * 付款方式的分類
     *
     * @param isCardless 是否為無卡付款
     * @param isBankTransfer 是否為銀行匯款
     * @return 分類
     */
    private fun flags(isCardless: Boolean = false, isBankTransfer: Boolean = false): PaymentMethodFlags =
        PaymentMethodFlags(isCardless, isBankTransfer)

    /**
     * 一筆付款方式
     *
     * @param name 名稱
     * @param isCardless 是否為無卡付款
     * @param isBankTransfer 是否為銀行匯款
     * @return 付款方式
     */
    private fun method(
        name: String,
        isCardless: Boolean = false,
        isBankTransfer: Boolean = false,
    ): PaymentMethodInfo = PaymentMethodInfo(name, flags(isCardless, isBankTransfer))

    /**
     * 清單的一列
     *
     * @param name 名稱
     * @param isCardless 是否顯示無卡分類
     * @param isBankTransfer 是否顯示銀行匯款分類
     * @return 一列
     */
    private fun item(
        name: String,
        isCardless: Boolean = false,
        isBankTransfer: Boolean = false,
    ): PaymentMethodRow = PaymentMethodRow(name, isCardless, isBankTransfer)

    /**
     * 讀到項目的內容
     *
     * @param items 清單的列
     * @param isRefreshFailed 最近一次讀取是否失敗
     * @return 清單內容
     */
    private fun loaded(
        vararg items: PaymentMethodRow,
        isRefreshFailed: Boolean = false,
    ): PaymentMethodManagementContent = PaymentMethodManagementContent.Loaded(items.toList(), isRefreshFailed)

    /**
     * 開啟中的新增表單
     *
     * @param name 輸入中的名稱
     * @param isCardless 是否開啟無卡分類
     * @param isBankTransfer 是否開啟銀行匯款分類
     * @param isSaving 是否存檔中
     * @param isConfirming 是否正在確認捨棄
     * @param problem 上次失敗的原因
     * @return 表單
     */
    private fun adding(
        name: String = "",
        isCardless: Boolean = false,
        isBankTransfer: Boolean = false,
        isSaving: Boolean = false,
        isConfirming: Boolean = false,
        problem: LookupFormProblem? = null,
    ): PaymentMethodManagementForm = PaymentMethodManagementForm.Add(
        emptyLookupAddForm(hasClassification = true).copy(
            name = name,
            isCardless = isCardless,
            isBankTransfer = isBankTransfer,
            isSaving = isSaving,
            isDiscardConfirmationPresented = isConfirming,
            problem = problem,
        ),
    )

    /**
     * 開啟中的編輯表單
     *
     * @param base 開啟表單時讀到的付款方式
     * @param name 輸入中的名稱
     * @param isCardless 輸入中的無卡分類
     * @param isBankTransfer 輸入中的銀行匯款分類
     * @param isSaving 是否存檔中
     * @param isConfirming 是否正在確認捨棄
     * @param affectedOrderCount 等待確認的回溯更正要重新計算的筆數；`null` 代表沒有在等待
     * @param problem 上次失敗的原因
     * @return 表單
     */
    private fun editing(
        base: PaymentMethodInfo,
        name: String = base.name,
        isCardless: Boolean = base.flags.isCardless,
        isBankTransfer: Boolean = base.flags.isBankTransfer,
        isSaving: Boolean = false,
        isConfirming: Boolean = false,
        affectedOrderCount: Int? = null,
        problem: LookupFormProblem? = null,
    ): PaymentMethodManagementForm = PaymentMethodManagementForm.Edit(
        PaymentMethodEditForm(
            originalName = base.name,
            originalIsCardless = base.flags.isCardless,
            originalIsBankTransfer = base.flags.isBankTransfer,
            name = name,
            isCardless = isCardless,
            isBankTransfer = isBankTransfer,
            isSaving = isSaving,
            isDiscardConfirmationPresented = isConfirming,
            correction = affectedOrderCount?.let(::PaymentMethodCorrection),
            problem = problem,
        ),
    )
}

/** 受測畫面的測試器 */
private typealias PaymentTester =
    StoreTester<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput>
