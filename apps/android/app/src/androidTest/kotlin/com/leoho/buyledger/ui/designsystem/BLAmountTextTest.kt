package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.width
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.testing.isTruncated
import io.github.leoho0722.leokit.LKTheme
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試金額放不下時先縮小，縮到最小仍放不下才以刪節號結尾 */
class BLAmountTextTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示金額的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證縮到最小仍放不下的金額以刪節號結尾，不會看起來像少了幾位數的金額 */
    @Test
    fun layout_縮到最小仍放不下_以刪節號結尾() {
        // When
        val layout = showAmount("NT$12,345,678,901,234,567,890")

        // Then
        assertEquals(1, layout.lineCount)
        assertTrue(layout.isLineEllipsized(0), "金額被切掉而沒有刪節號")
    }

    /** 驗證縮小之後放得下的金額完整顯示，沒有刪節號 */
    @Test
    fun layout_縮小後放得下_完整顯示() {
        // When
        val layout = showAmount("NT$1,234,567")

        // Then
        assertEquals(1, layout.lineCount)
        assertFalse(layout.isTruncated, "縮小後放得下的金額沒有完整顯示")
    }

    /**
     * 在固定的寬度顯示金額，並讀取排版結果；原本的字級都放不下
     *
     * @param amount 格式化的金額
     * @return 目前的排版結果
     */
    private fun showAmount(amount: String): TextLayoutResult {
        component.show {
            BLAmountText(
                text = amount,
                modifier = Modifier.width(120.dp),
                style = LKTheme.typography.title1,
                color = LKTheme.colors.textPrimary,
            )
        }
        val results = mutableListOf<TextLayoutResult>()
        composeRule
            .onNodeWithText(amount)
            .performSemanticsAction(SemanticsActions.GetTextLayoutResult) { read -> read(results) }
        return results.single()
    }
}
