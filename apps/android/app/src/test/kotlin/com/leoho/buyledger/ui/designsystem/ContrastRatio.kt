package com.leoho.buyledger.ui.designsystem

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance

/**
 * 兩個顏色的對比，依 WCAG 的公式
 *
 * @param first 一個不透明的顏色
 * @param second 另一個不透明的顏色
 * @return 1 到 21
 */
internal fun contrastRatio(first: Color, second: Color): Float {
    val lighter = maxOf(first.luminance(), second.luminance())
    val darker = minOf(first.luminance(), second.luminance())
    return (lighter + 0.05f) / (darker + 0.05f)
}
