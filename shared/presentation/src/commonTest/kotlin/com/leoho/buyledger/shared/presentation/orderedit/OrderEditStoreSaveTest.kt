package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderMergeOutcome
import com.leoho.buyledger.shared.data.OrderSaveOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.domain.summary
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 把「無卡分期」改名後的付款方式主檔 */
private val renamedPaymentMethods = formCatalog.paymentMethods.map {
    if (it.name == "無卡分期") it.copy(name = "零卡分期") else it
}

/** 測試訂單表單的儲存、寫入失敗與衝突 */
class OrderEditStoreSaveTest {

    // spectra-scenario: order-editor-options / A save request with a missing required field writes nothing
    /** 驗證客戶名稱、訂單來源或類別缺任何一項時不寫入，只有空白的名稱也算缺少 */
    @Test
    fun save_必填缺漏_不寫入() = orderEditTest {
        // Given
        send(OrderEditIntent.CustomerNameChanged("王小明"), OrderEditIntent.CategorySelected("食品"))

        // When
        send(OrderEditIntent.SaveTapped)
        send(OrderEditIntent.OrderSourceSelected("蝦皮"), OrderEditIntent.CategoryToggled("食品"))
        send(OrderEditIntent.SaveTapped)
        send(OrderEditIntent.CategorySelected("食品"), OrderEditIntent.CustomerNameChanged("   "))
        send(OrderEditIntent.SaveTapped)

        // Then
        assertTrue(orderEdits.calls.isEmpty())
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals("   ", form.customerName)
    }

    // spectra-scenario: order-editor-options / A complete draft is saved once
    /** 驗證必填齊全時寫入一次，名稱去掉前後空白、新客戶取縮寫，回報新訂單編號後不能再送出，草稿仍記下已經送出 */
    @Test
    fun save_必填齊全_寫入一次並回報新增() = orderEditTest {
        // Given
        fillRequiredFields()
        send(OrderEditIntent.CustomerNameChanged("  王小明  "))

        // When
        send(OrderEditIntent.SaveTapped, OrderEditIntent.SaveTapped)

        // Then
        val call = assertIs<OrderWriteCall.Create>(orderEdits.calls.single())
        assertEquals("BL-DRAFT-ID1", call.input.order.id)
        assertEquals("王小明", call.input.order.customer.name)
        assertEquals("王小", call.input.order.customer.initials)
        assertEquals(CustomerTier.NEW, call.input.order.customer.tier)
        assertEquals(listOf("食品"), call.input.order.categories)
        assertEquals(OrderEditPhase.Saved, content.phase)
        assertEquals(OrderDraftProgress.SAVED, assertNotNull(store.state.value.draft).progress)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderCreated("BL-DRAFT-ID1")), takeOutputs())
    }

    /** 驗證存檔途中再按儲存不會寫第二次，取消也不會關閉，這時的草稿記下正在儲存 */
    @Test
    fun save_存檔途中再送出與取消_只寫入一次而且不關閉() = orderEditTest {
        // Given
        fillRequiredFields()

        // When
        store.send(OrderEditIntent.SaveTapped)
        store.send(OrderEditIntent.SaveTapped)
        store.send(OrderEditIntent.CancelTapped)

        // Then
        assertEquals(OrderEditPhase.Saving, content.phase)
        assertTrue(flags.isDismissalBlocked)
        assertEquals(OrderDraftProgress.SAVING, assertNotNull(store.state.value.draft).progress)
        assertTrue(takeOutputs().isEmpty())
        run()
        assertEquals(1, orderEdits.calls.size)
    }

    /** 驗證送出後同一輪關閉表單，寫入仍執行一次 */
    @Test
    fun close_送出後同一輪關閉_仍寫入一次() = orderEditTest {
        // Given
        fillRequiredFields()

        // When
        store.send(OrderEditIntent.SaveTapped)
        store.close()
        run()

        // Then
        assertEquals(1, orderEdits.calls.size)
        assertEquals(0L, runtime.lateFailureCount.value)
    }

    /** 驗證關閉之後寫入失敗時，關閉後失敗次數加一 */
    @Test
    fun close_關閉後寫入失敗_記入關閉後失敗次數() = orderEditTest {
        // Given
        fillRequiredFields()
        orderEdits.createResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        store.send(OrderEditIntent.SaveTapped)
        store.close()
        run()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
        expectFault(StoreFaultKind.LATE_COMMIT_FAILED)
    }

    /** 驗證關閉之後才發現訂單改過時，同樣記入關閉後失敗次數 */
    @Test
    fun close_關閉後發現衝突_記入關閉後失敗次數() = existingOrderTest {
        // Given
        orderEdits.saveResult = conflict(formOrder(chargedAmount = "2000"))

        // When
        store.send(OrderEditIntent.SaveTapped)
        store.close()
        run()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
        expectFault(StoreFaultKind.LATE_COMMIT_FAILED)
    }

    /** 驗證無卡折抵小於收款金額時可以儲存，實收是收款金額扣除折抵 */
    @Test
    fun save_折抵小於收款_可儲存且實收相符() = cardlessSaveTest(supplement = "0", deduction = "300", revenue = "700")

    /** 驗證無卡折抵等於收款金額時可以儲存，實收是零 */
    @Test
    fun save_折抵等於收款_可儲存且實收為零() = cardlessSaveTest(supplement = "0", deduction = "1000", revenue = "0")

    /** 驗證有無卡補款時實收加上補款 */
    @Test
    fun save_折抵搭配補款_可儲存且實收含補款() = cardlessSaveTest(supplement = "200", deduction = "1000", revenue = "200")

    // spectra-scenario: order-editor-options / Removing the selected payment method elsewhere keeps the payment fields
    /** 驗證編輯途中主檔刪除付款方式後只改備註存檔，折抵、補款與對帳狀態不變 */
    @Test
    fun save_編輯中付款方式被刪除_保留付款欄位() = changedPaymentMethodsTest(formCatalog.paymentMethods.filterNot { it.name == "無卡分期" })

    /** 驗證編輯途中主檔把付款方式改名後只改備註存檔，折抵、補款與對帳狀態不變 */
    @Test
    fun save_編輯中付款方式被改名_保留付款欄位() = changedPaymentMethodsTest(renamedPaymentMethods)

    /** 驗證新增途中主檔把付款方式改名後存檔，折抵、補款與對帳狀態不變 */
    @Test
    fun save_新增中付款方式被改名_保留付款欄位() = orderEditTest {
        // Given
        fillRequiredFields()
        send(
            OrderEditIntent.PaymentMethodSelected("無卡分期"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "1000"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CARDLESS_DEDUCTION, "200"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CARDLESS_SUPPLEMENT, "50"),
            OrderEditIntent.ReconciliationStatusSelected("待對帳"),
        )

        // When
        publishPaymentMethods(renamedPaymentMethods)
        send(OrderEditIntent.NotesChanged("新備註"), OrderEditIntent.SaveTapped)

        // Then
        assertCardlessFieldsKept(assertIs<OrderWriteCall.Create>(orderEdits.calls.single()).input.order)
    }

    // spectra-scenario: order-write-ordering / Failed save leaves the order untouched
    /** 驗證寫入失敗時保留輸入與表單，關掉提示後可以再次儲存 */
    @Test
    fun save_寫入失敗_保留輸入可再次儲存() = existingOrderTest {
        // Given
        send(OrderEditIntent.CustomerNameChanged("新名稱"))
        orderEdits.saveResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals(OrderEditProblem.SAVE_FAILED, content.problem)
        assertEquals("新名稱", form.customerName)
        assertTrue(takeOutputs().isEmpty())
        send(OrderEditIntent.ProblemDismissed)
        assertNull(content.problem)
        orderEdits.saveResult = PersistenceResult.Success(OrderSaveOutcome.Saved)
        send(OrderEditIntent.SaveTapped)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderUpdated("BL-001")), takeOutputs())
    }

    // spectra-scenario: order-photo-attachments / The file of a kept photo is missing
    /** 驗證照片檔案遺失或毀損時說明是照片的問題，移除那張照片後可以儲存 */
    @Test
    fun save_照片檔案不在_移除照片後可以儲存() = existingOrderTest(photoHashes = listOf("a", "b")) {
        // Given
        send(OrderEditIntent.PhotoRemoved("b"))
        orderEdits.saveResult = PersistenceResult.Failure(PersistenceFailure.PhotoCorruption("BL-001", "a"))

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals(OrderEditProblem.PHOTO_UNAVAILABLE, content.problem)
        orderEdits.saveResult = PersistenceResult.Success(OrderSaveOutcome.Saved)
        send(OrderEditIntent.ProblemDismissed, OrderEditIntent.PhotoRemoved("a"), OrderEditIntent.SaveTapped)
        assertEquals(emptyList(), assertIs<OrderWriteCall.SaveWithPhotos>(orderEdits.calls.last()).input.photos)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderUpdated("BL-001")), takeOutputs())
    }

    /** 驗證新訂單編號已被使用時不覆寫，換一個新編號讓使用者再儲存 */
    @Test
    fun save_新增編號已被使用_下次用新編號() = orderEditTest {
        // Given
        fillRequiredFields()
        orderEdits.createResult = PersistenceResult.Success(OrderCreationOutcome.IdentifierCollision("BL-DRAFT-ID1"))
        send(OrderEditIntent.SaveTapped)
        assertEquals(OrderEditProblem.SAVE_FAILED, content.problem)

        // When
        orderEdits.createResult = PersistenceResult.Success(OrderCreationOutcome.Created)
        send(OrderEditIntent.SaveTapped)

        // Then
        val ids = orderEdits.calls.map { assertIs<OrderWriteCall.Create>(it).input.order.id }
        assertEquals(listOf("BL-DRAFT-ID1", "BL-DRAFT-ID2"), ids)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderCreated("BL-DRAFT-ID2")), takeOutputs())
    }

    // spectra-scenario: order-photo-attachments / Saving before the photo load completes keeps stored photos
    /** 驗證沒改照片時以開啟表單時的訂單當基底，只寫訂單欄位；存好之後仍保留草稿，還原時才知道已經寫入 */
    @Test
    fun save_沒改照片_以開啟時內容為基底不寫照片() = existingOrderTest(photoHashes = listOf("a")) {
        // Given
        send(OrderEditIntent.NotesChanged("  改過的備註  "))

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderDraftProgress.SAVED, assertNotNull(store.state.value.draft).progress)
        val call = assertIs<OrderWriteCall.Save>(orderEdits.calls.single())
        assertEquals(formOrder(), call.base)
        assertEquals("改過的備註", call.input.order.notes)
        assertEquals(listOf<PhotoInput>(PhotoInput.Stored("a")), call.input.photos)
    }

    // spectra-scenario: order-photo-attachments / Editing photos writes the edited set
    /** 驗證改過照片時連照片一起寫入，並帶開啟時的照片雜湊當基底 */
    @Test
    fun save_改過照片_寫照片並帶基底雜湊() = existingOrderTest(photoHashes = listOf("a", "b")) {
        // Given
        send(
            OrderEditIntent.PhotoRemoved("a"),
            OrderEditIntent.PhotosImported(listOf(OrderPickedPhoto("new", "/tmp/c.jpg")), failedCount = 0),
        )

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        val call = assertIs<OrderWriteCall.SaveWithPhotos>(orderEdits.calls.single())
        assertEquals(listOf("a", "b"), call.basePhotoHashes)
        assertEquals(listOf(PhotoInput.Stored("b"), PhotoInput.Staged("/tmp/c.jpg")), call.input.photos)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.OrderUpdated("BL-001")), takeOutputs())
    }

    // spectra-scenario: order-write-ordering / Continuing on the current content
    /** 驗證訂單在開啟之後改過時不寫入，列出和基底不同的欄位並保留輸入 */
    @Test
    fun save_基底過期_列出不同欄位並保留輸入() = existingOrderTest {
        // Given
        send(OrderEditIntent.CustomerNameChanged("我改的"), OrderEditIntent.NotesChanged("我的備註"))
        orderEdits.saveResult = conflict(formOrder(chargedAmount = "2000", notes = "別處備註"))

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        val phase = assertIs<OrderEditPhase.Conflict>(content.phase)
        assertEquals(
            listOf(
                OrderConflictField(
                    OrderEditField.CHARGED_AMOUNT,
                    current = OrderFieldValue.Amount("2000"),
                    entered = OrderFieldValue.Amount("1000"),
                ),
                OrderConflictField(
                    OrderEditField.NOTES,
                    current = OrderFieldValue.Text("別處備註"),
                    entered = OrderFieldValue.Text("我的備註"),
                ),
            ),
            phase.fields,
        )
        assertEquals("我改的", form.customerName)
        assertTrue(flags.isDismissalBlocked)
        assertEquals(OrderDraftProgress.EDITING, assertNotNull(store.state.value.draft).progress)
        assertTrue(takeOutputs().isEmpty())
        send(OrderEditIntent.CancelTapped, OrderEditIntent.SaveTapped)
        assertIs<OrderEditPhase.Conflict>(content.phase)
        assertEquals(1, orderEdits.calls.size)
    }

    /** 驗證以目前內容繼續時只保留使用者改過的欄位，再次儲存以目前內容當基底 */
    @Test
    fun conflictContinue_只保留改過的欄位_以目前內容為基底() = existingOrderTest {
        // Given
        val current = formOrder(chargedAmount = "2000", notes = "別處備註")
        send(OrderEditIntent.CustomerNameChanged("我改的"))
        orderEdits.saveResult = conflict(current)
        send(OrderEditIntent.SaveTapped)

        // When
        send(OrderEditIntent.ConflictContinueTapped)

        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals("我改的", form.customerName)
        assertEquals("2000", form.chargedAmount.value)
        assertEquals("別處備註", form.notes)
        assertTrue(flags.isDirty)
        orderEdits.saveResult = PersistenceResult.Success(OrderSaveOutcome.Saved)
        send(OrderEditIntent.SaveTapped)
        val call = assertIs<OrderWriteCall.Save>(orderEdits.calls.last())
        assertEquals(current, call.base)
        assertEquals("我改的", call.input.order.customer.name)
        assertEquals(amount("2000"), call.input.order.chargedAmount)
    }

    // spectra-scenario: order-write-ordering / The current order source does not accept the chosen payment method
    /** 驗證以目前內容繼續後訂單來源不接受付款方式時不能儲存，重新選擇之後才能 */
    @Test
    fun conflictContinue_付款方式不被接受_重選後才能儲存() = existingOrderTest {
        // Given
        send(OrderEditIntent.PaymentMethodSelected("銀行轉帳"))
        orderEdits.saveResult = conflict(formOrder(orderSource = "官網"))
        send(OrderEditIntent.SaveTapped)

        // When
        send(OrderEditIntent.ConflictContinueTapped, OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals("", form.paymentMethod)
        assertTrue(flags.needsPaymentMethodSelection)
        assertFalse(flags.canSave)
        assertEquals(1, orderEdits.calls.size)
        orderEdits.saveResult = PersistenceResult.Success(OrderSaveOutcome.Saved)
        send(OrderEditIntent.PaymentMethodSelected("信用卡"), OrderEditIntent.SaveTapped)
        assertEquals("信用卡", assertIs<OrderWriteCall.Save>(orderEdits.calls.last()).input.order.paymentMethod)
    }

    /** 驗證以目前內容繼續之後又被改時，以新的基底再次列出衝突 */
    @Test
    fun conflictContinue_之後又被改_再次衝突() = existingOrderTest {
        // Given
        send(OrderEditIntent.CustomerNameChanged("我改的"))
        orderEdits.saveResult = conflict(formOrder(chargedAmount = "2000"))
        send(OrderEditIntent.SaveTapped, OrderEditIntent.ConflictContinueTapped)

        // When
        orderEdits.saveResult = conflict(formOrder(chargedAmount = "3000"))
        send(OrderEditIntent.SaveTapped)

        // Then
        val phase = assertIs<OrderEditPhase.Conflict>(content.phase)
        assertEquals(listOf(OrderEditField.CHARGED_AMOUNT), phase.fields.map { it.field })
        assertEquals("我改的", form.customerName)
    }

    /** 驗證衝突時放棄修改會關閉表單並刪除暫存照片，不再寫入 */
    @Test
    fun conflictDiscard_放棄修改_關閉而且不再寫入() = existingOrderTest {
        // Given
        orderEdits.saveResult = conflict(formOrder(chargedAmount = "2000"))
        val photo = OrderPickedPhoto("P1", "/staging/1.jpg")
        send(OrderEditIntent.PhotosImported(listOf(photo), failedCount = 0), OrderEditIntent.SaveTapped)

        // When
        send(OrderEditIntent.ConflictDiscardTapped)

        // Then
        assertEquals(OrderEditPhase.Closed, content.phase)
        assertEquals(1, orderEdits.calls.size)
        assertEquals(listOf(listOf("/staging/1.jpg")), stagedPhotos.discarded)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.CloseRequested), takeOutputs())
    }

    // spectra-scenario: order-write-ordering / Saving a form after the order was deleted
    /** 驗證訂單已在別處刪除時不建立新訂單，只能關閉 */
    @Test
    fun save_訂單已刪除_只能關閉() = existingOrderTest {
        // Given
        orderEdits.saveResult = PersistenceResult.Success(OrderSaveOutcome.Conflict(null, emptyList()))

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Deleted, content.phase)
        send(OrderEditIntent.SaveTapped, OrderEditIntent.CancelTapped)
        assertEquals(1, orderEdits.calls.size)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.CloseRequested), takeOutputs())
    }

    /** 驗證儲存合併時帶開啟時讀到的兩筆來源，成功後回報新訂單與來源編號 */
    @Test
    fun merge_寫入成功_回報來源編號() = mergeTest {
        // Given / When
        send(OrderEditIntent.SaveTapped)

        // Then
        val call = assertIs<OrderWriteCall.Merge>(orderEdits.calls.single())
        assertEquals(listOf("O1", "O2"), call.sources.map { it.id })
        assertEquals(listOf("O1", "O2"), call.input.order.mergedSourceIds)
        assertEquals("BL-DRAFT-ID1", call.input.order.id)
        assertEquals(
            listOf<OrderEditOutput>(OrderEditOutput.OrdersMerged("BL-DRAFT-ID1", listOf("O1", "O2"))),
            takeOutputs(),
        )
    }

    /** 驗證儲存合併時依挑選的順序寫入兩筆來源保留的照片 */
    @Test
    fun merge_保留兩筆來源的照片_依挑選順序寫入() = orderEditTest(
        seed = OrderEditSeed.Merge("O1", "O2", keptPhotoHashes = listOf("b", "a")),
        configure = {
            register(formOrder(id = "O1"), "a")
            register(formOrder(id = "O2"), "b")
        },
    ) {
        // Given / When
        send(OrderEditIntent.SaveTapped)

        // Then
        val call = assertIs<OrderWriteCall.Merge>(orderEdits.calls.single())
        assertEquals(listOf<PhotoInput>(PhotoInput.Stored("b"), PhotoInput.Stored("a")), call.input.photos)
    }

    // spectra-scenario: order-campaign-assignment / Empty selection means unassigned
    /** 驗證合併確認表單取消全部開團後儲存，合併訂單沒有任何開團 */
    @Test
    fun merge_取消全部開團後儲存_合併訂單沒有開團() = orderEditTest(
        seed = OrderEditSeed.Merge("O1", "O2", keptPhotoHashes = emptyList()),
        configure = {
            register(formOrder(id = "O1", campaignNames = listOf("春季團")))
            register(formOrder(id = "O2", campaignNames = listOf("夏季團")))
        },
    ) {
        // Given
        assertEquals(listOf("春季團", "夏季團"), form.campaignNames)

        // When
        send(
            OrderEditIntent.CampaignToggled("春季團"),
            OrderEditIntent.CampaignToggled("夏季團"),
            OrderEditIntent.SaveTapped,
        )

        // Then
        val call = assertIs<OrderWriteCall.Merge>(orderEdits.calls.single())
        assertEquals(emptyList(), call.input.order.campaignNames)
    }

    // spectra-scenario: order-write-ordering / A merge source changed before the merge was saved
    /** 驗證合併來源在寫入前改過時不儲存，只能關閉 */
    @Test
    fun merge_來源在寫入前改過_只能關閉() = mergeTest {
        // Given
        orderEdits.mergeResult = PersistenceResult.Success(OrderMergeOutcome.SourcesChanged(emptyList()))

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.SourcesChanged, content.phase)
        send(OrderEditIntent.SaveTapped, OrderEditIntent.CancelTapped)
        assertEquals(1, orderEdits.calls.size)
        assertEquals(listOf<OrderEditOutput>(OrderEditOutput.CloseRequested), takeOutputs())
    }

    // spectra-scenario: order-write-ordering / A failed merge leaves the source orders untouched
    /** 驗證合併寫入失敗時保留表單並顯示合併失敗 */
    @Test
    fun merge_寫入失敗_顯示合併失敗() = mergeTest {
        // Given
        orderEdits.mergeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals(OrderEditProblem.MERGE_FAILED, content.problem)
    }

    /** 驗證合併要保留的照片檔案遺失或毀損時，說明是照片的問題而不是一般的合併失敗 */
    @Test
    fun merge_照片檔案不在_顯示照片無法使用() = mergeTest {
        // Given
        orderEdits.mergeResult = PersistenceResult.Failure(PersistenceFailure.PhotoCorruption("O1", "a"))

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        assertEquals(OrderEditPhase.Editing, content.phase)
        assertEquals(OrderEditProblem.PHOTO_UNAVAILABLE, content.problem)
    }

    /**
     * 目前內容和基底不同的寫入結果
     *
     * @param current 目前的訂單
     * @return 不含照片的衝突結果
     */
    private fun conflict(current: LedgerOrder): PersistenceResult<OrderSaveOutcome> =
        PersistenceResult.Success(OrderSaveOutcome.Conflict(current, emptyList()))

    /**
     * 編輯無卡訂單途中付款方式主檔改變，只改備註後儲存，檢查付款欄位不變
     *
     * @param paymentMethods 改變後的付款方式主檔
     * @return 測試結果
     */
    private fun changedPaymentMethodsTest(paymentMethods: List<PaymentMethodInfo>) = orderEditTest(
        seed = OrderEditSeed.Existing("BL-001"),
        configure = {
            register(
                formOrder(
                    paymentMethod = "無卡分期",
                    cardlessDeductionAmount = "200",
                    cardlessSupplementAmount = "50",
                    reconciliationStatus = "待對帳",
                ),
            )
        },
    ) {
        // Given
        publishPaymentMethods(paymentMethods)

        // When
        send(OrderEditIntent.NotesChanged("新備註"), OrderEditIntent.SaveTapped)

        // Then
        assertCardlessFieldsKept(assertIs<OrderWriteCall.Save>(orderEdits.calls.single()).input.order)
    }

    /**
     * 讓表單讀到改變後的付款方式主檔
     *
     * @param paymentMethods 付款方式主檔
     */
    private fun OrderEditHarness.publishPaymentMethods(paymentMethods: List<PaymentMethodInfo>) {
        lookups.succeed(LookupCatalogReadResult(formCatalog.copy(paymentMethods = paymentMethods), emptyMap()))
        run()
    }

    /**
     * 檢查寫入的訂單保留折抵 200 元、補款 50 元與對帳狀態
     *
     * @param order 寫入的訂單
     */
    private fun assertCardlessFieldsKept(order: LedgerOrder) {
        assertEquals("無卡分期", order.paymentMethod)
        assertEquals(amount("200"), order.cardlessDeductionAmount)
        assertEquals(amount("50"), order.cardlessSupplementAmount)
        assertEquals("待對帳", order.reconciliationStatus)
        assertEquals("新備註", order.notes)
    }

    /**
     * 編輯收款 1000 元的無卡訂單，輸入折抵後儲存，檢查保存的金額
     *
     * @param supplement 訂單原有的無卡補款
     * @param deduction 輸入的無卡折抵
     * @param revenue 預期的實收
     * @return 測試結果
     */
    private fun cardlessSaveTest(
        supplement: String,
        deduction: String,
        revenue: String,
    ) = orderEditTest(
        seed = OrderEditSeed.Existing("BL-001"),
        configure = { register(formOrder(paymentMethod = "無卡分期", cardlessSupplementAmount = supplement)) },
    ) {
        // Given
        send(OrderEditIntent.AmountChanged(OrderEditAmountField.CARDLESS_DEDUCTION, deduction))

        // When
        send(OrderEditIntent.SaveTapped)

        // Then
        val order = assertIs<OrderWriteCall.Save>(orderEdits.calls.single()).input.order
        assertEquals(amount(deduction), order.cardlessDeductionAmount)
        assertEquals(amount(supplement), order.cardlessSupplementAmount)
        assertEquals(amount(revenue), order.summary.revenue)
    }

    /**
     * 開啟編輯 `BL-001` 的表單
     *
     * @param photoHashes 訂單的照片雜湊
     * @param body 測試內容
     * @return 測試結果
     */
    private fun existingOrderTest(photoHashes: List<String> = emptyList(), body: OrderEditHarness.() -> Unit) =
        orderEditTest(
            seed = OrderEditSeed.Existing("BL-001"),
            configure = { register(formOrder(), *photoHashes.toTypedArray()) },
            body = body,
        )

    /**
     * 開啟合併 `O1` 與 `O2` 的表單
     *
     * @param body 測試內容
     * @return 測試結果
     */
    private fun mergeTest(body: OrderEditHarness.() -> Unit) = orderEditTest(
        seed = OrderEditSeed.Merge("O1", "O2", keptPhotoHashes = emptyList()),
        configure = {
            register(formOrder(id = "O1"))
            register(formOrder(id = "O2"))
        },
        body = body,
    )
}
