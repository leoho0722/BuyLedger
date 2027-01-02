package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 只占一行的金額；放不下時縮小，不會斷成兩行，縮到最小仍放不下時以刪節號結尾
 *
 * @param text 已經格式化的金額
 * @param modifier 套用在文字的 modifier
 * @param style 放得下時的樣式，要指定字級
 * @param color 文字的顏色
 * @param minScale 最多縮小到的比例，大於 0，不超過 1
 */
@Composable
fun BLAmountText(
    text: String,
    modifier: Modifier = Modifier,
    style: TextStyle,
    color: Color,
    minScale: Float = 0.5f,
) {
    Text(
        text = text,
        modifier = modifier,
        color = color,
        autoSize = TextAutoSize.StepBased(minFontSize = style.fontSize * minScale, maxFontSize = style.fontSize),
        overflow = TextOverflow.Ellipsis,
        softWrap = false,
        maxLines = 1,
        style = style,
    )
}

/** 放得下與放不下的預覽 */
@PreviewLightDark
@Composable
private fun BLAmountTextPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16).width(LKSpacing.spacing64)) {
            BLAmountText("NT$48", style = LKTheme.typography.title3, color = LKTheme.colors.textPrimary)
            BLAmountText("NT$1,482,000", style = LKTheme.typography.title3, color = LKTheme.colors.textPrimary)
        }
    }
}
