package com.leoho.buyledger.shared.presentation.quote

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試報價頁的四個選擇器與它們的選項 */
class QuoteStorePickersTest {

    /** 接受三種付款方式的官網、只接受信用卡的蝦皮，以及不接受付款方式的面交 */
    private val orderSources = listOf(
        makeSource("官網", "Visa", "Apple Pay", "LINE Pay"),
        makeSource("蝦皮", "Visa"),
        makeSource("面交"),
    )

    /** 已經讀到主檔，還沒選訂單來源的輸入 */
    private val loaded = QuoteDraft(
        orderSources = orderSources,
        feeItems = listOf("金流手續費", "平台手續費", "包材費").map { makeFeeItem(it) },
    )

    /** 每個選擇器與開啟它的意圖 */
    private val openingIntents = mapOf(
        QuotePicker.CURRENCY to QuoteIntent.CurrencyPickerTapped,
        QuotePicker.ORDER_SOURCE to QuoteIntent.OrderSourcePickerTapped,
        QuotePicker.PAYMENT_METHOD to QuoteIntent.PaymentMethodPickerTapped,
        QuotePicker.FEE_ITEM to QuoteIntent.FeeItemPickerTapped,
    )

    /** 驗證沒有選擇器開啟時，點選四個欄位各開啟對應的選擇器 */
    @Test
    fun send_點選欄位_開啟對應的選擇器() = testQuote(draft = loaded.copy(orderSource = "官網")) {
        for ((picker, intent) in openingIntents) {
            // Given / When
            val opened = update(intent) { copy(presentedPicker = picker) }
            val dismissed = update(QuoteIntent.PickerDismissed) { copy(presentedPicker = null) }

            // Then
            assertEquals(picker, opened.presentedPicker)
            assertNull(dismissed.presentedPicker)
        }
    }

    /** 驗證已經有選擇器開啟時，點選其他欄位都不換成另一個選擇器 */
    @Test
    fun send_已有選擇器時點選其他欄位_保留原本的選擇器() = testQuote(draft = loaded.copy(orderSource = "官網")) {
        for ((picker, intent) in openingIntents) {
            // Given
            update(intent) { copy(presentedPicker = picker) }

            // When / Then
            for (otherIntent in openingIntents.values) {
                assertEquals(picker, update(otherIntent).presentedPicker)
            }
            update(QuoteIntent.PickerDismissed) { copy(presentedPicker = null) }
        }
    }

    // spectra-scenario: quote-pricing-formula / The payment method waits for the order source
    /** 驗證還沒選訂單來源時付款方式不可選擇，點選也不開啟選擇器 */
    @Test
    fun send_還沒選訂單來源時點選付款方式_不開啟選擇器() = testQuote(draft = loaded) {
        // Given / When
        val content = update(QuoteIntent.PaymentMethodPickerTapped)

        // Then
        assertFalse(content.isPaymentMethodSelectable)
        assertEquals(emptyList(), content.paymentMethodOptions)
        assertNull(content.presentedPicker)
    }

    /** 驗證選定來源幣別後換成新的幣別並關閉選擇器 */
    @Test
    fun send_選定來源幣別_更新幣別並關閉選擇器() = testQuote(
        draft = loaded.copy(presentedPicker = QuotePicker.CURRENCY),
    ) {
        // Given / When
        val content = update(QuoteIntent.CurrencySelected("JPY")) {
            copy(fromCurrency = CurrencyCode("JPY"), presentedPicker = null)
        }

        // Then
        assertEquals("JPY", content.fromCurrencyCode)
        assertNull(content.presentedPicker)
    }

    /** 驗證選定訂單來源後關閉選擇器，付款方式可以選擇，選項依名稱排序 */
    @Test
    fun send_選定訂單來源_關閉選擇器並列出接受的付款方式() = testQuote(
        draft = loaded.copy(presentedPicker = QuotePicker.ORDER_SOURCE),
    ) {
        // Given / When
        val content = update(QuoteIntent.OrderSourceSelected("官網")) {
            copy(orderSource = "官網", presentedPicker = null)
        }

        // Then
        assertEquals("官網", content.orderSource)
        assertTrue(content.isPaymentMethodSelectable)
        assertEquals(listOf("Apple Pay", "LINE Pay", "Visa"), content.paymentMethodOptions)
        assertNull(content.presentedPicker)
    }

    /** 驗證選定不接受任何付款方式的訂單來源時沒有付款方式的選項 */
    @Test
    fun send_選定不接受付款方式的來源_沒有付款方式的選項() = testQuote(draft = loaded) {
        // Given / When
        val content = update(QuoteIntent.OrderSourceSelected("面交")) { copy(orderSource = "面交") }

        // Then
        assertEquals(emptyList(), content.paymentMethodOptions)
    }

    /** 驗證選定付款方式後換成新的付款方式並關閉選擇器 */
    @Test
    fun send_選定付款方式_更新付款方式並關閉選擇器() = testQuote(
        draft = loaded.copy(orderSource = "官網", presentedPicker = QuotePicker.PAYMENT_METHOD),
    ) {
        // Given / When
        val content = update(QuoteIntent.PaymentMethodSelected("Visa")) {
            copy(paymentMethod = "Visa", presentedPicker = null)
        }

        // Then
        assertEquals("Visa", content.paymentMethod)
        assertNull(content.presentedPicker)
    }

    /** 驗證選定費用項目後加入費用並關閉選擇器 */
    @Test
    fun send_選定費用項目_加入費用並關閉選擇器() = testQuote(
        draft = loaded.copy(presentedPicker = QuotePicker.FEE_ITEM),
    ) {
        // Given / When
        val content = update(QuoteIntent.FeeItemSelected("平台手續費")) {
            copy(feeEntries = listOf(makeRateFee(name = "平台手續費", rate = "0")), presentedPicker = null)
        }

        // Then
        assertEquals(listOf("平台手續費"), content.fees.map { it.name })
        assertNull(content.presentedPicker)
    }

    /** 驗證沒有選擇就關閉選擇器時，已經選取的內容不變 */
    @Test
    fun send_沒有選擇就關閉選擇器_保留選取的內容() = testQuote(
        draft = loaded.copy(
            orderSource = "官網",
            paymentMethod = "Visa",
            presentedPicker = QuotePicker.PAYMENT_METHOD,
        ),
    ) {
        // Given / When
        val content = update(QuoteIntent.PickerDismissed) { copy(presentedPicker = null) }

        // Then
        assertEquals("KRW", content.fromCurrencyCode)
        assertEquals("官網", content.orderSource)
        assertEquals("Visa", content.paymentMethod)
        assertNull(content.presentedPicker)
    }

    /** 驗證訂單來源依主檔的順序全部列出，費用項目只列還沒加入的並依名稱排序 */
    @Test
    fun content_已有一筆費用_選項依各自的順序列出() {
        // 不用 `StoreTester`：受測的是由輸入算出選項的純函式，沒有意圖與副作用
        // Given
        val draft = loaded.copy(feeEntries = listOf(makeRateFee(name = "平台手續費", rate = "0.05")))

        // When
        val content = draft.toState(quoteCollator).content

        // Then
        assertEquals(listOf("官網", "蝦皮", "面交"), content.orderSourceOptions)
        assertEquals(listOf("包材費", "金流手續費"), content.feeItemOptions)
    }

    /**
     * 測試用的訂單來源，來源與付款方式都不帶費用
     *
     * @param name 訂單來源名稱
     * @param paymentMethods 接受的付款方式名稱
     * @return 新的 [OrderSourceInfo]
     */
    private fun makeSource(name: String, vararg paymentMethods: String) = OrderSourceInfo(
        name = name,
        fees = emptyList(),
        acceptedPaymentMethods = paymentMethods.map { AcceptedPaymentMethod(it, fees = emptyList()) },
    )
}
