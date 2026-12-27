package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull

/** 測試草稿轉成字串與讀回 */
class OrderDraftCodecTest {

    /** 驗證表單上的草稿轉成字串再讀回後內容相同 */
    @Test
    fun encoded_新訂單草稿_讀回相同內容() = orderEditTest {
        // Given
        send(
            OrderEditIntent.CustomerNameChanged(" 王小明 "),
            OrderEditIntent.OrderSourceSelected("蝦皮"),
            OrderEditIntent.PaymentMethodSelected("信用卡"),
            OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, "12."),
            OrderEditIntent.FeeValueChanged("刷卡手續費", "4.567"),
            OrderEditIntent.ItemAddRequested,
            OrderEditIntent.PhotosImported(listOf(OrderPickedPhoto("P1", "/staging/1.jpg")), failedCount = 0),
            OrderEditIntent.OrderSourceSelected("IG"),
        )
        val draft = assertNotNull(store.state.value.draft)

        // When
        val decoded = decodeOrderDraft(draft.encoded())

        // Then
        assertEquals(OrderDraftDecoding.Decoded(draft), decoded)
    }

    /** 驗證編輯與合併的草稿連基底一起讀回 */
    @Test
    fun encoded_編輯與合併草稿_讀回相同內容() {
        // Given
        val fees = listOf(formFee("平台手續費", "0.05", FeeEntryOrigin.ORDER_SOURCE))
        val base = formOrder(status = OrderStatus.MERGED, feeEntries = fees, mergedSourceIds = listOf("O1", "O2"))
        val input = base.toEditInput(listOf(photoRef("a"), photoRef("a")))
        val existing = OrderEditSession(
            mode = OrderEditMode.Existing(base, listOf("a", "a")),
            input = input.copy(notes = "改過"),
            initial = input,
            hasEditedPhotos = true,
            needsPaymentMethodSelection = true,
            knownPaymentMethod = PaymentMethodInfo(
                "無卡分期",
                PaymentMethodFlags(isCardless = true, isBankTransfer = false),
            ),
        )
        val sources = listOf(formOrder(id = "O1"), formOrder(id = "O2"))
        val merged = OrderEditSession(OrderEditMode.Merge("BL-DRAFT-1", sources), input, input)
        val drafts = listOf(
            OrderDraft(existing, OrderDraftProgress.EDITING),
            OrderDraft(merged, OrderDraftProgress.SAVING),
            OrderDraft(merged, OrderDraftProgress.SAVED),
        )

        // When
        val decoded = drafts.map { decodeOrderDraft(it.encoded()) }

        // Then
        assertEquals<List<OrderDraftDecoding>>(drafts.map { OrderDraftDecoding.Decoded(it) }, decoded)
    }

    /** 驗證格式版本比較舊或比較新時都回報不支援 */
    @Test
    fun decodeOrderDraft_版本不認得_不支援() {
        // Given
        val texts = listOf(1, 3).map { validText().replace("\"version\":2", "\"version\":$it") }

        // When
        val decoded = texts.map(::decodeOrderDraft)

        // Then
        assertEquals<List<OrderDraftDecoding>>(List(texts.size) { OrderDraftDecoding.UnsupportedVersion }, decoded)
    }

    /** 驗證不是草稿、缺欄位、有不認得的值或來源筆數不對時回報讀不懂 */
    @Test
    fun decodeOrderDraft_內容不對_讀不懂() {
        // Given
        val valid = validText()
        val input = formOrder().toEditInput(emptyList())
        val oneSource = OrderDraft(
            OrderEditSession(OrderEditMode.Merge("BL-DRAFT-1", listOf(formOrder())), input, input),
            OrderDraftProgress.EDITING,
        )
        val texts = listOf(
            "",
            "不是 JSON",
            "[1]",
            "{}",
            "{\"version\":2}",
            valid.replace("\"progress\":\"editing\",", ""),
            valid.replace("\"progress\":\"editing\"", "\"progress\":\"unknown-progress\""),
            valid.replace("\"hasEditedPhotos\":false,", ""),
            valid.replace(",\"knownPaymentMethod\":null", ""),
            valid.replace("\"status\":\"quoting\"", "\"status\":\"unknown-status\""),
            valid.replace("\"value\":\"1000\"", "\"value\":\"一千\""),
            valid.replace("\"type\":\"existing\"", "\"type\":\"unknown-mode\""),
            oneSource.encoded(),
        )

        // When
        val decoded = texts.map(::decodeOrderDraft)

        // Then
        assertEquals<List<OrderDraftDecoding>>(List(texts.size) { OrderDraftDecoding.Unreadable }, decoded)
    }

    /**
     * 一份讀得回來的編輯草稿文字
     *
     * @return 編輯 `BL-001` 的草稿
     */
    private fun validText(): String {
        val base = formOrder()
        val input = base.toEditInput(emptyList())
        val session = OrderEditSession(OrderEditMode.Existing(base, emptyList()), input, input)
        return OrderDraft(session, OrderDraftProgress.EDITING).encoded()
    }
}
