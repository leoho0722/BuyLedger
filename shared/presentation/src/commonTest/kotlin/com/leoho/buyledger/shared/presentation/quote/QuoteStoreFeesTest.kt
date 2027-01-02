package com.leoho.buyledger.shared.presentation.quote

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試報價頁的費用清單：訂單來源與付款方式帶入的費用、修改、刪除與加入 */
class QuoteStoreFeesTest {

    /** 蝦皮收平台手續費 5%，信用卡收 2%；官網的信用卡收 3%；面交不接受付款方式 */
    private val orderSources = listOf(
        OrderSourceInfo(
            name = "蝦皮",
            fees = listOf(makeFeeValue("平台手續費", "0.05")),
            acceptedPaymentMethods = listOf(
                AcceptedPaymentMethod("信用卡", fees = listOf(makeFeeValue("金流手續費", "0.02"))),
                AcceptedPaymentMethod("貨到付款", fees = emptyList()),
            ),
        ),
        OrderSourceInfo(
            name = "官網",
            fees = emptyList(),
            acceptedPaymentMethods = listOf(
                AcceptedPaymentMethod("信用卡", fees = listOf(makeFeeValue("金流手續費", "0.03"))),
            ),
        ),
        OrderSourceInfo(name = "面交", fees = emptyList(), acceptedPaymentMethods = emptyList()),
    )

    /** 已經讀到主檔，商品 1,000 元、目標毛利 30%，還沒選訂單來源的輸入 */
    private val loaded = makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "30").copy(
        orderSources = orderSources,
        feeItems = listOf(
            makeFeeItem("平台手續費"),
            makeFeeItem("金流手續費"),
            makeFeeItem("包材費", calculation = FeeCalculation.FIXED_AMOUNT, defaultValue = "30"),
        ),
    )

    /** 蝦皮帶入的費用 */
    private val platformFee =
        makeRateFee(name = "平台手續費", rate = "0.05", origin = FeeEntryOrigin.ORDER_SOURCE)

    /** 蝦皮的信用卡帶入的費用 */
    private val cardFee =
        makeRateFee(name = "金流手續費", rate = "0.02", origin = FeeEntryOrigin.PAYMENT_METHOD)

    /** 已經選定蝦皮與信用卡的輸入 */
    private val selected = loaded.copy(
        orderSource = "蝦皮",
        paymentMethod = "信用卡",
        feeEntries = listOf(platformFee, cardFee),
    )

    // spectra-scenario: quote-pricing-formula / Selecting a source and payment method brings in their fees
    /** 驗證依序選定訂單來源與付款方式時各帶入設定的費用，建議售價跟著改變 */
    @Test
    fun send_選定訂單來源與付款方式_各帶入設定的費用() = testQuote(draft = loaded) {
        // Given
        update(QuoteIntent.OrderSourceSelected("蝦皮")) { copy(orderSource = "蝦皮", feeEntries = listOf(platformFee)) }

        // When
        val content = update(QuoteIntent.PaymentMethodSelected("信用卡")) {
            copy(paymentMethod = "信用卡", feeEntries = listOf(platformFee, cardFee))
        }

        // Then
        val expectedFees = listOf(
            QuoteFee(name = "平台手續費", calculation = FeeCalculation.RATE, value = "5"),
            QuoteFee(name = "金流手續費", calculation = FeeCalculation.RATE, value = "2"),
        )
        assertEquals(expectedFees, content.fees)
        assertEquals("1590", (content.estimate as? QuoteEstimate.Available)?.suggestedTwd)
    }

    /** 驗證再選一次相同的訂單來源時保留使用者改過的費用，只關閉選擇器 */
    @Test
    fun send_選定相同的訂單來源_保留改過的費用() = testQuote(
        draft = selected.copy(
            feeEntries = listOf(platformFee.copy(value = BigDecimal.parseString("0.08")), cardFee),
            presentedPicker = QuotePicker.ORDER_SOURCE,
        ),
    ) {
        // Given / When
        val content = update(QuoteIntent.OrderSourceSelected("蝦皮")) { copy(presentedPicker = null) }

        // Then
        assertEquals(listOf("8", "2"), content.fees.map { it.value })
    }

    /** 驗證新的訂單來源接受目前的付款方式時保留付款方式，費用換成新的組合 */
    @Test
    fun send_改選也接受付款方式的來源_保留付款方式並換成新的費用() = testQuote(draft = selected) {
        // Given / When
        val content = update(QuoteIntent.OrderSourceSelected("官網")) {
            copy(orderSource = "官網", feeEntries = listOf(cardFee.copy(value = BigDecimal.parseString("0.03"))))
        }

        // Then
        assertEquals("信用卡", content.paymentMethod)
        assertEquals(
            listOf(QuoteFee(name = "金流手續費", calculation = FeeCalculation.RATE, value = "3")),
            content.fees,
        )
    }

    /** 驗證新的訂單來源不接受目前的付款方式時，清空付款方式並移除兩者帶入的費用 */
    @Test
    fun send_改選不接受付款方式的來源_清空付款方式與帶入的費用() = testQuote(
        draft = selected.copy(feeEntries = selected.feeEntries + makeFixedFee(name = "包材費", amount = "30")),
    ) {
        // Given / When
        val content = update(QuoteIntent.OrderSourceSelected("面交")) {
            copy(
                orderSource = "面交",
                paymentMethod = "",
                feeEntries = listOf(makeFixedFee(name = "包材費", amount = "30")),
            )
        }

        // Then
        assertEquals("", content.paymentMethod)
        assertEquals(listOf("包材費"), content.fees.map { it.name })
    }

    /** 驗證改選付款方式時移除舊付款方式帶入的費用，保留訂單來源的費用 */
    @Test
    fun send_改選付款方式_換掉舊付款方式的費用() = testQuote(draft = selected) {
        // Given / When
        val content = update(QuoteIntent.PaymentMethodSelected("貨到付款")) {
            copy(paymentMethod = "貨到付款", feeEntries = listOf(platformFee))
        }

        // Then
        assertEquals(listOf("平台手續費"), content.fees.map { it.name })
    }

    /** 驗證再選一次相同的付款方式時保留使用者改過的費用 */
    @Test
    fun send_選定相同的付款方式_保留改過的費用() = testQuote(
        draft = selected.copy(
            feeEntries = listOf(platformFee, cardFee.copy(value = BigDecimal.parseString("0.025"))),
            presentedPicker = QuotePicker.PAYMENT_METHOD,
        ),
    ) {
        // Given / When
        val content = update(QuoteIntent.PaymentMethodSelected("信用卡")) { copy(presentedPicker = null) }

        // Then
        assertEquals(listOf("5", "2.5"), content.fees.map { it.value })
    }

    /** 驗證還沒選訂單來源時忽略選定的付款方式 */
    @Test
    fun send_還沒選訂單來源時選定付款方式_狀態不變() = testQuote(draft = loaded) {
        // Given / When
        val content = update(QuoteIntent.PaymentMethodSelected("信用卡"))

        // Then
        assertEquals("", content.paymentMethod)
        assertEquals(emptyList(), content.fees)
    }

    /** 驗證比例費用以百分比輸入，四捨五入到小數兩位，並限制在 0% 到 100% */
    @Test
    fun send_修改比例費用_捨入到兩位小數並限制範圍() = testQuote(draft = selected) {
        // Given
        val cases = listOf(
            Triple("4.567", "0.0457", "4.57"),
            Triple("4.563", "0.0456", "4.56"),
            Triple("150", "1", "100"),
            Triple("-5", "0", "0"),
        )

        for ((input, rate, shown) in cases) {
            // When
            val content = update(QuoteIntent.FeeValueChanged("平台手續費", input)) {
                copy(feeEntries = listOf(platformFee.copy(value = BigDecimal.parseString(rate)), cardFee))
            }

            // Then
            assertEquals(listOf(shown, "2"), content.fees.map { it.value })
        }
    }

    /** 驗證固定金額的費用照輸入保留，負數當作 0 */
    @Test
    fun send_修改固定金額的費用_保留小數而且不小於零() = testQuote(
        draft = loaded.copy(feeEntries = listOf(makeFixedFee(name = "包材費", amount = "30"))),
    ) {
        for ((input, amount) in listOf("80.5" to "80.5", "-10" to "0")) {
            // Given / When
            val content = update(QuoteIntent.FeeValueChanged("包材費", input)) {
                copy(feeEntries = listOf(makeFixedFee(name = "包材費", amount = amount)))
            }

            // Then
            assertEquals(listOf(amount), content.fees.map { it.value })
        }
    }

    /** 驗證讀不懂的數值與清單內沒有的費用都不改變狀態 */
    @Test
    fun send_讀不懂的數值或沒有的費用_狀態不變() = testQuote(draft = selected) {
        // Given / When
        update(QuoteIntent.FeeValueChanged("平台手續費", "abc"))
        val content = update(QuoteIntent.FeeValueChanged("包材費", "80"))

        // Then
        assertEquals(listOf("5", "2"), content.fees.map { it.value })
    }

    /** 驗證刪除費用只移除指定的一筆，刪掉的項目可以再加入 */
    @Test
    fun send_刪除費用_只移除指定的一筆() = testQuote(draft = selected) {
        // Given / When
        val content = update(QuoteIntent.FeeDeleted("平台手續費")) { copy(feeEntries = listOf(cardFee)) }

        // Then
        assertEquals(listOf("金流手續費"), content.fees.map { it.name })
        assertEquals(listOf("包材費", "平台手續費"), content.feeItemOptions)
    }

    /** 驗證加入費用項目時以預設值接在最後 */
    @Test
    fun send_加入費用項目_以預設值接在最後() = testQuote(draft = selected) {
        // Given / When
        val content = update(QuoteIntent.FeeItemSelected("包材費")) {
            copy(feeEntries = feeEntries + makeFixedFee(name = "包材費", amount = "30"))
        }

        // Then
        val expectedFee = QuoteFee(name = "包材費", calculation = FeeCalculation.FIXED_AMOUNT, value = "30")
        assertEquals(expectedFee, content.fees.last())
        assertEquals(emptyList(), content.feeItemOptions)
    }

    /** 驗證加入清單內已有的費用，或主檔沒有的項目時，費用清單不變 */
    @Test
    fun send_加入已有或主檔沒有的項目_費用不變() = testQuote(draft = selected) {
        // Given / When
        update(QuoteIntent.FeeItemSelected("平台手續費"))
        val content = update(QuoteIntent.FeeItemSelected("關稅"))

        // Then
        assertEquals(listOf("平台手續費", "金流手續費"), content.fees.map { it.name })
    }

    /**
     * 訂單來源或付款方式設定的一筆費用
     *
     * @param name 費用項目名稱
     * @param rate 以小數表示的費率
     * @return 新的 [FeeItemValue]
     */
    private fun makeFeeValue(name: String, rate: String) =
        FeeItemValue(feeItemName = name, value = BigDecimal.parseString(rate))
}
