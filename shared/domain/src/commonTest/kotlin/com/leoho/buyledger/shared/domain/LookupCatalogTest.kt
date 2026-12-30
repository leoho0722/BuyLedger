package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import kotlin.test.Test
import kotlin.test.assertEquals

/** 付款方式分類的查詢與各種主檔的名稱清單 */
class LookupCatalogTest {

    /** 不是無卡付款，也不是銀行匯款的分類 */
    private val noFlags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)

    /** 是銀行匯款、不是無卡付款的分類 */
    private val bankTransferFlags = PaymentMethodFlags(isCardless = false, isBankTransfer = true)

    /** 是無卡付款、不是銀行匯款的分類 */
    private val cardlessFlags = PaymentMethodFlags(isCardless = true, isBankTransfer = false)

    // spectra-scenario: condition-readability / Existing invalid and boundary inputs remain unchanged
    // spectra-scenario: condition-readability / Existing invalid and boundary inputs remain unchanged / Boundary outputs
    // spectra-scenario: lookup-management / Duplicate payment method names do not terminate the screen / classification lookup by name
    /** 驗證同名的付款方式採用第一筆的分類，查不到名稱時兩種分類都不是 */
    @Test
    fun paymentMethodFlags_重複名稱_採用第一筆的旗標() {
        // Given
        val duplicated = LookupCatalog(
            paymentMethods = listOf(
                PaymentMethodInfo("匯款", bankTransferFlags),
                PaymentMethodInfo("匯款", cardlessFlags),
            ),
        )
        val creditCard = LookupCatalog(paymentMethods = listOf(PaymentMethodInfo("信用卡", noFlags)))

        // When
        val flags = listOf(
            duplicated.paymentMethodFlags("匯款"),
            creditCard.paymentMethodFlags("信用卡"),
            creditCard.paymentMethodFlags("orders.list.label.cashDelivery"),
        )

        // Then
        assertEquals(listOf(bankTransferFlags, noFlags, noFlags), flags)
    }

    /** 驗證付款方式名稱只有寫法不同時視為同名，仍採用第一筆的分類 */
    @Test
    fun paymentMethodFlags_名稱的兩種寫法_採用第一筆的旗標() {
        // Given
        val catalog = LookupCatalog(
            paymentMethods = listOf(
                PaymentMethodInfo(DECOMPOSED_NAME, bankTransferFlags),
                PaymentMethodInfo(COMPOSED_NAME, cardlessFlags),
            ),
        )

        // When
        val flags = catalog.paymentMethodFlags(COMPOSED_NAME)

        // Then
        assertEquals(bankTransferFlags, flags)
    }

    /** 驗證訂單來源名稱清單由訂單來源設定衍生，順序相同 */
    @Test
    fun orderSourceNames_目錄含訂單來源設定_由設定衍生名稱清單並保留順序() {
        // Given
        val catalog = LookupCatalog(
            orderSourceInfos = listOf(
                makeOrderSource("蝦皮", fees = listOf(makeFeeValue("平台手續費", "5"))),
                makeOrderSource("IG"),
            ),
        )

        // When
        val orderSources = catalog.orderSourceNames

        // Then
        assertEquals(listOf("蝦皮", "IG"), orderSources)
    }

    /** 驗證每種主檔各取自己的名稱清單 */
    @Test
    fun names_四種主檔_各自的名稱清單() {
        // Given
        val catalog = LookupCatalog(
            orderSourceInfos = listOf(makeOrderSource("蝦皮")),
            categories = listOf("零食", "茶"),
            paymentMethods = listOf(PaymentMethodInfo("匯款", bankTransferFlags)),
            reconciliationStatuses = listOf("已對帳"),
            feeItems = listOf(makeFeeItemInfo("平台手續費")),
        )

        // When
        val names = LookupKind.entries.map(catalog::names)

        // Then
        assertEquals(listOf(listOf("蝦皮"), listOf("零食", "茶"), listOf("匯款"), listOf("已對帳")), names)
    }
}
