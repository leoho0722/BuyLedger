package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.unit.DpRect
import androidx.compose.ui.unit.dp
import io.github.leoho0722.leokit.components.LKSegmentedControl
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試名稱與控制項並排或上下排列的條件 */
class LabelControlLayoutTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示版面的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證控制項在右側放得下時和名稱同一列 */
    @Test
    fun layout_控制項放得下_和名稱並排() {
        // Given／When
        show("收款狀態", listOf("待收款", "已收款"))

        // Then
        val label = boundsOf("收款狀態")
        val option = boundsOf("待收款")
        assertTrue(option.left >= label.right, "控制項沒有在名稱右側")
        assertTrue(option.top < label.bottom && option.bottom > label.top, "控制項沒有和名稱同一列")
    }

    /** 驗證控制項在右側會換行時改放到名稱下方，兩段的文字都維持一行 */
    @Test
    fun layout_控制項會換行_放到名稱下方() {
        // Given／When
        show("Payment Status", listOf("Pending Payment", "Received"))

        // Then
        val first = boundsOf("Pending Payment")
        val second = boundsOf("Received")
        assertTrue(first.top >= boundsOf("Payment Status").bottom, "控制項沒有在名稱下方")
        assertEquals(second.bottom - second.top, first.bottom - first.top, "較長的一段換行了")
    }

    /**
     * 顯示寬度和手機上的表單列相同的版面
     *
     * @param label 名稱
     * @param options 分段控制的選項
     */
    private fun show(label: String, options: List<String>) {
        component.show {
            LabelControlLayout(
                label = { Text(label) },
                control = { LKSegmentedControl(options, selectedIndex = 0, onSelect = {}, fullWidth = true) },
                modifier = Modifier.width(347.dp),
            )
        }
    }

    /**
     * 一段文字的位置
     *
     * @param text 完整的文字
     * @return 相對於畫面的範圍
     */
    private fun boundsOf(text: String): DpRect =
        composeRule.onNodeWithText(text, useUnmergedTree = true).getUnclippedBoundsInRoot()
}
