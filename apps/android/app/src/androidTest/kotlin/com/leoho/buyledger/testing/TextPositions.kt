package com.leoho.buyledger.testing

import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isHeading
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onNodeWithText
import kotlin.test.assertTrue

/** 位置取整數造成的誤差 */
private const val ROUNDING_PIXELS = 1f

/**
 * 確認一段文字整段都在標題以下，而且沒有超出捲動的範圍
 *
 * `assertIsDisplayed` 看不出文字被標題列蓋住，只露出一部分時也會通過
 *
 * @receiver 讀取畫面內容的規則
 * @param text 完整的文字，畫面上只能有一個
 * @param header 同一個視窗裡，標題或標題列的範圍 (像素)
 */
internal fun ComposeTestRule.assertFullyShownBelow(text: String, header: Rect) {
    val node = onNodeWithText(text, useUnmergedTree = true).fetchSemanticsNode()
    val shown = node.boundsInRoot
    assertTrue(
        shown.height >= node.size.height - ROUNDING_PIXELS,
        "「$text」的高度是 ${node.size.height}，只看得到 ${shown.height}",
    )
    assertTrue(
        shown.top >= header.bottom - ROUNDING_PIXELS,
        "「$text」從 ${shown.top} 開始，標題到 ${header.bottom} 才結束",
    )
}

/**
 * 字級放大時畫面標題列的範圍，包含上方的狀態列
 *
 * @receiver 讀取畫面內容的規則
 * @param title 標題列的標題
 * @return 在視窗裡的範圍 (像素)
 */
internal fun ComposeTestRule.titleBarBounds(title: String): Rect {
    val heading = onNode(hasText(title) and isHeading()).fetchSemanticsNode()
    // Material 的標題列把標題與按鈕設成一組朗讀順序，是標題外面最近的一組
    return generateSequence(heading.parent) { it.parent }
        .first { it.config.getOrNull(SemanticsProperties.IsTraversalGroup) == true }
        .boundsInRoot
}
