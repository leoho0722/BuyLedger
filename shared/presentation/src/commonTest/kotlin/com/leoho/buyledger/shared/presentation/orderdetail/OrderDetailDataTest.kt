package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試詳情的顯示規則：文字欄位、金額摘要、成本拆解與選項 */
class OrderDetailDataTest {

    /** 驗證訂單來源去除前後空白 */
    @Test
    fun toDetailData_訂單來源有前後空白_去除空白() {
        // Given
        val order = testOrder(orderSource = " 蝦皮 ")

        // When
        val detail = order.toDetailData(numericCollator)

        // Then
        assertEquals("蝦皮", detail.orderSource)
    }

    /** 驗證只有空白的訂單來源視為沒有 */
    @Test
    fun toDetailData_訂單來源只有空白_沒有來源() {
        // Given
        val order = testOrder(orderSource = "   ")

        // When
        val detail = order.toDetailData(numericCollator)

        // Then
        assertNull(detail.orderSource)
    }

    /** 驗證商品類別與開團名稱去除空白、略過空名稱並保留順序 */
    @Test
    fun toDetailData_名稱含空白與空值_只留有效名稱() {
        // Given
        val order = testOrder(categories = listOf(" 咖啡 ", "", "點心"), campaignNames = listOf("  春季 ", "", "夏季"))

        // When
        val detail = order.toDetailData(numericCollator)

        // Then
        assertEquals(listOf("咖啡", "點心"), detail.categories)
        assertEquals(listOf("春季", "夏季"), detail.campaignNames)
    }

    /** 驗證沒有有效類別與開團時是空清單 */
    @Test
    fun toDetailData_名稱全是空白_是空清單() {
        // Given
        val order = testOrder(categories = listOf("", " "), campaignNames = listOf("", " "))

        // When
        val detail = order.toDetailData(numericCollator)

        // Then
        assertEquals(emptyList(), detail.categories)
        assertEquals(emptyList(), detail.campaignNames)
    }

    /** 驗證只有空白與換行的備註視為沒有 */
    @Test
    fun toDetailData_備註只有空白_沒有備註() {
        // Given
        val order = testOrder(notes = " \n ")

        // When
        val detail = order.toDetailData(numericCollator)

        // Then
        assertNull(detail.notes)
    }

    /** 驗證有內容的備註原樣顯示 */
    @Test
    fun toDetailData_備註有內容_原樣顯示() {
        // Given
        val order = testOrder(notes = " 注意 ")

        // When
        val detail = order.toDetailData(numericCollator)

        // Then
        assertEquals(" 注意 ", detail.notes)
    }

    /** 驗證無卡折抵與補款都是 0 時沒有無卡明細 */
    @Test
    fun toDetailData_無卡金額皆為零_沒有無卡明細() {
        // Given
        val order = testOrder()

        // When
        val detail = order.toDetailData(numericCollator)

        // Then
        assertNull(detail.cardless)
    }

    /** 驗證只有折抵或只有補款時都有無卡明細 */
    @Test
    fun toDetailData_只有一種無卡金額_有無卡明細() {
        // Given
        val deducted = testOrder(cardlessDeductionAmount = "100")
        val supplemented = testOrder(cardlessSupplementAmount = "50")

        // When
        val deductedDetail = deducted.toDetailData(numericCollator)
        val supplementedDetail = supplemented.toDetailData(numericCollator)

        // Then
        assertEquals(OrderDetailCardless("100", "0"), deductedDetail.cardless)
        assertEquals(OrderDetailCardless("0", "50"), supplementedDetail.cardless)
    }

    /** 驗證總成本是 0 時沒有成本拆解，大於 0 時有 */
    @Test
    fun toDetailData_總成本為零或正值_決定有沒有成本拆解() {
        // Given
        val empty = testOrder()
        val costly = testOrder(itemCost = "100")

        // When
        val emptyDetail = empty.toDetailData(numericCollator)
        val costlyDetail = costly.toDetailData(numericCollator)

        // Then
        assertNull(emptyDetail.costBreakdown)
        assertEquals("100", assertNotNull(costlyDetail.costBreakdown).totalCost)
    }

    /** 驗證收款扣掉無卡折抵、加上補款，毛利率是獲利占收款的比例 */
    @Test
    fun toDetailData_有收款與成本_算出摘要() {
        // Given
        val order = testOrder(
            chargedAmount = "1000",
            cardlessDeductionAmount = "100",
            cardlessSupplementAmount = "100",
            itemCost = "400",
            domesticShipping = "100",
            feeEntries = listOf(testFee("包材費", "30")),
        )

        // When
        val financials = order.toDetailData(numericCollator).financials

        // Then
        assertEquals("1000", financials.revenue)
        assertEquals("530", financials.totalCost)
        assertEquals("30", financials.fees)
        assertEquals("470", financials.profit)
        assertEquals("0.47", financials.margin)
        assertFalse(financials.isProfitNegative)
    }

    /** 驗證舊訂單的折抵大於收款而實收為負時不給毛利率，不把虧損算成正的百分比 */
    @Test
    fun toDetailData_實收為負_沒有毛利率() {
        // Given
        val order = testOrder(chargedAmount = "1000", cardlessDeductionAmount = "1500")

        // When
        val financials = order.toDetailData(numericCollator).financials

        // Then
        assertNull(financials.margin)
        assertEquals("-500", financials.profit)
        assertTrue(financials.isProfitNegative)
    }

    /** 驗證沒有收款時不給毛利率，虧損時標示獲利為負 */
    @Test
    fun toDetailData_沒有收款_沒有毛利率() {
        // Given
        val order = testOrder(itemCost = "100")

        // When
        val financials = order.toDetailData(numericCollator).financials

        // Then
        assertNull(financials.margin)
        assertEquals("-100", financials.profit)
        assertTrue(financials.isProfitNegative)
    }

    /** 驗證商品小計是單價乘數量 */
    @Test
    fun toDetailData_有商品_列出小計() {
        // Given
        val order = testOrder(items = listOf(LedgerOrderItem("1", "耳機", 2, amount("1.5"))))

        // When
        val detail = order.toDetailData(numericCollator)

        // Then
        assertEquals(listOf(OrderDetailItem("1", "耳機", 2, "3")), detail.items)
    }

    /** 驗證一般訂單的狀態選項排除已合併，已合併訂單保留全部 */
    @Test
    fun toDetailData_狀態選項_只有已合併訂單含已合併() {
        // Given
        val regular = testOrder(status = OrderStatus.CONFIRMED)
        val merged = testOrder(status = OrderStatus.MERGED)

        // When
        val regularOptions = regular.toDetailData(numericCollator).statusOptions.map { it.status }
        val mergedOptions = merged.toDetailData(numericCollator).statusOptions.map { it.status }

        // Then
        assertEquals(OrderStatus.entries.filter { it != OrderStatus.MERGED }, regularOptions)
        assertEquals(OrderStatus.entries.toList(), mergedOptions)
    }

    // spectra-scenario: order-merge / Entry hidden for merged and cancelled orders
    /** 驗證已合併與已取消的訂單不提供合併 */
    @Test
    fun toDetailData_已合併或已取消_不提供合併() {
        // Given
        val statuses = listOf(OrderStatus.CONFIRMED, OrderStatus.CANCELLED, OrderStatus.MERGED)

        // When
        val results = statuses.map { testOrder(status = it).toDetailData(numericCollator).canMerge }

        // Then
        assertEquals(listOf(true, false, false), results)
    }

    /** 驗證含三種運費與兩筆費用的訂單依固定項目、費用名稱順序列出，費用帶出在費用中的位置 */
    @Test
    fun toDetailData_三種運費與兩筆費用_依順序列出成本項目() {
        // Given
        val order = testOrder(
            itemCost = "100",
            domesticShipping = "11",
            internationalShipping = "22",
            foreignDomesticShipping = "33",
            chargedAmount = "1010",
            feeEntries = listOf(
                testFee("刷卡手續費", "0.01", FeeCalculation.RATE, FeeRateBase.FOREIGN_CARD_PAYMENT),
                testFee("包材費", "30"),
            ),
        )

        // When
        val components = components(order.toDetailData(orderedCollator("包材費", "刷卡手續費")))

        // Then
        assertEquals(
            listOf(
                OrderDetailCostComponent("itemCost", OrderDetailCostKind.ItemCost, "100"),
                OrderDetailCostComponent("domesticShipping", OrderDetailCostKind.DomesticShipping, "11"),
                OrderDetailCostComponent("internationalShipping", OrderDetailCostKind.InternationalShipping, "22"),
                OrderDetailCostComponent("foreignDomesticShipping", OrderDetailCostKind.ForeignDomesticShipping, "33"),
                OrderDetailCostComponent("fee:包材費", OrderDetailCostKind.Fee("包材費", index = 0), "30"),
                OrderDetailCostComponent("fee:刷卡手續費", OrderDetailCostKind.Fee("刷卡手續費", index = 1), "1.33"),
            ),
            components,
        )
    }

    /** 驗證三筆費率費用各自計算金額，七個成本項目的識別值都不同 */
    @Test
    fun toDetailData_三筆費用_算出七項金額() {
        // Given
        val order = testOrder(
            itemCost = "100",
            domesticShipping = "11",
            internationalShipping = "22",
            foreignDomesticShipping = "33",
            chargedAmount = "1000",
            feeEntries = listOf(
                testFee("刷卡手續費", "0.01", FeeCalculation.RATE, FeeRateBase.FOREIGN_CARD_PAYMENT),
                testFee("平台手續費", "0.02", FeeCalculation.RATE, rounding = FeeRounding.ROUND_UP),
                testFee("金流手續費", "0.03", FeeCalculation.RATE),
            ),
        )

        // When
        val components = components(order.toDetailData(orderedCollator("刷卡手續費", "平台手續費", "金流手續費")))

        // Then
        assertEquals(listOf("100", "11", "22", "33", "1.33", "20", "30"), components.map { it.amount })
        assertEquals(listOf(0, 1, 2), fees(components).map { it.index })
        assertEquals(7, components.map { it.identifier }.toSet().size)
    }

    // spectra-scenario: order-fee-items / Fee item colors follow the name order
    /** 驗證四個費用項目依名稱中的數值排序，位置由 0 起依序給平台輪流上色 */
    @Test
    fun toDetailData_四個費用項目_依名稱順序給位置() {
        // Given
        val order = testOrder(
            itemCost = "100",
            domesticShipping = "11",
            internationalShipping = "22",
            foreignDomesticShipping = "33",
            feeEntries = listOf(
                testFee("手續費10", "10"),
                testFee("手續費2", "2"),
                testFee("手續費3", "3"),
                testFee("手續費1", "1"),
            ),
        )

        // When
        val components = components(order.toDetailData(numericCollator))

        // Then
        assertEquals(
            listOf(
                OrderDetailCostKind.Fee("手續費1", index = 0),
                OrderDetailCostKind.Fee("手續費2", index = 1),
                OrderDetailCostKind.Fee("手續費3", index = 2),
                OrderDetailCostKind.Fee("手續費10", index = 3),
            ),
            fees(components),
        )
    }

    // spectra-scenario: order-fee-items / A fee item named like a fixed segment stays separate
    /** 驗證費用項目與國際運費同名時兩項都保留，識別值與種類各自獨立 */
    @Test
    fun toDetailData_費用與國際運費同名_兩項都在() {
        // Given
        val order = testOrder(internationalShipping = "320", feeEntries = listOf(testFee("國際運費", "50")))

        // When
        val components = components(order.toDetailData(numericCollator))

        // Then
        assertEquals(
            listOf(OrderDetailCostKind.InternationalShipping, OrderDetailCostKind.Fee("國際運費", index = 0)),
            components.map { it.kind },
        )
        assertEquals(listOf("320", "50"), components.map { it.amount })
        assertEquals(2, components.map { it.identifier }.toSet().size)
    }

    /** 驗證費用名稱和固定項目的翻譯鍵相同時，仍原樣帶出名稱且識別值不同 */
    @Test
    fun toDetailData_費用名稱等於翻譯鍵_原樣帶出() {
        // Given
        val order = testOrder(itemCost = "100", feeEntries = listOf(testFee("orders.detail.label.itemCost", "5")))

        // When
        val components = components(order.toDetailData(numericCollator))

        // Then
        assertEquals(
            listOf(OrderDetailCostKind.ItemCost, OrderDetailCostKind.Fee("orders.detail.label.itemCost", index = 0)),
            components.map { it.kind },
        )
        assertEquals(2, components.map { it.identifier }.toSet().size)
    }

    /** 驗證金額是 0 或負數的成本與費用都不列出 */
    @Test
    fun toDetailData_非正值項目_不列出() {
        // Given
        val orders = listOf("0", "-1").map { value ->
            testOrder(
                itemCost = value,
                domesticShipping = value,
                internationalShipping = value,
                foreignDomesticShipping = value,
                chargedAmount = "1",
                feeEntries = listOf(testFee("包材費", value)),
            )
        }

        // When
        val details = orders.map { it.toDetailData(numericCollator) }

        // Then
        details.forEach { assertNull(it.costBreakdown) }
    }

    /** 驗證 0 元的項目不列出，0.01 元的項目仍保留 */
    @Test
    fun toDetailData_零與極小正值混合_只留正值() {
        // Given
        val order = testOrder(
            itemCost = "0.01",
            internationalShipping = "0.01",
            chargedAmount = "1",
            feeEntries = listOf(testFee("包材費", "0"), testFee("金流手續費", "0.01")),
        )

        // When
        val components = components(order.toDetailData(orderedCollator("包材費", "金流手續費")))

        // Then
        assertEquals(
            listOf("itemCost", "internationalShipping", "fee:金流手續費"),
            components.map { it.identifier },
        )
        assertEquals(listOf("0.01", "0.01", "0.01"), components.map { it.amount })
        assertEquals(listOf(0), fees(components).map { it.index })
    }

    /** 驗證總成本是正數時，負數的項目不列出 */
    @Test
    fun toDetailData_部分項目為負_只列正值() {
        // Given
        val order = testOrder(itemCost = "100", domesticShipping = "-1", chargedAmount = "1")

        // When
        val components = components(order.toDetailData(numericCollator))

        // Then
        assertEquals(listOf("itemCost"), components.map { it.identifier })
    }

    /**
     * 取出成本拆解的項目
     *
     * @param detail 顯示內容
     * @return 成本項目
     */
    private fun components(detail: OrderDetailData): List<OrderDetailCostComponent> =
        assertNotNull(detail.costBreakdown).components

    /**
     * 依列出的順序取出費用項目
     *
     * @param components 成本項目
     * @return 費用項目的名稱與位置
     */
    private fun fees(components: List<OrderDetailCostComponent>): List<OrderDetailCostKind.Fee> =
        components.mapNotNull { it.kind as? OrderDetailCostKind.Fee }
}
