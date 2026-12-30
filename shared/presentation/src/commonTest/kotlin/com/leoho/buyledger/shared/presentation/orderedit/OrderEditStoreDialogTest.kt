package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderSaveOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.lookups.FakeLookupEdits
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 寫入途中離開新增表單的測試使用的選項名稱 */
private const val PENDING_NAME = "新選項"

/** 沒有任何分類的付款方式 */
private val noFlags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)

/**
 * 寫入途中離開新增表單的一種主檔
 *
 * @property kind 主檔種類
 * @property picker 按下新增的選擇器
 * @property written 寫入成功之後的主檔
 * @property laterChoice 離開之後使用者另外選的內容
 * @property options 這種主檔可以選的名稱
 */
private class PendingOption(
    val kind: OrderEditOptionKind,
    val picker: OrderEditPicker,
    val written: LookupCatalog,
    val laterChoice: OrderEditIntent,
    val options: (OrderEditOptions) -> List<String>,
)

/** 測試訂單表單的捨棄確認、新增主檔選項與照片 */
class OrderEditStoreDialogTest {

    /** 四種主檔寫入途中離開的內容；訂單來源先選好蝦皮 */
    private val pendingOptions = listOf(
        PendingOption(
            kind = OrderEditOptionKind.ORDER_SOURCE,
            picker = OrderEditPicker.ORDER_SOURCE,
            written = formCatalog.copy(
                orderSourceInfos =
                formCatalog.orderSourceInfos + OrderSourceInfo(PENDING_NAME, emptyList(), emptyList()),
            ),
            laterChoice = OrderEditIntent.OrderSourceSelected("官網"),
            options = OrderEditOptions::orderSources,
        ),
        PendingOption(
            kind = OrderEditOptionKind.CATEGORY,
            picker = OrderEditPicker.CATEGORY,
            written = formCatalog.copy(categories = formCatalog.categories + PENDING_NAME),
            laterChoice = OrderEditIntent.CategorySelected("玩具"),
            options = OrderEditOptions::categories,
        ),
        PendingOption(
            kind = OrderEditOptionKind.PAYMENT_METHOD,
            picker = OrderEditPicker.PAYMENT_METHOD,
            written = catalogAccepting(PENDING_NAME, "蝦皮", "0.03"),
            laterChoice = OrderEditIntent.PaymentMethodSelected("信用卡"),
            options = OrderEditOptions::paymentMethods,
        ),
        PendingOption(
            kind = OrderEditOptionKind.RECONCILIATION_STATUS,
            picker = OrderEditPicker.RECONCILIATION_STATUS,
            written = formCatalog.copy(reconciliationStatuses = formCatalog.reconciliationStatuses + PENDING_NAME),
            laterChoice = OrderEditIntent.ReconciliationStatusSelected("待對帳"),
            options = OrderEditOptions::reconciliationStatuses,
        ),
    )

    // spectra-scenario: sheet-dismissal-safeguard / Cancel without changes dismisses directly
    // spectra-scenario: sheet-dismissal-safeguard / Presentation state does not make the sheet dirty
    /** 驗證沒有修改時取消直接關閉，開關選擇器不算修改 */
    @Test
    fun cancel_沒有修改_直接關閉() = existingOrderTest(formOrder(), photoHashes = listOf("a")) {
        // Given
        send(OrderEditIntent.PickerOpened(OrderEditPicker.ORDER_SOURCE), OrderEditIntent.PickerDismissed)
        assertFalse(flags.isDirty)
        assertFalse(flags.isDismissalBlocked)

        // When
        send(OrderEditIntent.CancelTapped)

        // Then
        assertEquals(OrderEditPhase.Closed, content.phase)
        assertNull(store.state.value.draft)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.CloseRequested), takeOutputs())
    }

    // spectra-scenario: sheet-dismissal-safeguard / Cancel with unsaved changes asks for confirmation
    // spectra-scenario: sheet-dismissal-safeguard / Keep editing returns to the form
    // spectra-scenario: sheet-dismissal-safeguard / Dirty state is derived from the state of the store
    /** 驗證有修改時取消先確認，繼續編輯時保留輸入 */
    @Test
    fun cancel_有修改_確認後可繼續編輯() = existingOrderTest(formOrder()) {
        // Given
        send(OrderEditIntent.CustomerNameChanged("新名稱"))
        assertTrue(flags.isDismissalBlocked)

        // When
        send(OrderEditIntent.CancelTapped)

        // Then
        assertTrue(content.isDiscardConfirmationPresented)
        send(OrderEditIntent.SaveTapped)
        assertTrue(orderEdits.calls.isEmpty())
        send(OrderEditIntent.DiscardCancelled)
        assertFalse(content.isDiscardConfirmationPresented)
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals("新名稱", form.customerName)
        assertTrue(takeOutputs().isEmpty())
    }

    // spectra-scenario: sheet-dismissal-safeguard / Discard confirmed dismisses without saving
    /** 驗證確認捨棄後關閉而且不寫入，並刪除暫存照片 */
    @Test
    fun discard_確認捨棄_關閉而且刪除暫存照片() = orderEditTest {
        // Given
        send(OrderEditIntent.DiscardConfirmed)
        assertEquals(OrderEditPhase.Editing, content.phase)
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0), OrderEditIntent.CancelTapped)

        // When
        send(OrderEditIntent.DiscardConfirmed)

        // Then
        assertEquals(OrderEditPhase.Closed, content.phase)
        assertTrue(orderEdits.calls.isEmpty())
        assertEquals(listOf(listOf("/staging/1.jpg")), stagedPhotos.discarded)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.CloseRequested), takeOutputs())
    }

    /** 驗證確認捨棄後同一輪關閉 Store，仍刪除暫存照片一次 */
    @Test
    fun close_捨棄後同一輪關閉_仍刪除暫存照片() = orderEditTest {
        // Given
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0), OrderEditIntent.CancelTapped)

        // When
        store.send(OrderEditIntent.DiscardConfirmed)
        store.close()
        run()

        // Then
        assertEquals(listOf(listOf("/staging/1.jpg")), stagedPhotos.discarded)
        assertEquals(0L, runtime.lateFailureCount.value)
    }

    /** 驗證沒有確認捨棄就關閉 Store 時不刪除暫存照片，草稿還能還原 */
    @Test
    fun close_沒有捨棄就關閉_保留暫存照片() = orderEditTest {
        // Given
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0))

        // When
        store.close()
        run()

        // Then
        assertEquals(emptyList(), stagedPhotos.discarded)
    }

    /** 驗證刪除暫存照片失敗時照常關閉，只記錄而不告知使用者 */
    @Test
    fun discard_刪除暫存照片失敗_照常關閉並只記錄() = orderEditTest {
        // Given
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0), OrderEditIntent.CancelTapped)
        stagedPhotos.discardFailure = IllegalStateException("刪不掉")

        // When
        send(OrderEditIntent.DiscardConfirmed)

        // Then
        assertEquals(OrderEditPhase.Closed, content.phase)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.CloseRequested), takeOutputs())
        assertEquals(0L, runtime.lateFailureCount.value)
        expectFault(StoreFaultKind.EFFECT_FAILED)
    }

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    // spectra-scenario: sheet-nested-presentation / Adding an option on Android selects it
    /** 驗證在付款方式選擇器新增的付款方式由目前訂單來源接受並選起，帶入新組合的費用 */
    @Test
    fun addOption_新增付款方式_來源接受並選取() = orderEditTest {
        // Given
        send(
            OrderEditIntent.OrderSourceSelected("官網"),
            OrderEditIntent.PickerOpened(OrderEditPicker.PAYMENT_METHOD),
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.PAYMENT_METHOD),
            OrderEditIntent.AddOptionNameChanged("  街口支付 "),
        )
        assertEquals(true, content.addOption?.form?.hasClassification)
        lookupEdits.catalogResult = PersistenceResult.Success(catalogAccepting("街口支付", "官網", "0.03"))

        // When
        send(OrderEditIntent.AddOptionSubmitted)

        // Then
        assertEquals(
            listOf<Any>("addAcceptedPaymentMethod", "官網", LookupItemAddition("街口支付", noFlags)),
            lookupEdits.calls.last(),
        )
        assertEquals("街口支付", form.paymentMethod)
        assertEquals(listOf("金流手續費" to "3"), form.sourceFees.map { it.name to it.value.value })
        assertTrue("街口支付" in editor.options.paymentMethods)
        assertNull(content.addOption)
        assertNull(content.presentedPicker)
    }

    /** 驗證新增訂單來源後選起它，原本的付款方式不被接受而清空並要求重選 */
    @Test
    fun addOption_新增訂單來源_清空付款方式() = orderEditTest {
        // Given
        send(
            OrderEditIntent.OrderSourceSelected("蝦皮"),
            OrderEditIntent.PaymentMethodSelected("信用卡"),
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.ORDER_SOURCE),
            OrderEditIntent.AddOptionNameChanged("新來源"),
        )
        lookupEdits.catalogResult = PersistenceResult.Success(
            formCatalog.copy(
                orderSourceInfos = formCatalog.orderSourceInfos +
                    OrderSourceInfo(name = "新來源", fees = emptyList(), acceptedPaymentMethods = emptyList()),
            ),
        )

        // When
        send(OrderEditIntent.AddOptionSubmitted)

        // Then
        assertEquals(
            listOf<Any>("addItem", LookupKind.ORDER_SOURCE, LookupItemAddition("新來源", noFlags)),
            lookupEdits.calls.last(),
        )
        assertEquals("新來源", form.orderSource)
        assertEquals("", form.paymentMethod)
        assertTrue(form.sourceFees.isEmpty())
        assertTrue(flags.needsPaymentMethodSelection)
        assertTrue("新來源" in editor.options.orderSources)
    }

    // spectra-scenario: order-write-integrity / A stored category appears and is selected
    // spectra-scenario: app-layer-boundaries / Cross-feature work goes through the shared repository
    /** 驗證一般訂單新增類別後只選新的類別 */
    @Test
    fun addOption_一般訂單新增類別_取代選取() = orderEditTest {
        // Given
        send(OrderEditIntent.CategorySelected("食品"))

        // When
        addCategory("新類別")

        // Then
        assertEquals(listOf("新類別"), form.categories)
        assertTrue("新類別" in editor.options.categories)
    }

    /** 驗證合併產生的訂單新增類別後接在原本的類別之後 */
    @Test
    fun addOption_合併訂單新增類別_加入選取() = existingOrderTest(formOrder(mergedSourceIds = listOf("O1", "O2"))) {
        // Given / When
        addCategory("新類別")

        // Then
        assertEquals(listOf("食品", "新類別"), form.categories)
    }

    // spectra-scenario: order-write-integrity / A new payment method keeps its flags
    /** 驗證新增的付款方式帶著無卡的分類寫入，選起之後訂單依無卡計算 */
    @Test
    fun addOption_新增無卡付款方式_保留分類() = orderEditTest {
        // Given
        val cardless = PaymentMethodFlags(isCardless = true, isBankTransfer = false)
        send(
            OrderEditIntent.OrderSourceSelected("官網"),
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.PAYMENT_METHOD),
            OrderEditIntent.AddOptionNameChanged("街口支付"),
            OrderEditIntent.AddOptionCardlessChanged(true),
        )
        val catalog = catalogAccepting("街口支付", "官網", "0.03")
        lookupEdits.catalogResult = PersistenceResult.Success(
            catalog.copy(paymentMethods = formCatalog.paymentMethods + PaymentMethodInfo("街口支付", cardless)),
        )

        // When
        send(OrderEditIntent.AddOptionSubmitted)

        // Then
        assertEquals(LookupItemAddition("街口支付", cardless), lookupEdits.calls.last().last())
        assertEquals("街口支付", form.paymentMethod)
        assertTrue(flags.isCardless)
    }

    /** 驗證新增已經存在的付款方式時，分類以主檔為準 */
    @Test
    fun addOption_付款方式已存在_分類以主檔為準() = orderEditTest {
        // Given
        send(
            OrderEditIntent.OrderSourceSelected("官網"),
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.PAYMENT_METHOD),
            OrderEditIntent.AddOptionNameChanged("信用卡"),
            OrderEditIntent.AddOptionCardlessChanged(true),
            OrderEditIntent.AddOptionBankTransferChanged(true),
        )

        // When
        send(OrderEditIntent.AddOptionSubmitted)

        // Then
        assertEquals(
            LookupItemAddition("信用卡", PaymentMethodFlags(isCardless = true, isBankTransfer = true)),
            lookupEdits.calls.last().last(),
        )
        assertEquals("信用卡", form.paymentMethod)
        assertFalse(flags.isCardless)
        assertFalse(flags.showsReconciliationStatus)
    }

    /** 驗證新增選項寫入途中不能修改、關閉或儲存，完成後才選起 */
    @Test
    fun addOption_寫入途中_不能關閉也不能儲存() = orderEditTest {
        // Given
        fillRequiredFields()
        val gate = CompletableDeferred<Unit>()
        lookupEdits.beforeReturn = { gate.await() }
        lookupEdits.catalogResult = PersistenceResult.Success(
            formCatalog.copy(reconciliationStatuses = listOf("待對帳", "新狀態")),
        )
        send(
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.RECONCILIATION_STATUS),
            OrderEditIntent.AddOptionNameChanged("新狀態"),
            OrderEditIntent.AddOptionSubmitted,
        )

        // When
        send(
            OrderEditIntent.AddOptionNameChanged("改名"),
            OrderEditIntent.AddOptionSubmitted,
            OrderEditIntent.AddOptionCancelTapped,
            OrderEditIntent.SaveTapped,
            OrderEditIntent.CancelTapped,
        )

        // Then
        val pending = assertNotNull(content.addOption).form
        assertTrue(pending.isSaving)
        assertEquals("新狀態", pending.name)
        assertEquals("", form.reconciliationStatus)
        assertEquals(listOf("待對帳"), editor.options.reconciliationStatuses)
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertTrue(orderEdits.calls.isEmpty())
        assertEquals(1, lookupEdits.calls.count { it.first() == "addItem" })

        gate.complete(Unit)
        run()
        assertEquals("新狀態", form.reconciliationStatus)
        assertNull(content.addOption)
    }

    /** 驗證新增付款方式完成前訂單來源已經換掉時不選取，仍要求重新選擇 */
    @Test
    fun addOption_完成前已換訂單來源_不選取付款方式() = orderEditTest {
        // Given
        send(OrderEditIntent.OrderSourceSelected("蝦皮"), OrderEditIntent.PaymentMethodSelected("信用卡"))
        val gate = CompletableDeferred<Unit>()
        lookupEdits.beforeReturn = { gate.await() }
        lookupEdits.catalogResult = PersistenceResult.Success(catalogAccepting("街口支付", "蝦皮", "0.03"))
        send(
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.PAYMENT_METHOD),
            OrderEditIntent.AddOptionNameChanged("街口支付"),
            OrderEditIntent.AddOptionSubmitted,
            OrderEditIntent.OrderSourceSelected("IG"),
        )

        // When
        gate.complete(Unit)
        run()

        // Then
        assertEquals("", form.paymentMethod)
        assertTrue(flags.needsPaymentMethodSelection)
        assertNull(content.addOption)
    }

    // spectra-scenario: order-write-integrity / A failed add leaves everything unchanged
    /** 驗證新增失敗時保留輸入與表單，訂單不變 */
    @Test
    fun addOption_寫入失敗_保留輸入() = orderEditTest {
        // Given
        lookupEdits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        addCategory("新類別")

        // Then
        val failed = assertNotNull(content.addOption).form
        assertEquals("新類別", failed.name)
        assertEquals(LookupFormProblem.SAVE_FAILED, failed.problem)
        assertFalse(failed.isSaving)
        assertTrue(form.categories.isEmpty())
        assertFalse("新類別" in editor.options.categories)
    }

    // spectra-scenario: order-write-integrity / A write that finishes after its editor closed changes no other editor
    /** 驗證表單 A 新增類別後關閉，寫入仍會完成，表單 B 看得到新類別而且輸入與已選類別不變 */
    @Test
    fun addOption_關閉後才寫入完成_另一個表單只更新選項() = runTest {
        // Given
        val seed = OrderEditSeed.New(campaignName = null)
        val lookups = FakeLedgerQuerySource<LookupCatalogReadResult>()
        val lookupEdits = FakeLookupEdits(formCatalog)
        val first = OrderEditHarness(this, seed, preferenceCurrency = null, lookups, lookupEdits)
        val second = OrderEditHarness(this, seed, preferenceCurrency = null, lookups, lookupEdits)
        second.run()
        second.fillRequiredFields()
        val formBefore = second.form
        val written = formCatalog.copy(categories = formCatalog.categories + "香氛")
        val gate = CompletableDeferred<Unit>()
        lookupEdits.catalogResult = PersistenceResult.Success(written)
        // 和正式的資料庫相同，寫入完成時主檔的查詢送出新的內容
        lookupEdits.beforeReturn = {
            gate.await()
            lookups.succeed(LookupCatalogReadResult(written, emptyMap()))
        }
        first.addCategory("香氛")

        // When
        first.store.close()
        assertFalse("香氛" in second.editor.options.categories)
        gate.complete(Unit)
        second.run()

        // Then
        assertEquals(
            listOf(listOf<Any>("addItem", LookupKind.CATEGORY, LookupItemAddition("香氛", noFlags))),
            lookupEdits.writes,
        )
        assertTrue("香氛" in second.editor.options.categories)
        assertEquals(formBefore, second.form)
        assertEquals(listOf("食品"), second.form.categories)
        first.finish()
        second.finish()
    }

    // spectra-scenario: sheet-dismissal-safeguard / Swiping down while an option is being added
    // spectra-scenario: sheet-dismissal-safeguard / The add-option page is closed without adding
    /** 驗證開啟新增選項的表單時不能下滑關閉，關掉之後恢復，表單本身不算修改 */
    @Test
    fun addOption_開啟新增表單_不能下滑關閉() = orderEditTest {
        // Given
        assertFalse(flags.isDismissalBlocked)

        // When
        send(OrderEditIntent.AddOptionTapped(OrderEditOptionKind.CATEGORY))

        // Then
        assertTrue(flags.isDismissalBlocked)
        assertFalse(flags.isDirty)
        send(OrderEditIntent.AddOptionCancelTapped)
        assertFalse(flags.isDismissalBlocked)
    }

    /** 驗證沒有輸入時直接關閉新增表單，有輸入時先確認，空白名稱不送出 */
    @Test
    fun addOption_取消_有輸入時先確認() = orderEditTest {
        // Given
        send(
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.CATEGORY),
            OrderEditIntent.AddOptionCancelTapped,
        )
        assertNull(content.addOption)
        send(
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.CATEGORY),
            OrderEditIntent.AddOptionNameChanged("  "),
            OrderEditIntent.AddOptionSubmitted,
        )
        assertEquals(listOf("fetchCurrentCatalog"), lookupEdits.calls.map { it.first() })
        send(OrderEditIntent.AddOptionNameChanged("新類別"))

        // When
        send(OrderEditIntent.AddOptionCancelTapped)

        // Then
        assertEquals(true, content.addOption?.form?.isDiscardConfirmationPresented)
        send(OrderEditIntent.AddOptionDiscardCancelled)
        assertEquals("新類別", content.addOption?.form?.name)
        send(OrderEditIntent.AddOptionCancelTapped, OrderEditIntent.AddOptionDiscardConfirmed)
        assertNull(content.addOption)
    }

    /** 驗證四種主檔輸入到一半離開新增表單時不詢問，直接放棄輸入 */
    @Test
    fun leaveOption_輸入中離開_不詢問就放棄() = orderEditTest {
        for (kind in OrderEditOptionKind.entries) {
            // Given
            send(OrderEditIntent.AddOptionTapped(kind), OrderEditIntent.AddOptionNameChanged("新選項"))
            assertEquals(kind, content.addOption?.kind)

            // When
            send(OrderEditIntent.AddOptionLeft)

            // Then
            assertNull(content.addOption)
            assertFalse(flags.isDismissalBlocked)
            assertFalse(flags.isDirty)
        }
        assertTrue(lookupEdits.writes.isEmpty())
    }

    // spectra-scenario: order-write-integrity / Leaving the add form does not cancel the write
    /** 驗證四種主檔寫入途中離開而寫入成功時，新選項出現在清單，選擇器與之後選的內容不變 */
    @Test
    fun leaveOption_寫入途中離開而成功_只更新選項() {
        for (pending in pendingOptions) {
            orderEditTest {
                // Given
                val gate = submitPending(pending)
                send(OrderEditIntent.AddOptionLeft)
                assertNull(content.addOption)
                assertEquals(pending.picker, content.presentedPicker)
                send(pending.laterChoice)
                val formBefore = form

                // When
                gate.complete(Unit)
                run()

                // Then
                assertTrue(PENDING_NAME in pending.options(editor.options), pending.picker.name)
                assertEquals(formBefore, form)
                assertNull(content.presentedPicker)
                assertNull(content.problem)
                assertTrue(flags.canSave)
            }
        }
    }

    // spectra-scenario: order-write-integrity / A write that fails after leaving the add form is reported
    /** 驗證四種主檔寫入途中離開而寫入失敗時，訂單表單說明沒有新增，輸入與選擇器不變 */
    @Test
    fun leaveOption_寫入途中離開而失敗_由訂單表單說明() {
        for (pending in pendingOptions) {
            orderEditTest {
                // Given
                val gate = submitPending(pending)
                lookupEdits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
                val formBefore = form
                send(OrderEditIntent.AddOptionLeft)

                // When
                gate.complete(Unit)
                run()

                // Then
                assertEquals(OrderEditProblem.OPTION_NOT_ADDED, content.problem)
                assertNull(content.addOption)
                assertEquals(pending.picker, content.presentedPicker)
                assertEquals(formBefore, form)
                assertFalse(PENDING_NAME in pending.options(editor.options), pending.picker.name)
                send(OrderEditIntent.ProblemDismissed, OrderEditIntent.PickerDismissed)
                assertNull(content.problem)
                assertTrue(flags.canSave)
            }
        }
    }

    /** 驗證離開之後寫入結束之前不能關閉、儲存或再新增，寫完之後不選起它，也恢復可以新增 */
    @Test
    fun leaveOption_寫入途中離開_寫完之前不能關閉也不能儲存() = orderEditTest {
        // Given
        val gate = submitPending(pendingOptions.first { it.kind == OrderEditOptionKind.CATEGORY })
        val formBefore = form
        send(OrderEditIntent.AddOptionLeft, OrderEditIntent.PickerDismissed)
        assertNull(content.presentedPicker)

        // When
        send(OrderEditIntent.SaveTapped, OrderEditIntent.CancelTapped)
        val phase = content.phase
        val pendingFlags = flags
        val reopened = OrderEditOptionKind.entries.map { kind ->
            send(OrderEditIntent.AddOptionTapped(kind))
            content.addOption
        }
        gate.complete(Unit)
        run()

        // Then
        assertEquals(OrderEditPhase.Editing, phase)
        assertTrue(orderEdits.calls.isEmpty())
        assertFalse(pendingFlags.canSave)
        assertTrue(pendingFlags.isDismissalBlocked)
        assertTrue(pendingFlags.isAddingInBackground)
        assertTrue(reopened.all { it == null })
        assertEquals(formBefore, form)
        assertTrue(PENDING_NAME in editor.options.categories)
        assertFalse(flags.isAddingInBackground)
        send(OrderEditIntent.AddOptionTapped(OrderEditOptionKind.CATEGORY))
        assertEquals(OrderEditOptionKind.CATEGORY, content.addOption?.kind)
    }

    /** 驗證關閉表單之後新增失敗時記入關閉後失敗次數 */
    @Test
    fun close_新增選項在關閉後失敗_記入次數() = orderEditTest {
        // Given
        val gate = CompletableDeferred<Unit>()
        lookupEdits.beforeReturn = { gate.await() }
        lookupEdits.catalogResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        addCategory("新類別")

        // When
        store.close()
        gate.complete(Unit)
        run()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
        expectFault(StoreFaultKind.LATE_COMMIT_FAILED)
    }

    // spectra-scenario: order-photo-attachments / Adding photos within capacity
    /** 驗證上限內的照片依挑選順序加入並算修改 */
    @Test
    fun photos_上限內加入_依序排列() = orderEditTest {
        // Given / When
        send(OrderEditIntent.PhotosImported(listOf(picked(1), picked(2)), failedCount = 0))

        // Then
        assertEquals(
            listOf<OrderEditPhoto>(
                OrderEditPhoto.Staged("P1", "/staging/1.jpg"),
                OrderEditPhoto.Staged("P2", "/staging/2.jpg"),
            ),
            editor.photos.photos,
        )
        assertEquals(5, editor.photos.maximumCount)
        assertEquals(3, editor.photos.remainingCount)
        assertEquals(0, editor.photos.failedImportCount)
        assertTrue(flags.isDirty)
        assertTrue(takeOutputs().isEmpty())
    }

    // spectra-scenario: order-photo-attachments / Cap is enforced at 5 photos
    // spectra-scenario: order-photo-attachments / Add control unavailable when full
    // spectra-scenario: order-photo-attachments / Cap is enforced at 5 photos / boundary cases for the photo cap
    /** 驗證超過五張的部分不加入並刪除暫存檔，已滿時不再加入 */
    @Test
    fun photos_超過上限_只留五張() = existingOrderTest(formOrder(), photoHashes = listOf("a", "b", "c")) {
        // Given / When
        send(OrderEditIntent.PhotosImported((1..4).map { picked(it) }, failedCount = 0))

        // Then
        assertEquals(5, editor.photos.photos.size)
        assertEquals(0, editor.photos.remainingCount)
        assertEquals(listOf(listOf("/staging/3.jpg", "/staging/4.jpg")), stagedPhotos.discarded)
        send(OrderEditIntent.PhotosImported(listOf(picked(5)), failedCount = 0))
        assertEquals(5, editor.photos.photos.size)
        assertEquals(listOf("/staging/5.jpg"), stagedPhotos.discarded.last())
        assertTrue(takeOutputs().isEmpty())
    }

    /** 驗證照片已滿或整批失敗而沒有收下照片時不算修改 */
    @Test
    fun photos_沒有收下任何照片_不算修改() = existingOrderTest(formOrder(), photoHashes = listOf("a", "b", "c", "d", "e")) {
        // Given
        assertEquals(0, editor.photos.remainingCount)

        // When
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0))
        val isDirtyWhenFull = flags.isDirty
        send(OrderEditIntent.PhotosImported(emptyList(), failedCount = 2))

        // Then
        assertFalse(isDirtyWhenFull)
        assertFalse(flags.isDirty)
        assertEquals(5, editor.photos.photos.size)
    }

    // spectra-scenario: order-photo-attachments / Failed items are skipped and reported
    // spectra-scenario: order-photo-attachments / A fully successful import reports nothing
    // spectra-scenario: order-photo-attachments / A later import clears the previous report
    // spectra-scenario: order-photo-attachments / A later import clears the previous report / import outcome by picked items
    /** 驗證處理失敗的張數只反映最近一批 */
    @Test
    fun photos_部分失敗_回報最近一批的失敗張數() = orderEditTest {
        // Given
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 2))
        assertEquals(2, editor.photos.failedImportCount)
        assertEquals(1, editor.photos.photos.size)

        // When
        send(OrderEditIntent.PhotosImported(listOf(picked(2)), failedCount = 0))

        // Then
        assertEquals(0, editor.photos.failedImportCount)
        send(OrderEditIntent.PhotosImported(emptyList(), failedCount = 1))
        assertEquals(1, editor.photos.failedImportCount)
        assertEquals(2, editor.photos.photos.size)
    }

    // spectra-scenario: order-photo-attachments / Deleting the middle photo preserves the order of the rest
    /** 驗證刪除中間的照片時其餘順序不變，不存在的識別值不動 */
    @Test
    fun photos_刪除中間的照片_保留其餘順序() = existingOrderTest(formOrder(), photoHashes = listOf("a", "b", "c")) {
        // Given
        send(OrderEditIntent.PhotoRemoved("zz"))
        assertFalse(flags.isDirty)

        // When
        send(OrderEditIntent.PhotoRemoved("b"))

        // Then
        assertEquals(listOf("a", "c"), editor.photos.photos.map { it.id })
        assertTrue(flags.isDirty)
        assertEquals(emptyList(), stagedPhotos.discarded)
    }

    /** 驗證同一張照片出現兩次時可以個別刪除 */
    @Test
    fun photos_相同照片兩張_識別值不重複() = existingOrderTest(formOrder(), photoHashes = listOf("a", "a")) {
        // Given
        assertEquals(listOf("a", "a#2"), editor.photos.photos.map { it.id })

        // When
        send(OrderEditIntent.PhotoRemoved("a#2"))

        // Then
        assertEquals(listOf("a"), editor.photos.photos.map { it.id })
    }

    /** 驗證刪除剛挑選的照片時刪除它的暫存檔 */
    @Test
    fun photos_刪除剛挑選的照片_刪除暫存檔() = orderEditTest {
        // Given
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0))

        // When
        send(OrderEditIntent.PhotoRemoved("P1"))

        // Then
        assertTrue(editor.photos.photos.isEmpty())
        assertEquals(listOf(listOf("/staging/1.jpg")), stagedPhotos.discarded)
    }

    // spectra-scenario: order-photo-attachments / Saving while photos are being added
    /** 驗證照片處理途中不能儲存，每一批都處理完之後才能，全部失敗的批次也算處理完 */
    @Test
    fun photos_處理途中_全部處理完才能儲存() = orderEditTest {
        // Given
        fillRequiredFields()
        assertTrue(flags.canSave)

        // When
        send(OrderEditIntent.PhotoImportStarted, OrderEditIntent.PhotoImportStarted, OrderEditIntent.SaveTapped)

        // Then
        assertTrue(editor.photos.isImporting)
        assertFalse(flags.canSave)
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0), OrderEditIntent.SaveTapped)
        assertTrue(editor.photos.isImporting)
        assertFalse(flags.canSave)
        assertTrue(orderEdits.calls.isEmpty())

        send(OrderEditIntent.PhotosImported(emptyList(), failedCount = 2))
        assertFalse(editor.photos.isImporting)
        assertEquals(2, editor.photos.failedImportCount)
        assertTrue(flags.canSave)
        send(OrderEditIntent.SaveTapped)
        assertEquals(listOf(listOf<PhotoInput>(PhotoInput.Staged("/staging/1.jpg"))), createdPhotos())
    }

    // spectra-scenario: order-photo-attachments / Cancelling while photos are being added
    /** 驗證照片處理途中仍可以取消，關閉後才處理好的照片刪除暫存檔 */
    @Test
    fun photos_處理途中取消_完成後刪除暫存檔() = orderEditTest {
        // Given
        send(OrderEditIntent.PhotoImportStarted)

        // When
        send(
            OrderEditIntent.CancelTapped,
            OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0),
        )

        // Then
        assertEquals(OrderEditPhase.Closed, content.phase)
        assertEquals(listOf(listOf("/staging/1.jpg")), stagedPhotos.discarded)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.CloseRequested), takeOutputs())
    }

    /** 驗證存檔途中收到的照片在存檔失敗後還在，再次儲存時一起寫入 */
    @Test
    fun photos_存檔途中匯入而存檔失敗_保留照片() = orderEditTest {
        // Given
        fillRequiredFields()
        orderEdits.createResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        store.send(OrderEditIntent.SaveTapped)

        // When
        store.send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0))
        run()

        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals(listOf("P1"), editor.photos.photos.map { it.id })
        orderEdits.createResult = PersistenceResult.Success(OrderCreationOutcome.Created)
        send(OrderEditIntent.SaveTapped)
        assertEquals(
            listOf(emptyList<PhotoInput>(), listOf<PhotoInput>(PhotoInput.Staged("/staging/1.jpg"))),
            createdPhotos(),
        )
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderCreated("BL-DRAFT-ID1")), takeOutputs())
    }

    /** 驗證存檔途中與衝突時收到的照片，在以目前內容繼續之後都還在 */
    @Test
    fun photos_存檔途中匯入而發生衝突_保留照片() = existingOrderTest(formOrder()) {
        // Given
        orderEdits.saveResult =
            PersistenceResult.Success(OrderSaveOutcome.Conflict(formOrder(notes = "別處備註"), emptyList()))
        store.send(OrderEditIntent.SaveTapped)

        // When
        store.send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0))
        run()
        send(
            OrderEditIntent.PhotosImported(listOf(picked(2)), failedCount = 0),
            OrderEditIntent.ConflictContinueTapped,
        )

        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals(listOf("P1", "P2"), editor.photos.photos.map { it.id })
        assertTrue(takeOutputs().isEmpty())
    }

    /** 驗證存檔途中收到照片而存檔成功時，只刪除沒有寫進訂單的暫存檔 */
    @Test
    fun photos_存檔途中匯入而存檔成功_刪除暫存檔() = orderEditTest {
        // Given
        fillRequiredFields()
        send(OrderEditIntent.PhotosImported(listOf(picked(1)), failedCount = 0))
        store.send(OrderEditIntent.SaveTapped)

        // When
        store.send(OrderEditIntent.PhotosImported(listOf(picked(2)), failedCount = 0))
        run()

        // Then
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertEquals(listOf(listOf("/staging/2.jpg")), stagedPhotos.discarded)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderCreated("BL-DRAFT-ID1")), takeOutputs())
    }

    /**
     * 每次新增訂單時寫入的照片
     *
     * @return 依寫入順序的照片清單
     */
    private fun OrderEditHarness.createdPhotos(): List<List<PhotoInput>> =
        orderEdits.calls.map { assertIs<OrderWriteCall.Create>(it).input.photos }

    /**
     * 平台處理好的第幾張照片
     *
     * @param number 序號
     * @return 識別值與路徑都帶序號的照片
     */
    private fun picked(number: Int): OrderPickedPhoto = OrderPickedPhoto("P$number", "/staging/$number.jpg")

    /**
     * 讓一個訂單來源接受新付款方式的主檔
     *
     * @param method 付款方式名稱
     * @param orderSource 訂單來源名稱
     * @param rate 這個組合的金流手續費比例
     * @return 加上新組合的主檔
     */
    private fun catalogAccepting(
        method: String,
        orderSource: String,
        rate: String,
    ): LookupCatalog {
        val accepted = AcceptedPaymentMethod(method, listOf(FeeItemValue("金流手續費", amount(rate))))
        return formCatalog.copy(
            orderSourceInfos = formCatalog.orderSourceInfos.map { source ->
                if (source.name == orderSource) {
                    source.copy(acceptedPaymentMethods = source.acceptedPaymentMethods + accepted)
                } else {
                    source
                }
            },
            paymentMethods = formCatalog.paymentMethods + PaymentMethodInfo(method, noFlags),
        )
    }

    /**
     * 填好必填欄位，由選擇器開啟新增表單並送出，停在寫入途中
     *
     * @param pending 要新增的主檔
     * @return 完成之後寫入才會結束
     */
    private fun OrderEditHarness.submitPending(pending: PendingOption): CompletableDeferred<Unit> {
        fillRequiredFields()
        val gate = CompletableDeferred<Unit>()
        lookupEdits.beforeReturn = { gate.await() }
        lookupEdits.catalogResult = PersistenceResult.Success(pending.written)
        send(
            OrderEditIntent.PickerOpened(pending.picker),
            OrderEditIntent.AddOptionTapped(pending.kind),
            OrderEditIntent.AddOptionNameChanged(PENDING_NAME),
            OrderEditIntent.AddOptionSubmitted,
        )
        return gate
    }

    /**
     * 開啟新增類別的表單並送出
     *
     * @param name 類別名稱
     */
    private fun OrderEditHarness.addCategory(name: String) {
        send(
            OrderEditIntent.AddOptionTapped(OrderEditOptionKind.CATEGORY),
            OrderEditIntent.AddOptionNameChanged(name),
            OrderEditIntent.AddOptionSubmitted,
        )
    }

    /**
     * 開啟編輯 [order] 的表單
     *
     * @param order 要編輯的訂單
     * @param photoHashes 訂單的照片雜湊
     * @param body 測試內容
     * @return 測試結果
     */
    private fun existingOrderTest(
        order: LedgerOrder,
        photoHashes: List<String> = emptyList(),
        body: OrderEditHarness.() -> Unit,
    ) = orderEditTest(
        seed = OrderEditSeed.Existing(order.id),
        configure = { register(order, *photoHashes.toTypedArray()) },
        body = body,
    )
}
