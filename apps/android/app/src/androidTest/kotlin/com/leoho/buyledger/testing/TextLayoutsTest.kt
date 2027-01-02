package com.leoho.buyledger.testing

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.ui.designsystem.ComponentRule
import org.junit.Rule
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

/** 測試分辨文字有沒有被截斷，以及讀取文字位置的方式 */
class TextLayoutsTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示文字的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證完整與換行的文字不算截斷，變成刪節號、超過行數與超出範圍的都算 */
    @Test
    fun isTruncated_各種放不下的方式_只有完整顯示的不算截斷() {
        // Given
        val narrow = Modifier.width(60.dp)
        component.show(fontScale = 2f) {
            Column {
                Text(TEXT, Modifier.testTag("完整"))
                Text(TEXT, narrow.testTag("換行"))
                Text(TEXT, narrow.testTag("刪節號"), overflow = TextOverflow.Ellipsis, maxLines = 1)
                Text(TEXT, narrow.testTag("超過行數"), maxLines = 1)
                Text(TEXT, narrow.testTag("超出範圍"), overflow = TextOverflow.Visible, softWrap = false)
            }
        }

        // When
        val truncated = listOf("完整", "換行", "刪節號", "超過行數", "超出範圍").filter { readLayout(it).isTruncated }

        // Then
        assertEquals(listOf("刪節號", "超過行數", "超出範圍"), truncated)
    }

    /** 驗證文字的範圍以元素裡的位置計算，靠左、置中與靠右都一樣；元素比文字寬時不含旁邊的空白 */
    @Test
    fun textBounds_各種對齊方式_是文字在元素裡的位置() {
        // Given
        val aligns = listOf(TextAlign.Start, TextAlign.Center, TextAlign.End)
        component.show {
            Column {
                aligns.forEach { align ->
                    Text(TEXT, Modifier.testTag("剛好 $align"), textAlign = align)
                    Text(TEXT, Modifier.width(300.dp).testTag("較寬 $align"), textAlign = align)
                }
            }
        }

        // When
        val exact = aligns.map { readBounds("剛好 $it") }
        val wide = aligns.map { readBounds("較寬 $it") }

        // Then
        val textWidth = exact.first().width
        val extraWidth = composeRule
            .onNodeWithTag("較寬 ${TextAlign.Start}")
            .fetchSemanticsNode()
            .size.width - textWidth
        assertPositions(listOf(0f, 0f, 0f), exact)
        assertPositions(listOf(0f, extraWidth / 2, extraWidth), wide)
    }

    /** 驗證外層比文字窄時，不論對齊方式都看得出文字超出外層 */
    @Test
    fun assertNotTruncated_被外層裁切_不通過() {
        // Given
        val aligns = listOf(TextAlign.Start, TextAlign.Center, TextAlign.End)
        val screen = component.show {
            Column {
                aligns.forEach { align ->
                    Box(Modifier.width(60.dp).clipToBounds()) {
                        Text("$TEXT $align", Modifier.wrapContentWidth(unbounded = true), textAlign = align)
                    }
                }
                Text(TEXT, textAlign = TextAlign.Center)
            }
        }

        // When／Then
        screen.assertNotTruncated(TEXT)
        aligns.forEach { align ->
            assertFailsWith<AssertionError>("$align") { screen.assertNotTruncated("$TEXT $align") }
        }
    }

    /**
     * 確認每段文字左緣的位置，誤差在一個像素以內
     *
     * @param expected 每段文字左緣離元素左緣的距離
     * @param bounds 每段文字的範圍
     */
    private fun assertPositions(expected: List<Float>, bounds: List<Rect>) {
        val isMatching = expected.zip(bounds).all { (left, actual) -> abs(left - actual.left) <= 1f }
        assertTrue(isMatching, "預期 $expected，實際 $bounds")
    }

    /**
     * 讀取一段文字在元素裡的範圍
     *
     * @param tag 文字的測試標籤
     * @return 文字佔用的範圍
     */
    private fun readBounds(tag: String): Rect = readLayout(tag).textBounds

    /**
     * 讀取一段文字的排版結果
     *
     * @param tag 文字的測試標籤
     * @return 目前的排版結果
     */
    private fun readLayout(tag: String): TextLayoutResult {
        val results = mutableListOf<TextLayoutResult>()
        composeRule
            .onNodeWithTag(tag)
            .performSemanticsAction(SemanticsActions.GetTextLayoutResult) { read -> read(results) }
        return results.single()
    }

    /** 測試共用的文字 */
    private companion object {

        /** 寬度放不下一行，斷行後可以完整顯示 */
        const val TEXT = "JPY TWD USD"
    }
}
