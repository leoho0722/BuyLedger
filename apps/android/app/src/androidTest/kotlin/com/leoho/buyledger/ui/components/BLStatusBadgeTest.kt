package com.leoho.buyledger.ui.components

import androidx.compose.foundation.layout.Column
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.ui.designsystem.ComponentRule
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKColorScheme
import kotlin.test.Test
import kotlin.test.assertEquals
import org.junit.Rule

/** 測試訂單狀態標記使用的色調 */
class BLStatusBadgeTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示標記的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    // spectra-scenario: interface-consistency / Purchased status reads as progress, not warning
    // spectra-scenario: interface-consistency / Statuses genuinely needing attention keep the warning color
    /** 驗證每種狀態的底色：進行中是品牌色，部分到貨是警告色，完成是成功色，取消是危險色，併單是中性色 */
    @Test
    fun badge_每種狀態_底色符合狀態的意義() {
        // Given
        lateinit var colors: LKColorScheme
        component.show {
            colors = LKTheme.colors
            Column {
                OrderStatus.entries.forEach { BLStatusBadge(it, Modifier.testTag(it.name)) }
            }
        }

        // When
        val backgrounds = OrderStatus.entries.associateWith { readBackground(it) }

        // Then
        assertEquals(
            mapOf(
                OrderStatus.QUOTING to colors.brandSubtle,
                OrderStatus.CONFIRMED to colors.brandSubtle,
                OrderStatus.PURCHASED to colors.brandSubtle,
                OrderStatus.SHIPPING to colors.brandSubtle,
                OrderStatus.PARTIALLY_ARRIVED to colors.warningSubtle,
                OrderStatus.ARRIVED to colors.brandSubtle,
                OrderStatus.DELIVERED to colors.successSubtle,
                OrderStatus.PICKED_UP to colors.successSubtle,
                OrderStatus.CANCELLED to colors.dangerSubtle,
                OrderStatus.MERGED to colors.bgSubtle,
            ),
            backgrounds,
        )
    }

    /**
     * 讀取一個狀態標記的底色，位置在圓點左邊的內距
     *
     * @param status 標記的狀態，也是它的 `testTag`
     * @return 底色
     */
    private fun readBackground(status: OrderStatus): Color {
        val pixels = composeRule.onNodeWithTag(status.name).captureToImage().toPixelMap()
        val x = with(composeRule.density) { BACKGROUND_INSET.roundToPx() }
        return pixels[x, pixels.height / 2]
    }

    /** 測試共用的數值 */
    private companion object {

        /** 取底色的位置與標記左緣的距離，比圓點前的內距小 */
        val BACKGROUND_INSET = 4.dp
    }
}
