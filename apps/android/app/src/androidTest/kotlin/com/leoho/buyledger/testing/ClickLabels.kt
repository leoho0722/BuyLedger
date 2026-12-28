package com.leoho.buyledger.testing

import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher

/**
 * 朗讀時說明點擊結果的文字
 *
 * @param label 預期的文字
 * @return 比對這段文字的條件
 */
internal fun hasClickLabel(label: String): SemanticsMatcher =
    SemanticsMatcher("點擊的說明是「$label」") { node -> node.config.getOrNull(SemanticsActions.OnClick)?.label == label }
