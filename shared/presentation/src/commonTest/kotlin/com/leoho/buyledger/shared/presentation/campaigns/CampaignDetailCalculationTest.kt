package com.leoho.buyledger.shared.presentation.campaigns

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.makeLedgerOrder
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試開團詳情的內容：日期、結算與分貨都以固定值比對 */
class CampaignDetailCalculationTest {

    /** 顯示的開團，三個日期都不同 */
    private val campaign = makeCampaign("A團", CampaignStatus.CLOSED).copy(
        openDate = taipeiTime("2026-05-01T00:00:00"),
        closeDate = taipeiTime("2026-05-20T00:00:00"),
        settledDate = taipeiTime("2026-05-25T00:00:00"),
        notes = "備註",
    )

    /** Amy 已收款、已交付的訂單 */
    private val deliveredOrder = makeOrder(
        id = "amy-delivered-order",
        chargedAmount = "1000",
        itemCost = "400",
        day = 3,
        items = listOf("面膜" to 2, "乳液" to 1),
    ).copy(status = OrderStatus.DELIVERED, paymentReceiptStatus = PaymentReceiptStatus.RECEIVED)

    /** Amy 還沒收款的訂單 */
    private val unpaidOrder = makeOrder(
        id = "amy-unpaid-order",
        chargedAmount = "500",
        itemCost = "250",
        day = 4,
        items = listOf("化妝水" to 3),
    )

    /** Bob 已收款、還沒到貨的訂單 */
    private val waitingOrder = makeOrder(
        id = "bob-order",
        chargedAmount = "500",
        itemCost = "100",
        day = 5,
        items = listOf("帽子" to 1),
    ).copy(
        customer = LedgerCustomer(name = "Bob", initials = "B", tier = CustomerTier.REGULAR),
        paymentReceiptStatus = PaymentReceiptStatus.RECEIVED,
    )

    // spectra-scenario: campaign-management / Settlement totals
    // spectra-scenario: campaign-management / Group by customer
    /** 驗證開團的日期、結算的每個數字與每位客戶的分貨都是正確的值 */
    @Test
    fun calculateCampaignDetail_有收款與未收款的訂單_每個欄位都正確() {
        // Given
        val ledger = CampaignLedger(listOf(campaign), listOf(deliveredOrder, unpaidOrder, waitingOrder))
        val link = CampaignReminderLink("A團-id", "event", taipeiTime("2026-05-19T09:30:00"))

        // When
        val content = calculateCampaignDetail(
            campaign = campaign,
            ledger = ledger,
            link = link,
            isShowingUnpaidOnly = false,
            collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) },
        )

        // Then
        val expected = CampaignDetailContent.Loaded(
            name = "A團",
            status = CampaignStatus.CLOSED,
            isSettled = true,
            openDateEpochMillis = taipeiTime("2026-05-01T00:00:00").toEpochMilliseconds(),
            closeDateEpochMillis = taipeiTime("2026-05-20T00:00:00").toEpochMilliseconds(),
            settledDateEpochMillis = taipeiTime("2026-05-25T00:00:00").toEpochMilliseconds(),
            notes = "備註",
            reminderEpochMillis = taipeiTime("2026-05-19T09:30:00").toEpochMilliseconds(),
            isOrderReadFailed = false,
            figures = CampaignDetailFigures(expectedSettlement(), expectedDistribution()),
        )
        assertEquals(expected, content)
    }

    /**
     * 三筆訂單的結算
     *
     * @return 每個欄位都不同的預期值
     */
    private fun expectedSettlement(): CampaignSettlement = CampaignSettlement(
        receivables = "2000",
        receivedAmount = "1500",
        outstandingAmount = "500",
        receivedRatio = 0.75,
        totalCost = "750",
        profit = "1250",
        margin = "0.625",
        arrivedCount = 1,
        expectedArrivalCount = 3,
        arrivalRatio = 1.0 / 3,
    )

    /**
     * 兩位客戶的分貨
     *
     * @return 客戶依名稱排序，同一位客戶的訂單由新到舊
     */
    private fun expectedDistribution(): List<CampaignDistributionItem> = listOf(
        CampaignDistributionItem(
            customerName = "Amy",
            totalQuantity = 6,
            totalAmount = "1500",
            isFullyReceived = false,
            orders = listOf(
                CampaignOrderItem(
                    orderId = "amy-unpaid-order",
                    displayId = "amy-unpaid-orde",
                    itemSummary = "化妝水 x3",
                    chargedAmount = "500",
                    receiptStatus = PaymentReceiptStatus.PENDING,
                ),
                CampaignOrderItem(
                    orderId = "amy-delivered-order",
                    displayId = "amy-delivered-o",
                    itemSummary = "面膜 x2\n乳液 x1",
                    chargedAmount = "1000",
                    receiptStatus = PaymentReceiptStatus.RECEIVED,
                ),
            ),
        ),
        CampaignDistributionItem(
            customerName = "Bob",
            totalQuantity = 1,
            totalAmount = "500",
            isFullyReceived = true,
            orders = listOf(
                CampaignOrderItem(
                    orderId = "bob-order",
                    displayId = "bob-order",
                    itemSummary = "帽子 x1",
                    chargedAmount = "500",
                    receiptStatus = PaymentReceiptStatus.RECEIVED,
                ),
            ),
        ),
    )

    /**
     * 屬於這個開團的訂單
     *
     * @param id 訂單編號
     * @param chargedAmount 向客戶收取的金額
     * @param itemCost 商品成本
     * @param day 2026 年 5 月的日期
     * @param items 商品名稱與數量
     * @return 客戶是 Amy、還沒收款的訂單
     */
    private fun makeOrder(
        id: String,
        chargedAmount: String,
        itemCost: String,
        day: Int,
        items: List<Pair<String, Int>>,
    ): LedgerOrder = makeLedgerOrder(
        id = id,
        chargedAmount = chargedAmount,
        date = taipeiTime("2026-05-0${day}T12:00:00"),
        campaignNames = listOf("A團"),
    ).copy(
        itemCost = BigDecimal.parseString(itemCost),
        items = items.map { (name, quantity) -> LedgerOrderItem(name, name, quantity, BigDecimal.ONE) },
    )
}
