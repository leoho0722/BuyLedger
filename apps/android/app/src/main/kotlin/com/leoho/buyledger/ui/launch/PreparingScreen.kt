package com.leoho.buyledger.ui.launch

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 正在更新資料，請使用者讓 App 保持開啟
 *
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun PreparingScreen(modifier: Modifier = Modifier) {
    Column(
        modifier = modifier
            .fillMaxSize()
            .safeDrawingPadding()
            .padding(LKSpacing.spacing24)
            .semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite },
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
        Text(
            text = stringResource(R.string.launch_preparing_label_title),
            color = LKTheme.colors.textPrimary,
            textAlign = TextAlign.Center,
            style = LKTheme.typography.title3,
        )
        Text(
            text = stringResource(R.string.launch_preparing_message_keep_open),
            color = LKTheme.colors.textSecondary,
            textAlign = TextAlign.Center,
            style = LKTheme.typography.callout,
        )
    }
}

/** 準備中的預覽 */
@PreviewLightDark
@Composable
internal fun PreparingScreenPreview() {
    LKTheme { PreparingScreen(Modifier.background(LKTheme.colors.bgCanvas)) }
}
