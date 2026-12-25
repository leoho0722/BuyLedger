@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.management

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.data.LedgerManagedLookupKind
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupRenameOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.lookups.FakeLookupEdits
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.emptyLookupAddForm
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.testStore
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest

/** 測試類別與對帳狀態管理畫面的 Store：讀取、新增、改名、刪除與失敗 */
class LookupManagementStoreTest {

    /** 由測試送出結果的主檔查詢；每個測試各有一個 */
    private val source = FakeLedgerQuerySource<LookupCatalogReadResult>()

    /** 測試使用的主檔 */
    private val catalog = LookupCatalog(categories = listOf("服飾", "美妝"), reconciliationStatuses = listOf("待對帳"))

    /** 記下寫入的替身 */
    private val edits = FakeLookupEdits(catalog)

    /** 寫入與讀取失敗時的原因 */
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

    /** 驗證讀到主檔時列出這個畫面管理的種類 */
    @Test
    fun results_讀到主檔_列出自己這一種的名稱() = testReading {
        // Given
        send(Started)

        // When / Then
        receiveCatalog(catalog) { copy(content = loaded("服飾", "美妝")) }
    }

    // spectra-scenario: lookup-management / Empty state when no items exist
    /** 驗證沒有任何項目時是空清單，不是讀取失敗 */
    @Test
    fun results_沒有項目_顯示空清單() = testReading {
        // Given
        send(Started)

        // When / Then
        receiveCatalog(LookupCatalog()) { copy(content = loaded()) }
    }

    // spectra-scenario: lookup-management / Empty state when no reconciliation statuses exist
    /** 驗證對帳狀態管理畫面沒有任何項目時是空清單 */
    @Test
    fun results_沒有對帳狀態_顯示空清單() = testReading(LedgerManagedLookupKind.RECONCILIATION_STATUS) {
        // Given
        send(Started)

        // When / Then
        receiveCatalog(LookupCatalog(categories = listOf("服飾"))) { copy(content = loaded()) }
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /** 驗證第一次讀取自己這一種就失敗時顯示載入失敗，之後讀到時恢復 */
    @Test
    fun results_第一次讀取失敗_顯示載入失敗直到之後讀到() = testReading {
        // Given
        send(Started)

        // When
        receiveFailedKind(LookupCatalogKind.CATEGORY) { copy(content = LookupManagementContent.Failed) }

        // Then
        receiveCatalog(catalog) { copy(content = loaded("服飾", "美妝")) }
    }

    /** 驗證讀過之後自己這一種讀取失敗時保留項目並標示失敗 */
    @Test
    fun results_讀過之後讀取失敗_保留項目並標示失敗() = testReading {
        // Given
        send(Started)
        receiveCatalog(catalog) { copy(content = loaded("服飾", "美妝")) }

        // When / Then
        receiveFailedKind(LookupCatalogKind.CATEGORY) {
            copy(content = loaded("服飾", "美妝", isRefreshFailed = true))
        }
    }

    /** 驗證其他種類讀取失敗不影響這個畫面 */
    @Test
    fun results_其他種類讀取失敗_自己的種類照常載入() = testReading {
        // Given
        send(Started)
        val result = LookupCatalogReadResult(catalog, mapOf(LookupCatalogKind.FEE_ITEM to failure))

        // When
        source.succeed(result)

        // Then
        receive(CatalogReceived(result)) { copy(content = loaded("服飾", "美妝")) }
    }

    /** 驗證整次讀取失敗時顯示載入失敗 */
    @Test
    fun results_整次讀取失敗_顯示載入失敗() = testReading {
        // Given
        send(Started)

        // When
        source.fail()

        // Then
        receive(CatalogLoadFailed) { copy(content = LookupManagementContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /** 驗證載入失敗後重試會要求查詢重新讀取，失敗的訊息留到讀取成功才消失 */
    @Test
    fun send_載入失敗後重試_失敗保留到讀取成功() = testReading {
        // Given
        send(Started)
        receiveFailedKind(LookupCatalogKind.CATEGORY) { copy(content = LookupManagementContent.Failed) }

        // When
        send(LookupManagementIntent.RetryRequested)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, source.reloadCount)
        receiveCatalog(catalog) { copy(content = loaded("服飾", "美妝")) }
    }

    /** 驗證新增開啟只有名稱的表單 */
    @Test
    fun send_點擊新增_開啟名稱型表單() = testForms {
        // Given / When / Then
        send(LookupManagementIntent.AddTapped) { copy(form = addForm()) }
    }

    // spectra-scenario: lookup-management / Add a lookup item
    /** 驗證新增寫入去掉頭尾空白的名稱，成功後關閉表單 */
    @Test
    fun send_新增名稱含前後空白_寫入修剪後名稱並關閉表單() = testForms {
        // Given
        send(LookupManagementIntent.AddTapped) { copy(form = addForm()) }
        send(LookupManagementIntent.NameChanged(" 飾品\n")) { copy(form = addForm(" 飾品\n")) }

        // When
        send(LookupManagementIntent.SaveTapped) { copy(form = addForm(" 飾品\n", isSaving = true)) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertCalls(listOf("addItem", LookupKind.CATEGORY, addition("飾品")))
    }

    /** 驗證名稱只有空白時不寫入，表單保持開啟 */
    @Test
    fun send_新增名稱為空白_不寫入且表單保持開啟() = testForms {
        // Given
        send(LookupManagementIntent.AddTapped) { copy(form = addForm()) }
        send(LookupManagementIntent.NameChanged("  ")) { copy(form = addForm("  ")) }

        // When
        send(LookupManagementIntent.SaveTapped)

        // Then
        assertCalls()
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed / failure messages per operation
    /** 驗證新增寫入失敗時表單保持開啟、保留輸入並顯示原因，可以再送出 */
    @Test
    fun send_新增寫入失敗_保留輸入並可以再次送出() = testForms {
        // Given
        edits.catalogResult = PersistenceResult.Failure(failure)
        send(LookupManagementIntent.AddTapped) { copy(form = addForm()) }
        send(LookupManagementIntent.NameChanged("飾品")) { copy(form = addForm("飾品")) }

        // When
        send(LookupManagementIntent.SaveTapped) { copy(form = addForm("飾品", isSaving = true)) }

        // Then
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) {
            copy(form = addForm("飾品", problem = LookupFormProblem.SAVE_FAILED))
        }
        send(LookupManagementIntent.SaveTapped) { copy(form = addForm("飾品", isSaving = true)) }
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) {
            copy(form = addForm("飾品", problem = LookupFormProblem.SAVE_FAILED))
        }
        assertEquals(2, edits.calls.size)
    }

    /** 驗證改名直接開啟帶著原名稱的表單 */
    @Test
    fun send_點擊改名_開啟帶原名稱的表單() = testForms {
        // Given / When / Then
        send(LookupManagementIntent.RenameTapped("服飾")) { copy(form = renameForm()) }
    }

    /** 驗證改名成空白、原名稱或只多頭尾空白時不寫入，而且不算有未儲存的輸入 */
    @Test
    fun send_改名為空白或原名稱_不寫入且表單保持開啟() = testForms {
        // Given
        send(LookupManagementIntent.RenameTapped("服飾")) { copy(form = renameForm()) }

        for (name in listOf("", "  ", "服飾", " 服飾 ")) {
            // When
            send(LookupManagementIntent.NameChanged(name)) { copy(form = renameForm(name)) }
            send(LookupManagementIntent.SaveTapped)

            // Then
            assertCalls()
        }
        send(LookupManagementIntent.CancelTapped) { copy(form = null) }
    }

    // spectra-scenario: lookup-management / Rename a lookup item
    /** 驗證改名寫入去掉頭尾空白的新名稱，成功後關閉表單 */
    @Test
    fun send_改名成功_寫入改名並關閉表單() = testForms {
        // Given
        send(LookupManagementIntent.RenameTapped("服飾")) { copy(form = renameForm()) }
        send(LookupManagementIntent.NameChanged(" 衣物 ")) { copy(form = renameForm(" 衣物 ")) }

        // When
        send(LookupManagementIntent.SaveTapped) { copy(form = renameForm(" 衣物 ", isSaving = true)) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertCalls(listOf("renameItem", LookupManagedKind.CATEGORY, LookupItemRename("服飾", "衣物")))
    }

    /** 驗證改名寫入失敗時保留輸入並顯示原因 */
    @Test
    fun send_改名寫入失敗_表單保持開啟並保留輸入() = testForms {
        // Given
        edits.renameResult = PersistenceResult.Failure(failure)
        send(LookupManagementIntent.RenameTapped("服飾")) { copy(form = renameForm()) }
        send(LookupManagementIntent.NameChanged("衣物")) { copy(form = renameForm("衣物")) }

        // When
        send(LookupManagementIntent.SaveTapped) { copy(form = renameForm("衣物", isSaving = true)) }

        // Then
        receive(SaveFailed(LookupFormProblem.SAVE_FAILED)) {
            copy(form = renameForm("衣物", problem = LookupFormProblem.SAVE_FAILED))
        }
    }

    /** 驗證原名稱已在別處改過時保留輸入、顯示已在別處刪除，而且不能再送出 */
    @Test
    fun send_改名時原名稱已在別處改過_保留輸入且不能再送出() = testForms {
        // Given
        edits.renameResult = PersistenceResult.Success(LookupRenameOutcome.Conflict)
        send(LookupManagementIntent.RenameTapped("服飾")) { copy(form = renameForm()) }
        send(LookupManagementIntent.NameChanged("衣物")) { copy(form = renameForm("衣物")) }
        send(LookupManagementIntent.SaveTapped) { copy(form = renameForm("衣物", isSaving = true)) }

        // When
        receive(SaveFailed(LookupFormProblem.REMOVED_ELSEWHERE)) {
            copy(form = renameForm("衣物", problem = LookupFormProblem.REMOVED_ELSEWHERE))
        }
        send(LookupManagementIntent.SaveTapped)

        // Then
        assertEquals(1, edits.calls.size)
    }

    /** 驗證沒有輸入的表單按取消直接關閉 */
    @Test
    fun send_取消沒有輸入的表單_直接關閉() = testForms {
        // Given
        send(LookupManagementIntent.AddTapped) { copy(form = addForm()) }
        send(LookupManagementIntent.CancelTapped) { copy(form = null) }
        send(LookupManagementIntent.RenameTapped("服飾")) { copy(form = renameForm()) }

        // When / Then
        send(LookupManagementIntent.CancelTapped) { copy(form = null) }
    }

    /** 驗證有輸入的新增與改名表單先確認捨棄；繼續編輯時保留輸入，確認後才關閉 */
    @Test
    fun send_取消有輸入的表單_確認後才關閉() = testForms {
        val cases = listOf(
            Triple(LookupManagementIntent.AddTapped, addForm("衣物"), addForm("衣物", isConfirming = true)),
            Triple(
                LookupManagementIntent.RenameTapped("服飾"),
                renameForm("衣物"),
                renameForm("衣物", isConfirming = true),
            ),
        )
        for ((open, typed, confirming) in cases) {
            // Given
            val opened = if (open == LookupManagementIntent.AddTapped) addForm() else renameForm()
            send(open) { copy(form = opened) }
            send(LookupManagementIntent.NameChanged("衣物")) { copy(form = typed) }
            send(LookupManagementIntent.DiscardConfirmed)

            // When
            send(LookupManagementIntent.CancelTapped) { copy(form = confirming) }
            send(LookupManagementIntent.DiscardCancelled) { copy(form = typed) }
            send(LookupManagementIntent.CancelTapped) { copy(form = confirming) }

            // Then
            send(LookupManagementIntent.DiscardConfirmed) { copy(form = null) }
        }
    }

    /** 驗證新增存檔途中不能修改、關閉或再次送出，只寫入一次 */
    @Test
    fun send_新增存檔途中_不能修改關閉或再次送出() = testForms {
        // Given
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        send(LookupManagementIntent.AddTapped) { copy(form = addForm()) }
        send(LookupManagementIntent.NameChanged("飾品")) { copy(form = addForm("飾品")) }
        send(LookupManagementIntent.SaveTapped) { copy(form = addForm("飾品", isSaving = true)) }
        testScope.testScheduler.runCurrent()

        // When
        send(LookupManagementIntent.NameChanged("別的"))
        send(LookupManagementIntent.CancelTapped)
        send(LookupManagementIntent.DiscardConfirmed)
        send(LookupManagementIntent.SaveTapped)
        gate.complete(Unit)

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(1, edits.calls.size)
    }

    /** 驗證改名存檔途中不能修改、關閉或再次送出，只寫入一次 */
    @Test
    fun send_改名存檔途中_不能修改關閉或再次送出() = testForms {
        // Given
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        send(LookupManagementIntent.RenameTapped("服飾")) { copy(form = renameForm()) }
        send(LookupManagementIntent.NameChanged("衣物")) { copy(form = renameForm("衣物")) }
        send(LookupManagementIntent.SaveTapped) { copy(form = renameForm("衣物", isSaving = true)) }
        testScope.testScheduler.runCurrent()

        // When
        send(LookupManagementIntent.NameChanged("別的"))
        send(LookupManagementIntent.CancelTapped)
        send(LookupManagementIntent.DiscardConfirmed)
        send(LookupManagementIntent.SaveTapped)
        gate.complete(Unit)

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(1, edits.calls.size)
    }

    /** 驗證刪除先呈現確認，取消時不寫入 */
    @Test
    fun send_取消刪除_不寫入() = testForms {
        // Given
        send(LookupManagementIntent.DeleteTapped("服飾")) { copy(deletionCandidate = "服飾") }

        // When
        send(LookupManagementIntent.DeleteCancelled) { copy(deletionCandidate = null) }
        send(LookupManagementIntent.DeleteConfirmed)

        // Then
        assertCalls()
    }

    // spectra-scenario: lookup-management / Deleting removes the value from every consumer
    // spectra-scenario: lookup-management / Delete a lookup item
    /** 驗證確認後刪除一次，重複確認不會再寫 */
    @Test
    fun send_確認刪除項目_寫入一次() = testForms {
        // Given
        send(LookupManagementIntent.DeleteTapped("服飾")) { copy(deletionCandidate = "服飾") }

        // When
        send(LookupManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }
        send(LookupManagementIntent.DeleteConfirmed)

        // Then
        receive(DeleteSucceeded)
        assertCalls(listOf("removeItem", LookupKind.CATEGORY, "服飾"))
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed / failure messages per operation
    // spectra-scenario: lookup-management / Dismissing a failure notice clears it
    /** 驗證刪除失敗時清單不變並顯示通知，關閉後通知消失 */
    @Test
    fun send_刪除寫入失敗_顯示通知且保留項目() = testReading {
        // Given
        edits.catalogResult = PersistenceResult.Failure(failure)
        send(Started)
        receiveCatalog(catalog) { copy(content = loaded("服飾", "美妝")) }
        send(LookupManagementIntent.DeleteTapped("服飾")) { copy(deletionCandidate = "服飾") }

        // When
        send(LookupManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }
        receive(DeleteFailed) { copy(notice = LookupManagementNotice.DELETE_FAILED) }

        // Then
        send(LookupManagementIntent.NoticeDismissed) { copy(notice = null) }
    }

    // spectra-scenario: lookup-management / A notice that arrives while a form is open appears after the form closes / a delete that fails while the add form is open
    /** 驗證刪除在新增表單開著時失敗，表單內容不變，通知留到表單關閉之後 */
    @Test
    fun send_新增表單開著時刪除失敗_表單不變且通知留到關閉後() = testForms {
        // Given
        val removal = CompletableDeferred<Unit>()
        edits.catalogResult = PersistenceResult.Failure(failure)
        edits.beforeReturn = { removal.await() }
        send(LookupManagementIntent.DeleteTapped("服飾")) { copy(deletionCandidate = "服飾") }
        send(LookupManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }
        send(LookupManagementIntent.AddTapped) { copy(form = addForm()) }

        // When
        removal.complete(Unit)
        receive(DeleteFailed) { copy(notice = LookupManagementNotice.DELETE_FAILED) }

        // Then
        send(LookupManagementIntent.CancelTapped) { copy(form = null) }
        send(LookupManagementIntent.NoticeDismissed) { copy(notice = null) }
    }

    /** 驗證對帳狀態管理畫面的讀取與三種寫入都用對帳狀態的種類 */
    @Test
    fun send_對帳狀態的寫入_使用對帳狀態的種類() = testReading(LedgerManagedLookupKind.RECONCILIATION_STATUS) {
        // Given
        send(Started)
        receiveCatalog(catalog) { copy(content = loaded("待對帳")) }

        // When
        send(LookupManagementIntent.AddTapped) { copy(form = addForm()) }
        send(LookupManagementIntent.NameChanged("已對帳")) { copy(form = addForm("已對帳")) }
        send(LookupManagementIntent.SaveTapped) { copy(form = addForm("已對帳", isSaving = true)) }
        receive(SaveSucceeded) { copy(form = null) }
        send(LookupManagementIntent.RenameTapped("待對帳")) { copy(form = renameForm("待對帳", originalName = "待對帳")) }
        send(LookupManagementIntent.NameChanged("未對帳")) {
            copy(form = renameForm("未對帳", originalName = "待對帳"))
        }
        send(LookupManagementIntent.SaveTapped) {
            copy(form = renameForm("未對帳", originalName = "待對帳", isSaving = true))
        }
        receive(SaveSucceeded) { copy(form = null) }
        send(LookupManagementIntent.DeleteTapped("待對帳")) { copy(deletionCandidate = "待對帳") }
        send(LookupManagementIntent.DeleteConfirmed) { copy(deletionCandidate = null) }
        receive(DeleteSucceeded)

        // Then
        assertCalls(
            listOf("addItem", LookupKind.RECONCILIATION_STATUS, addition("已對帳")),
            listOf("renameItem", LookupManagedKind.RECONCILIATION_STATUS, LookupItemRename("待對帳", "未對帳")),
            listOf("removeItem", LookupKind.RECONCILIATION_STATUS, "待對帳"),
        )
    }

    /** 驗證新增、改名與刪除送出後同一輪關閉，仍各寫入一次 */
    @Test
    fun close_送出後同一輪關閉_仍寫入一次() = runTest {
        val cases = listOf(
            listOf(
                LookupManagementIntent.AddTapped,
                LookupManagementIntent.NameChanged("飾品"),
                LookupManagementIntent.SaveTapped,
                LookupManagementIntent.SaveTapped,
            ),
            listOf(
                LookupManagementIntent.RenameTapped("服飾"),
                LookupManagementIntent.NameChanged("衣物"),
                LookupManagementIntent.SaveTapped,
                LookupManagementIntent.SaveTapped,
            ),
            listOf(
                LookupManagementIntent.DeleteTapped("服飾"),
                LookupManagementIntent.DeleteConfirmed,
                LookupManagementIntent.DeleteConfirmed,
            ),
        )
        for (intents in cases) {
            // Given
            edits.calls.clear()
            val store = openStore(makeTestRuntime())

            // When
            intents.forEach(store::send)
            store.close()
            testScheduler.runCurrent()

            // Then
            assertEquals(1, edits.calls.size)
        }
    }

    /** 驗證關閉後才知道寫入失敗時，告知使用者的次數加一 */
    @Test
    fun close_寫入在關閉後失敗_告知使用者一次() = runTest {
        // Given
        edits.catalogResult = PersistenceResult.Failure(failure)
        val reporter = RecordingFaultReporter()
        val runtime = makeTestRuntime(reporter)
        val store = openStore(runtime)
        store.send(LookupManagementIntent.AddTapped)
        store.send(LookupManagementIntent.NameChanged("飾品"))

        // When
        store.send(LookupManagementIntent.SaveTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
        assertEquals(listOf(StoreFaultKind.LATE_COMMIT_FAILED), reporter.faults.map { it.kind })
    }

    /** 驗證關閉後才發現改名衝突時同樣告知使用者，記錄的代碼不含名稱 */
    @Test
    fun close_改名衝突在關閉後才發生_告知使用者() = runTest {
        // Given
        edits.renameResult = PersistenceResult.Success(LookupRenameOutcome.Conflict)
        val reporter = RecordingFaultReporter()
        val runtime = makeTestRuntime(reporter)
        val store = openStore(runtime)
        store.send(LookupManagementIntent.RenameTapped("服飾"))
        store.send(LookupManagementIntent.NameChanged("衣物"))

        // When
        store.send(LookupManagementIntent.SaveTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
        assertEquals(
            listOf("LookupManagementReducer：RENAME_ITEM，LookupRenameConflict"),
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
    ): Store<LookupManagementState, LookupManagementIntent, LookupManagementOutput> =
        Store(LookupManagementReducer(source, edits, LedgerManagedLookupKind.CATEGORY), runtime)

    /**
     * 測試會訂閱主檔的流程，結束時訂閱還在
     *
     * @param kind 畫面管理的主檔種類
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testReading(
        kind: LedgerManagedLookupKind = LedgerManagedLookupKind.CATEGORY,
        body: suspend ManagementTester.() -> Unit,
    ): TestResult = testStore(
        makeReducer = { LookupManagementReducer(source, edits, kind) },
        runningEffects = setOf<EffectKey>(LookupManagementEffectKey.OBSERVE_CATALOG),
        body = body,
    )

    /**
     * 測試不需要讀取主檔的表單與刪除流程
     *
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testForms(body: suspend ManagementTester.() -> Unit): TestResult = testStore(
        makeReducer = { LookupManagementReducer(source, edits, LedgerManagedLookupKind.CATEGORY) },
        body = body,
    )

    /**
     * 讓查詢讀到 [catalog] 並說明狀態變化
     *
     * @param catalog 讀到的主檔
     * @param change 由目前的狀態算出預期的狀態
     */
    private fun ManagementTester.receiveCatalog(
        catalog: LookupCatalog,
        change: LookupManagementState.() -> LookupManagementState,
    ) {
        val result = LookupCatalogReadResult(catalog, emptyMap())
        source.succeed(result)
        receive(CatalogReceived(result), change)
    }

    /**
     * 讓查詢回報一種主檔讀取失敗並說明狀態變化
     *
     * @param kind 讀取失敗的種類
     * @param change 由目前的狀態算出預期的狀態
     */
    private fun ManagementTester.receiveFailedKind(
        kind: LookupCatalogKind,
        change: LookupManagementState.() -> LookupManagementState,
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
     * 比對依序發生的寫入
     *
     * @param expected 預期的呼叫
     */
    private fun assertCalls(vararg expected: List<Any>) {
        assertEquals(expected.toList(), edits.calls.toList())
    }

    /**
     * 讀到項目的內容
     *
     * @param names 項目名稱
     * @param isRefreshFailed 最近一次讀取是否失敗
     * @return 清單內容
     */
    private fun loaded(vararg names: String, isRefreshFailed: Boolean = false): LookupManagementContent =
        LookupManagementContent.Loaded(names.toList(), isRefreshFailed)

    /**
     * 只有名稱的新增內容
     *
     * @param name 名稱
     * @return 兩種分類都是 `false` 的內容
     */
    private fun addition(name: String): LookupItemAddition =
        LookupItemAddition(name, PaymentMethodFlags(isCardless = false, isBankTransfer = false))

    /**
     * 開啟中的新增表單
     *
     * @param name 輸入中的名稱
     * @param isSaving 是否存檔中
     * @param isConfirming 是否正在確認捨棄
     * @param problem 上次失敗的原因
     * @return 表單
     */
    private fun addForm(
        name: String = "",
        isSaving: Boolean = false,
        isConfirming: Boolean = false,
        problem: LookupFormProblem? = null,
    ): LookupManagementForm {
        val form: LookupAddForm = emptyLookupAddForm(hasClassification = false)
        return LookupManagementForm.Add(
            form.copy(
                name = name,
                isSaving = isSaving,
                isDiscardConfirmationPresented = isConfirming,
                problem = problem,
            ),
        )
    }

    /**
     * 開啟中的改名表單
     *
     * @param name 輸入中的名稱
     * @param originalName 改名前的名稱
     * @param isSaving 是否存檔中
     * @param isConfirming 是否正在確認捨棄
     * @param problem 上次失敗的原因
     * @return 表單
     */
    private fun renameForm(
        name: String = "服飾",
        originalName: String = "服飾",
        isSaving: Boolean = false,
        isConfirming: Boolean = false,
        problem: LookupFormProblem? = null,
    ): LookupManagementForm = LookupManagementForm.Rename(
        LookupRenameForm(originalName, name, isSaving, isConfirming, problem),
    )
}

/** 受測畫面的測試器 */
private typealias ManagementTester =
    StoreTester<LookupManagementState, LookupManagementIntent, LookupManagementOutput>
