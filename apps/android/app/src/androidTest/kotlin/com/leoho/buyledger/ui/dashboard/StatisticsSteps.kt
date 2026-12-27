package com.leoho.buyledger.ui.dashboard

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.unit.Dp

/*
 * 總覽與分析的測試共用的步驟；兩個畫面的內容都在可以捲動的欄裡，還沒捲到的部分也找得到
 */

/**
 * 以狀態朗讀數值的卡片或列，例如 KPI 與排行
 *
 * @receiver 讀取畫面內容的規則
 * @param label 名稱
 * @return 唯一的元素
 */
internal fun ComposeTestRule.valueNode(label: String): SemanticsNodeInteraction =
    onNode(hasText(label) and SemanticsMatcher.keyIsDefined(SemanticsProperties.StateDescription))

/**
 * 卡片或列朗讀的數值
 *
 * @receiver 讀取畫面內容的規則
 * @param label 名稱
 * @return 已經格式化的數值
 */
internal fun ComposeTestRule.valueOf(label: String): String =
    valueNode(label).fetchSemanticsNode().config[SemanticsProperties.StateDescription]

/**
 * 一段文字上緣的位置，用來確認上下的順序；捲到畫面外的部分也計入
 *
 * @receiver 讀取畫面內容的規則
 * @param text 完整的文字，畫面上只能有一個
 * @return 離視窗上緣的距離
 */
internal fun ComposeTestRule.topOf(text: String): Dp =
    onNodeWithText(text, useUnmergedTree = true).getUnclippedBoundsInRoot().top

/**
 * 交給 TalkBack 的全部說明，插圖與圖示有說明時會出現在這裡
 *
 * @receiver 讀取畫面內容的規則
 * @return 由上而下的說明
 */
internal fun ComposeTestRule.spokenDescriptions(): List<String> =
    onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.ContentDescription))
        .fetchSemanticsNodes()
        .sortedBy { it.positionInRoot.y }
        .flatMap { it.config[SemanticsProperties.ContentDescription] }
