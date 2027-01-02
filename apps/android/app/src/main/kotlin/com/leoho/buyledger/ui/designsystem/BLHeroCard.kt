package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 最重要的數字使用的卡片，漸層底色由左上到右下
 *
 * 裡面的文字與圖示預設是白色，不可以指定 LeoKit 的文字色；要指定時使用 [LedgerPalette.onHero]
 *
 * @param modifier 套用在卡片的 modifier
 * @param content 由上而下的內容
 */
@Composable
fun BLHeroCard(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    val palette = LedgerPalette.current
    CompositionLocalProvider(LocalContentColor provides palette.onHero) {
        Column(
            modifier = modifier
                .fillMaxWidth()
                .background(Brush.linearGradient(listOf(palette.heroStart, palette.heroEnd)), LKShapes.lg)
                .padding(LKSpacing.spacing20),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            content = content,
        )
    }
}

/** 本月獲利的預覽 */
@PreviewLightDark
@Composable
private fun BLHeroCardPreview() {
    LKTheme {
        BLHeroCard(Modifier.padding(LKSpacing.spacing16)) {
            Text("本月獲利", style = LKTheme.typography.subhead)
            Text("NT$48,200", style = LKTheme.typography.display)
        }
    }
}
