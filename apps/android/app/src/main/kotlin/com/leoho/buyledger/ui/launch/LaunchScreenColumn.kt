package com.leoho.buyledger.ui.launch

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 啟動階段的說明畫面共用的排版：可以捲動、避開系統列，寬螢幕時限制內容的寬度
 *
 * @param modifier 外部傳入的 modifier
 * @param content 由上而下的內容
 */
@Composable
internal fun LaunchScreenColumn(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Box(
        modifier = modifier.fillMaxSize().verticalScroll(rememberScrollState()).safeDrawingPadding(),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier
                .widthIn(max = LKSize.contentMax)
                .fillMaxWidth()
                .padding(LKSpacing.spacing20),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing20),
            content = content,
        )
    }
}
