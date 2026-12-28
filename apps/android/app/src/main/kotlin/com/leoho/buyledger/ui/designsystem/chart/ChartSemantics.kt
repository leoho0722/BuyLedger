package com.leoho.buyledger.ui.designsystem.chart

import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.isTraversalGroup
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription

/**
 * 先朗讀整張圖的摘要，再逐項朗讀裡面的資料；資料要使用 [chartDatum]
 *
 * 合併子元素才會成為 TalkBack 的停留點；否則摘要會由外層沒有名稱的卡片朗讀，順序排到畫面的最後
 *
 * @receiver 套用在整張圖的 modifier
 * @param summary 朗讀的摘要
 * @return 加上摘要的 modifier
 */
internal fun Modifier.chartSummary(summary: String): Modifier = semantics(mergeDescendants = true) {
    isTraversalGroup = true
    contentDescription = summary
}

/**
 * 朗讀圖表的一項資料，不會併入 [chartSummary]；裡面顯示的文字不另外朗讀
 *
 * @receiver 決定朗讀位置的 modifier
 * @param label 朗讀的名稱
 * @param value 朗讀的數值
 * @return 加上名稱與數值的 modifier
 */
internal fun Modifier.chartDatum(label: String, value: String): Modifier = this
    .semantics(mergeDescendants = true) {
        contentDescription = label
        stateDescription = value
    }
    .clearAndSetSemantics {}
