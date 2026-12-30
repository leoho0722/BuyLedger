package com.leoho.buyledger.ui.orders.detail

import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCostComponent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCostKind
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試成本拆解的圖與圖例使用的顏色 */
class OrderCostColorTest {

    /** 目前主題的顏色 */
    private val palette = LedgerPalette.light

    /** 驗證四個固定項目與前三項費用的顏色都不同，圖上才分得出來 */
    @Test
    fun orderCostColor_固定項目與三項費用_顏色都不同() {
        // Given
        val kinds = listOf(
            OrderDetailCostKind.ItemCost,
            OrderDetailCostKind.DomesticShipping,
            OrderDetailCostKind.InternationalShipping,
            OrderDetailCostKind.ForeignDomesticShipping,
        ) + List(3) { makeFee(it) }

        // When
        val colors = kinds.map { orderCostColor(makeComponent(it), palette) }

        // Then
        assertEquals(colors.distinct(), colors)
    }

    /** 驗證費用超過三項時從第一種顏色重新開始 */
    @Test
    fun orderCostColor_第四項費用_回到第一種顏色() {
        // When
        val color = orderCostColor(makeComponent(makeFee(index = 3)), palette)

        // Then
        assertEquals(orderCostColor(makeComponent(makeFee(index = 0)), palette), color)
    }

    /**
     * 建立一項費用
     *
     * @param index 在費用中的位置，從 0 開始
     * @return 有名稱的費用
     */
    private fun makeFee(index: Int): OrderDetailCostKind = OrderDetailCostKind.Fee(name = "費用 $index", index = index)

    /**
     * 建立一個成本項目
     *
     * @param kind 項目的種類
     * @return 識別字串與金額固定的項目
     */
    private fun makeComponent(kind: OrderDetailCostKind): OrderDetailCostComponent =
        OrderDetailCostComponent(identifier = "id", kind = kind, amount = "100")
}
