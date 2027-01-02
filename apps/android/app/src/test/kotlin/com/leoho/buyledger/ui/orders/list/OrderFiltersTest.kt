package com.leoho.buyledger.ui.orders.list

import androidx.compose.ui.unit.dp
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試篩選入口的文字與類別格的欄數 */
class OrderFiltersTest {

    /** 驗證有限制的條件依日期、類別與付款方式的順序連接，都沒有時才是「全部」 */
    @Test
    fun joinFilterConditions_各種條件的組合_順序固定而且略過沒有限制的() {
        // When
        val summaries = listOf(
            joinFilterConditions("本月", "美妝", "信用卡", placeholder = "全部"),
            joinFilterConditions(period = null, "2 項類別", "信用卡", placeholder = "全部"),
            joinFilterConditions("本月", categories = null, paymentMethod = null, placeholder = "全部"),
            joinFilterConditions(period = null, categories = null, paymentMethod = null, placeholder = "全部"),
        )

        // Then
        assertEquals(listOf("本月 · 美妝 · 信用卡", "2 項類別 · 信用卡", "本月", "全部"), summaries)
    }

    /** 驗證每個日期區間的名稱都不同 */
    @Test
    fun titleId_全部的日期區間_各有自己的名稱() {
        // When
        val titles = OrderListDatePeriod.entries.map { it.titleId }

        // Then
        assertEquals(titles.distinct(), titles)
    }

    /** 驗證欄數計入相鄰兩格的距離，剛好放得下時不少一欄，一格都放不下時仍有一欄 */
    @Test
    fun fittingColumnCount_各種寬度_放得下的最多格數() {
        // Given
        val widths = listOf(50.dp, 100.dp, 207.dp, 208.dp, 316.dp)

        // When
        val counts = widths.map { fittingColumnCount(it, cellWidth = 100.dp, spacing = 8.dp) }

        // Then
        assertEquals(listOf(1, 1, 1, 2, 3), counts)
    }
}
