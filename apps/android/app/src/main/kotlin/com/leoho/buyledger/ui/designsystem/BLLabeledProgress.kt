package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 名稱、數值與進度條，朗讀成一個元素；數值由文字朗讀，進度條不另外朗讀
 *
 * @param label 名稱
 * @param value 已經格式化的數值
 * @param progress 0 到 1 的進度
 * @param tint 進度條的顏色
 * @param modifier 套用在整個元件的 modifier
 */
@Composable
fun BLLabeledProgress(
    label: String,
    value: String,
    progress: Float,
    tint: Color,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        if (usesStackedLayout()) {
            ProgressTexts(label, value)
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
                ProgressTexts(label, value, Modifier.weight(1f).alignByBaseline(), Modifier.alignByBaseline())
            }
        }
        BLTintedProgress(progress, tint)
    }
}

/**
 * 名稱與數值，由外層決定左右或上下排列
 *
 * @param label 名稱
 * @param value 數值
 * @param labelModifier 套用在名稱的 modifier
 * @param valueModifier 套用在數值的 modifier
 */
@Composable
private fun ProgressTexts(
    label: String,
    value: String,
    labelModifier: Modifier = Modifier,
    valueModifier: Modifier = Modifier,
) {
    Text(label, labelModifier, color = LKTheme.colors.textSecondary, style = LKTheme.typography.footnote)
    Text(value, valueModifier, color = LKTheme.colors.textPrimary, style = LKTheme.typography.footnote)
}

/** 標準字級與兩倍字級的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLLabeledProgressPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        ) {
            BLLabeledProgress("收款進度", "3/8", progress = 0.375f, tint = LedgerPalette.current.accent)
            BLLabeledProgress("到貨進度", "8/8", progress = 1f, tint = LedgerPalette.current.green)
        }
    }
}
