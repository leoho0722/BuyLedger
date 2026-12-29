package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單來源表單的顯示內容、輸入修改、費率捨入與送出前的預檢 */
class OrderSourceEditFormTest {

    /** 依 UTF-16 的順序比較的排序規則 */
    private val collator = orderSourceCollator

    /** 開啟 Shop 時的輸入 */
    private val shopDraft = draftOf(shop, sourceCatalog)

    /** 三個百分比小數位的比例費用項目 */
    private val theta = makeSourceFeeItem("Theta", FeeCalculation.RATE, "0.03666")

    /** 自身與付款方式底下都是三位百分比小數費率的訂單來源 */
    private val preciseSource = OrderSourceInfo(
        name = "Precise",
        fees = listOf(feeValue("Alpha", "0.03666")),
        acceptedPaymentMethods = listOf(AcceptedPaymentMethod("Card", listOf(feeValue("Beta", "0.03666")))),
    )

    /** 驗證開啟表單時比例以百分比顯示，選項排除另一邊已有的費用項目而且包含自己 */
    @Test
    fun editingOrderSourceForm_開啟時_內容與選項符合設定() {
        // Given / When
        val form = editingOrderSourceForm(shop, sourceCatalog, collator)

        // Then
        assertEquals("Shop", form.originalName)
        assertEquals("Shop", form.name)
        assertEquals(
            listOf(OrderSourceFeeRow("Alpha", FeeCalculation.RATE, "5", listOf("Alpha", "Delta", "Gamma"))),
            form.fees,
        )
        assertEquals(
            listOf(
                OrderSourcePaymentRow(
                    paymentMethodName = "Card",
                    options = listOf("Card", "Cash", "Wallet"),
                    fees = listOf(
                        OrderSourceFeeRow("Beta", FeeCalculation.RATE, "2", listOf("Beta", "Delta", "Gamma")),
                    ),
                    canAddFee = true,
                ),
            ),
            form.acceptedPaymentMethods,
        )
        assertTrue(form.canAddFee)
        assertTrue(form.canAddAcceptedPaymentMethod)
        assertTrue(form.canSubmit)
        assertFalse(form.hasUnsavedChanges)
    }

    /** 驗證固定金額的費用以原值顯示與保存 */
    @Test
    fun editingOrderSourceForm_固定金額費用_顯示與保存原值() {
        // Given
        val source = OrderSourceInfo("Fixed", listOf(feeValue("Gamma", "30")), emptyList())

        // When
        val form = editingOrderSourceForm(source, sourceCatalog, collator)

        // Then
        assertEquals("30", form.fees.single().value)
        assertEquals(source, form.draft.candidate())
    }

    /** 驗證沒有任何設定時列出全部費用項目，依名稱排序 */
    @Test
    fun feeOptions_沒有任何設定_列出全部並排序() {
        // Given
        val draft = draftOf(insta, sourceCatalog)

        // When
        val options = draft.feeOptions(collator, current = null)

        // Then
        assertEquals(listOf("Alpha", "Beta", "Delta", "Gamma"), options)
    }

    /** 驗證付款方式可以選其他付款方式已有的費用項目，不能選自身費用已有的 */
    @Test
    fun paymentFeeOptions_其他付款方式已有_仍可選() {
        // Given
        val draft = shopDraft.addingPaymentMethod(collator)

        // When
        val options = draft.paymentFeeOptions(collator, "Cash", current = null)

        // Then
        assertEquals(listOf("Beta", "Delta", "Gamma"), options)
    }

    /** 驗證加入、刪除與改選自身費用時帶入排序最前的項目與新項目的預設值 */
    @Test
    fun fees_加入刪除與改選_帶入預設值() {
        // Given / When
        val added = shopDraft.addingFee(collator)
        val removed = shopDraft.removingFee("Alpha")
        val selected = shopDraft.selectingFeeItem("Alpha", "Gamma")
        val unknown = shopDraft.selectingFeeItem("Alpha", "Missing")

        // Then
        assertEquals(listOf(feeDraft("Alpha", "5"), feeDraft("Delta", "15")), added.fees)
        assertEquals(emptyList(), removed.fees)
        assertEquals(listOf(feeDraft("Gamma", "30")), selected.fees)
        assertEquals(shopDraft, unknown)
    }

    /** 驗證加入的付款方式是排序最前的未接受方式，改選付款方式保留底下的費用 */
    @Test
    fun paymentMethods_加入移除與改選_保留費用() {
        // Given / When
        val added = shopDraft.addingPaymentMethod(collator)
        val removed = shopDraft.removingPaymentMethod("Card")
        val selected = shopDraft.selectingPaymentMethod("Card", "Wallet")

        // Then
        assertEquals(listOf("Card", "Cash"), added.acceptedPaymentMethods.map { it.paymentMethodName })
        assertEquals(emptyList(), removed.acceptedPaymentMethods)
        assertEquals(
            listOf(shopDraft.acceptedPaymentMethods.single().copy(paymentMethodName = "Wallet")),
            selected.acceptedPaymentMethods,
        )
    }

    /** 驗證付款方式底下費用的加入、刪除、改選與輸入 */
    @Test
    fun paymentFees_加入刪除改選與輸入_只改指定的付款方式() {
        // Given / When
        val added = shopDraft.addingPaymentFee(collator, "Card")
        val removed = shopDraft.removingPaymentFee("Card", "Beta")
        val selected = shopDraft.selectingPaymentFeeItem("Card", "Beta", "Gamma")
        val typed = shopDraft.typingPaymentFee("Card", "Beta", sourceDecimal("2.5"))

        // Then
        val results = listOf(added, removed, selected, typed).map { it.acceptedPaymentMethods.single() }
        val expected = listOf(
            listOf(feeDraft("Beta", "2"), feeDraft("Delta", "15")),
            emptyList(),
            listOf(feeDraft("Gamma", "30")),
            listOf(feeDraft("Beta", "2.5")),
        )
        assertEquals(expected, results.map { it.fees })
        assertEquals(List(4) { "Card" }, results.map { it.paymentMethodName })
    }

    // spectra-scenario: lookup-management / A rate with three percentage decimals
    /** 驗證自身費用與付款方式底下輸入的三位小數百分比都捨入到兩位 */
    @Test
    fun candidate_比例超過兩位小數_捨入到百分比兩位() {
        // Given
        val draft = shopDraft
            .typingFee("Alpha", sourceDecimal("3.666"))
            .typingPaymentFee("Card", "Beta", sourceDecimal("3.666"))

        // When
        val candidate = draft.candidate()

        // Then
        assertEquals(listOf(feeValue("Alpha", "0.0367")), candidate.fees)
        assertEquals(listOf(feeValue("Beta", "0.0367")), candidate.acceptedPaymentMethods.single().fees)
    }

    // spectra-scenario: lookup-management / A rate stored earlier is not rewritten
    /** 驗證沒改動的三位百分比小數費率維持原值而且不算未儲存的變更 */
    @Test
    fun candidate_既有費率超過兩位小數_沒改動時維持原值() {
        // Given
        val form = editingOrderSourceForm(preciseSource, sourceCatalog, collator)

        // When
        val candidate = form.draft.candidate()

        // Then
        assertEquals(preciseSource, candidate)
        assertFalse(form.hasUnsavedChanges)
    }

    // spectra-scenario: lookup-management / Changing the payment method keeps the rates under it
    /** 驗證改選付款方式後底下的三位百分比小數費率維持原值 */
    @Test
    fun candidate_改選付款方式_底下的費率維持原值() {
        // Given
        val draft = draftOf(preciseSource, sourceCatalog).selectingPaymentMethod("Card", "Wallet")

        // When
        val candidate = draft.candidate()

        // Then
        assertEquals(
            listOf(AcceptedPaymentMethod("Wallet", listOf(feeValue("Beta", "0.03666")))),
            candidate.acceptedPaymentMethods,
        )
    }

    /** 驗證新加入的付款方式帶入三位百分比小數的預設費率時捨入到兩位 */
    @Test
    fun candidate_新付款方式帶入預設費率_捨入() {
        // Given
        val catalog = sourceCatalog.copy(feeItems = listOf(theta))
        val draft = draftOf(insta, catalog).addingPaymentMethod(collator).addingPaymentFee(collator, "Card")

        // When
        val candidate = draft.candidate()

        // Then
        assertEquals(
            listOf(AcceptedPaymentMethod("Card", listOf(feeValue("Theta", "0.0367")))),
            candidate.acceptedPaymentMethods,
        )
    }

    // spectra-scenario: lookup-management / A rate that rounds into the allowed range
    /** 驗證捨入後剛好百分之百的費率通過預檢 */
    @Test
    fun submission_比例捨入後剛好百分之百_可以更新() {
        // Given
        val draft = shopDraft.typingFee("Alpha", sourceDecimal("100.004"))

        // When
        val submission = draft.submission()

        // Then
        val edited = shop.copy(fees = listOf(feeValue("Alpha", "1")))
        assertEquals(OrderSourceSubmission.Update(shop, edited), submission)
    }

    // spectra-scenario: lookup-management / A fixed amount keeps its decimals
    /** 驗證固定金額超過兩位小數維持輸入值 */
    @Test
    fun candidate_固定金額超過兩位小數_維持原值() {
        // Given
        val draft = draftOf(insta, sourceCatalog)
            .addingFee(collator)
            .selectingFeeItem("Alpha", "Gamma")
            .typingFee("Gamma", sourceDecimal("30.555"))

        // When
        val candidate = draft.candidate()

        // Then
        assertEquals(listOf(feeValue("Gamma", "30.555")), candidate.fees)
    }

    // spectra-scenario: lookup-management / Each accepted payment method carries its own value of the same fee item
    /** 驗證不同付款方式的同一個費用項目各自保存數值 */
    @Test
    fun submission_同一費用項目在不同付款方式_各自保存數值() {
        // Given
        val draft = shopDraft
            .addingPaymentMethod(collator)
            .addingPaymentFee(collator, "Cash")
            .typingPaymentFee("Cash", "Beta", sourceDecimal("1"))

        // When
        val submission = draft.submission()

        // Then
        val edited = shop.copy(
            acceptedPaymentMethods = shop.acceptedPaymentMethods +
                AcceptedPaymentMethod("Cash", listOf(feeValue("Beta", "0.01"))),
        )
        assertEquals(OrderSourceSubmission.Update(shop, edited), submission)
    }

    /** 驗證名稱只有空白時擋下 */
    @Test
    fun submission_名稱只有空白_顯示名稱錯誤() {
        // Given
        val draft = shopDraft.copy(name = " \n ")

        // When
        val submission = draft.submission()

        // Then
        assertEquals(OrderSourceSubmission.Reject(OrderSourceFormRejection.EmptyName), submission)
    }

    // spectra-scenario: lookup-management / A fee item on both the order source and a payment method is refused
    /** 驗證付款方式底下不提供自身已有的費用項目，兩邊都有時擋下 */
    @Test
    fun submission_自身與付款方式用到同一費用項目_顯示設定錯誤() {
        // Given
        val method = shopDraft.acceptedPaymentMethods.single().copy(fees = listOf(feeDraft("Alpha", "1")))
        val draft = shopDraft.copy(acceptedPaymentMethods = listOf(method))

        // When
        val submission = draft.submission()

        // Then
        assertFalse("Alpha" in shopDraft.paymentFeeOptions(collator, "Card", current = null))
        assertEquals(
            OrderSourceSubmission.Reject(OrderSourceFormRejection.FeeItemOnSourceAndPaymentMethod("Alpha")),
            submission,
        )
    }

    /** 驗證數值超出計算方式的範圍時擋下 */
    @Test
    fun submission_費率超過百分之百_顯示數值錯誤() {
        // Given
        val draft = shopDraft.typingFee("Alpha", sourceDecimal("120"))

        // When
        val submission = draft.submission()

        // Then
        assertEquals(OrderSourceSubmission.Reject(OrderSourceFormRejection.InvalidFeeValue("Alpha")), submission)
    }

    /** 驗證改名不撞名時直接更新，撞到另一個訂單來源時先詢問合併 */
    @Test
    fun submission_改名_撞名時詢問合併() {
        // Given
        val renamed = shopDraft.copy(name = "Store")
        val collided = shopDraft.copy(name = " Insta ")

        // When
        val submissions = listOf(renamed, collided).map { it.submission() }

        // Then
        assertEquals(
            listOf(OrderSourceSubmission.Update(shop, shop.copy(name = "Store")), OrderSourceSubmission.ConfirmMerge),
            submissions,
        )
    }
}
