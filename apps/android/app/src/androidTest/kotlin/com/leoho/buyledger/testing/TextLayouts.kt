package com.leoho.buyledger.testing

import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.style.TextAlign

/** 寬度取整數造成的誤差 */
private const val ROUNDING_PIXELS = 1

/**
 * 文字有沒有被截斷：超過行數、高度放不下、結尾變成刪節號，或有一行比文字的範圍寬
 *
 * 不用 `hasVisualOverflow`：從畫面元素讀到的排版結果，寬度是可以使用的寬度，文字完整時也會回報超出
 */
internal val TextLayoutResult.isTruncated: Boolean
    get() = didOverflowHeight || (0..<lineCount).any { line ->
        isLineEllipsized(line) || getLineRight(line) - getLineLeft(line) > size.width + ROUNDING_PIXELS
    }

/** 每一行文字在元素裡實際佔用的範圍；元素比文字寬時，旁邊的空白不算在內 */
internal val TextLayoutResult.textBounds: Rect
    get() {
        // 每一行的位置以可以使用的寬度計算，置中與靠右時要換成元素裡的位置
        val extraWidth = multiParagraph.width - size.width
        val offset = when (layoutInput.style.textAlign) {
            TextAlign.Center -> extraWidth / 2
            TextAlign.End, TextAlign.Right -> extraWidth
            else -> 0f
        }
        val lines = 0..<lineCount
        val left = lines.minOf { getLineLeft(it) } - offset
        val right = lines.maxOf { getLineRight(it) } - offset
        return Rect(left, 0f, right, size.height.toFloat())
    }
