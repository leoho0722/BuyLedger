package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 背景的亮度低於這個數值時是深色主題 */
private const val DARK_LUMINANCE_LIMIT = 0.5f

/**
 * 圖表、分類圖示與主要卡片的顏色，數值和 iOS 的系統色相同；LeoKit 沒有這些顏色
 *
 * 顏色不可以是唯一的區別，旁邊一定要有文字
 *
 * @property accent 主要的強調色
 * @property green 綠色，獲利與收款
 * @property orange 橘色
 * @property yellow 黃色
 * @property purple 紫色
 * @property pink 粉紅色
 * @property teal 藍綠色
 * @property indigo 靛色
 * @property red 紅色
 * @property heroStart 主要卡片左上的顏色
 * @property heroEnd 主要卡片右下的顏色
 * @property heatmap 熱度圖由少到多的五級
 */
@Immutable
class LedgerPalette(
    val accent: Color,
    val green: Color,
    val orange: Color,
    val yellow: Color,
    val purple: Color,
    val pink: Color,
    val teal: Color,
    val indigo: Color,
    val red: Color,
    val heroStart: Color,
    val heroEnd: Color,
    val heatmap: List<Color>,
) {

    /** 主要卡片上的文字與圖示的顏色 */
    val onHero: Color = Color.White

    /** 淺色與深色主題的顏色 */
    companion object {

        /** 目前主題的顏色，依 `LKTheme` 的背景決定淺色或深色 */
        val current: LedgerPalette
            @Composable
            @ReadOnlyComposable
            get() = if (LKTheme.colors.bgCanvas.luminance() < DARK_LUMINANCE_LIMIT) dark else light

        /** 淺色主題的顏色 */
        internal val light = LedgerPalette(
            accent = Color(0, 136, 255),
            green = Color(52, 199, 89),
            orange = Color(255, 141, 40),
            yellow = Color(255, 204, 0),
            purple = Color(203, 48, 224),
            pink = Color(255, 45, 85),
            teal = Color(0, 195, 208),
            indigo = Color(97, 85, 245),
            red = Color(255, 56, 60),
            heroStart = Color(0xFF0066D6),
            heroEnd = Color(0xFF5856D6),
            heatmap = listOf(
                Color(0xFFDBECFF),
                Color(0xFFA2C9F5),
                Color(0xFF5897DB),
                Color(0xFF195EA8),
                Color(0xFF003670),
            ),
        )

        /** 深色主題的顏色 */
        internal val dark = LedgerPalette(
            accent = Color(0, 145, 255),
            green = Color(48, 209, 88),
            orange = Color(255, 146, 48),
            yellow = Color(255, 214, 0),
            purple = Color(219, 52, 242),
            pink = Color(255, 55, 95),
            teal = Color(0, 210, 224),
            indigo = Color(109, 124, 255),
            red = Color(255, 66, 69),
            heroStart = Color(0xFF0A5FC4),
            heroEnd = Color(0xFF5E5CE6),
            heatmap = listOf(
                Color(0xFF19232E),
                Color(0xFF1F354C),
                Color(0xFF214975),
                Color(0xFF185BA3),
                Color(0xFF116FD6),
            ),
        )
    }
}

/** 全部顏色的預覽 */
@PreviewLightDark
@Composable
private fun LedgerPalettePreview() {
    LKTheme {
        val palette = LedgerPalette.current
        val rows = listOf(
            listOf(palette.accent, palette.green, palette.orange, palette.yellow, palette.purple),
            listOf(palette.pink, palette.teal, palette.indigo, palette.red, palette.heroStart, palette.heroEnd),
            palette.heatmap,
        )
        Column(
            Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        ) {
            rows.forEach { colors ->
                Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
                    colors.forEach { Box(Modifier.size(LKSize.iconXl).background(it, LKShapes.xs)) }
                }
            }
        }
    }
}
