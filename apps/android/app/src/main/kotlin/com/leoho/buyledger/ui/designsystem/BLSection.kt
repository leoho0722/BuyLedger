package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Dp
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKRadius
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 區塊的標題，照原文顯示；標題可能是使用者輸入的名稱，所以不改大小寫
 *
 * @param title 標題
 * @param modifier 套用在整列的 modifier
 * @param detail 右側的補充，例如筆數；沒有時為 `null`
 */
@Composable
fun BLSectionHeader(
    title: String,
    modifier: Modifier = Modifier,
    detail: String? = null,
) {
    Row(
        modifier = modifier.padding(top = LKSpacing.spacing16, bottom = LKSpacing.spacing12),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
    ) {
        Text(
            text = title,
            modifier = Modifier.weight(1f).alignByBaseline().semantics { heading() },
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.label,
        )
        if (detail != null) {
            Text(
                text = detail,
                modifier = Modifier.alignByBaseline(),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.footnote,
            )
        }
    }
}

/**
 * 讓清單裡相連的列看起來是一張卡片：有卡片的底色，只有第一列與最後一列有圓角
 *
 * @param index 這一列的位置
 * @param lastIndex 最後一列的位置
 * @return 加上底色與圓角的 modifier
 */
@Composable
fun Modifier.cardRow(index: Int, lastIndex: Int): Modifier {
    val top = if (index == 0) LKRadius.radius14 else LKRadius.radius0
    val bottom = if (index == lastIndex) LKRadius.radius14 else LKRadius.radius0
    return clip(RoundedCornerShape(topStart = top, topEnd = top, bottomEnd = bottom, bottomStart = bottom))
        .background(LKTheme.colors.bgSurface)
}

/**
 * 相連的兩列之間的分隔線
 *
 * @param startIndent 起點的縮排，和列的文字對齊
 * @param modifier 套用在分隔線的 modifier
 */
@Composable
fun BLRowDivider(startIndent: Dp, modifier: Modifier = Modifier) {
    HorizontalDivider(
        modifier = modifier.padding(start = startIndent),
        thickness = LKSize.hairline,
        color = LKTheme.colors.borderSubtle,
    )
}

/** 標題與三列的預覽 */
@PreviewLightDark
@Composable
private fun BLSectionPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16)) {
            BLSectionHeader("全部客戶", detail = "3 位")
            repeat(3) { index ->
                Column(Modifier.cardRow(index, lastIndex = 2)) {
                    Text(
                        text = "第 ${index + 1} 列",
                        modifier = Modifier.fillMaxWidth().padding(LKSpacing.spacing16),
                        color = LKTheme.colors.textPrimary,
                        style = LKTheme.typography.body,
                    )
                    if (index < 2) BLRowDivider(startIndent = LKSpacing.spacing16)
                }
            }
        }
    }
}
