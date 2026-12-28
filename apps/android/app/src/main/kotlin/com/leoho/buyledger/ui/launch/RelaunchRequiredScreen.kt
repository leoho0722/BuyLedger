package com.leoho.buyledger.ui.launch

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKIcons

/**
 * 要關閉 App 再開啟才能繼續；Android 的啟動準備不會回報這個階段，仍要有對應的畫面
 *
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun RelaunchRequiredScreen(modifier: Modifier = Modifier) {
    Box(modifier.fillMaxSize().safeDrawingPadding(), contentAlignment = Alignment.Center) {
        LKEmptyState(
            title = stringResource(R.string.relaunch_title),
            message = stringResource(R.string.relaunch_message),
            icon = LKIcons.Info,
        )
    }
}

/** 重新開啟的預覽 */
@PreviewLightDark
@Composable
internal fun RelaunchRequiredScreenPreview() {
    LKTheme { RelaunchRequiredScreen(Modifier.background(LKTheme.colors.bgCanvas)) }
}
