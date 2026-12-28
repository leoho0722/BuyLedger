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
        val fixedKinds = OrderDetailCostKind.entries.filter { it != OrderDetailCostKind.FEE }
        val components = fixedKinds.map { makeComponent(it) } + List(3) { makeFee(it) }

        // When
        val colors = components.map { orderCostColor(it, palette) }

        // Then
        assertEquals(colors.distinct(), colors)
    }

    /** 驗證費用超過三項時從第一種顏色重新開始 */
    @Test
    fun orderCostColor_第四項費用_回到第一種顏色() {
        // When
        val color = orderCostColor(makeFee(index = 3), palette)

        // Then
        assertEquals(orderCostColor(makeFee(index = 0), palette), color)
    }

    /**
     * 建立一項費用
     *
     * @param index 在費用中的位置，從 0 開始
     * @return 有名稱的費用
     */
    private fun makeFee(index: Int): OrderDetailCostComponent = OrderDetailCostComponent(
        identifier = "fee-$index",
        kind = OrderDetailCostKind.FEE,
        feeName = "費用 $index",
        amount = "100",
        feeIndex = index,
    )

    /**
     * 建立一個固定項目
     *
     * @param kind 項目的種類，不是費用
     * @return 沒有名稱的項目
     */
    private fun makeComponent(kind: OrderDetailCostKind): OrderDetailCostComponent =
        OrderDetailCostComponent(identifier = kind.name, kind = kind, feeName = null, amount = "100", feeIndex = null)
}
