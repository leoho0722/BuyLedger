package com.leoho.buyledger.ui.quote

import com.leoho.buyledger.shared.presentation.quote.QuoteCostKind
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試成本明細的長條顏色 */
class QuoteBreakdownCardTest {

    /** 測試使用的顏色 */
    private val palette = LedgerPalette.light

    /** 驗證商品與三種運費各用固定的顏色 */
    @Test
    fun costColor_商品與運費_各用固定的顏色() {
        // Given
        val kinds = listOf(
            QuoteCostKind.ItemCost,
            QuoteCostKind.DomesticShipping,
            QuoteCostKind.InternationalShipping,
            QuoteCostKind.ForeignDomesticShipping,
        )

        // When
        val colors = kinds.map { costColor(it, feeKinds = emptyList(), palette) }

        // Then
        assertEquals(listOf(palette.accent, palette.indigo, palette.purple, palette.teal), colors)
    }

    /** 驗證費用依序輪流使用三種顏色，第四筆回到第一種 */
    @Test
    fun costColor_四筆費用_輪流使用三種顏色() {
        // Given
        val fees = listOf("手續費", "平台費", "包材費", "其他").map(QuoteCostKind::Fee)

        // When
        val colors = fees.map { costColor(it, fees, palette) }

        // Then
        assertEquals(listOf(palette.orange, palette.pink, palette.yellow, palette.orange), colors)
    }
}
