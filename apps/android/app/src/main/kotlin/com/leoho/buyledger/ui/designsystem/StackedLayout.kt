package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.platform.LocalDensity

/** 左右並排的內容改成上下排列的字級倍率，對應 iOS 的輔助使用字級 */
private const val STACKED_FONT_SCALE = 1.5f

/**
 * 使用者是否把字級放大到左右並排會放不下
 *
 * @return 字級 1.5 倍以上時為 `true`
 */
@Composable
@ReadOnlyComposable
fun usesStackedLayout(): Boolean = LocalDensity.current.fontScale >= STACKED_FONT_SCALE
