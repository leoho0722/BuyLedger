package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 可以指定顏色的進度條，只是裝飾；數值由旁邊的文字說明
 *
 * @param value 0 到 1 的進度，超出時顯示成最接近的值
 * @param tint 已完成部分的顏色
 * @param modifier 套用在進度條的 modifier
 * @param track 底色
 */
@Composable
fun BLTintedProgress(
    value: Float,
    tint: Color,
    modifier: Modifier = Modifier,
    track: Color = LKTheme.colors.bgInset,
) {
    Box(
        modifier
            .fillMaxWidth()
            .height(LKSize.trackH)
            .clip(LKShapes.pill)
            .background(track),
    ) {
        Box(Modifier.fillMaxWidth(progressFraction(value)).fillMaxHeight().background(tint, LKShapes.pill))
    }
}

/**
 * 進度條已完成的比例
 *
 * @param value 進度，可能超出範圍或不是數字
 * @return 0 到 1；不是數字時是 0
 */
internal fun progressFraction(value: Float): Float = if (value.isNaN()) 0f else value.coerceIn(0f, 1f)

/** 不同進度的預覽 */
@PreviewLightDark
@Composable
private fun BLTintedProgressPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            BLTintedProgress(value = 0f, tint = LedgerPalette.current.accent)
            BLTintedProgress(value = 0.4f, tint = LedgerPalette.current.orange)
            BLTintedProgress(value = 1f, tint = LedgerPalette.current.green)
        }
    }
}
