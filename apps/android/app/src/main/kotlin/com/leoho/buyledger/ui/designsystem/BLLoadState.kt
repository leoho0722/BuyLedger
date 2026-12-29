package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Dp
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import kotlinx.coroutines.delay
import kotlin.time.Duration.Companion.seconds

/** 讀取超過這段時間才顯示轉圈，和 iOS 相同 */
private val spinnerDelay = 1.seconds

/**
 * 沒有清單時的內容，放在畫面中央；字級放大而放不下時可以捲動
 *
 * @param padding 避開標題列與系統列的距離
 * @param modifier 套用在整個範圍的 modifier
 * @param content 由上而下的內容
 */
@Composable
fun BLCenteredContent(
    padding: PaddingValues,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    Box(modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
        Column(
            modifier = Modifier.fillMaxWidth().verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally,
            content = content,
        )
    }
}

/**
 * 整個畫面讀取失敗的說明，通常放在 [BLCenteredContent]
 *
 * @param title 失敗的內容
 * @param message 使用者可以怎麼做
 * @param onRetry 重新讀取；不能重試時為 `null`，不顯示按鈕
 * @param modifier 套用在整個說明的 modifier
 */
@Composable
fun BLLoadFailure(
    title: String,
    message: String,
    onRetry: (() -> Unit)?,
    modifier: Modifier = Modifier,
) {
    LKEmptyState(
        title = title,
        modifier = modifier,
        message = message,
        icon = LKIcons.Alert,
        actions = onRetry?.let { { LKButton(stringResource(R.string.common_action_button_retry), onClick = it) } },
    )
}

/**
 * 讀取超過一秒才出現的轉圈，很快讀完時畫面不會閃動；一開始就佔有相同的空間
 *
 * @param modifier 套用在轉圈範圍的 modifier
 */
@Composable
fun BLDelayedSpinner(modifier: Modifier = Modifier) {
    var isVisible by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) {
        delay(spinnerDelay)
        isVisible = true
    }
    Box(modifier.size(LKSize.iconLg)) {
        if (isVisible) LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
    }
}

/**
 * 內容還沒讀到時佔位的區塊，不朗讀
 *
 * @param height 標準字級時的高度，會隨字級變高
 * @param modifier 套用在區塊的 modifier
 */
@Composable
fun BLSkeletonBlock(height: Dp, modifier: Modifier = Modifier) {
    Box(
        modifier
            .fillMaxWidth()
            .height(height * LocalDensity.current.fontScale)
            .background(LKTheme.colors.bgSubtle, LKShapes.lg),
    )
}

/** 讀取失敗的預覽 */
@PreviewLightDark
@Composable
private fun BLLoadFailurePreview() {
    LKTheme {
        BLCenteredContent(PaddingValues(LKSpacing.spacing16)) {
            BLLoadFailure(title = "無法載入訂單", message = "請再試一次", onRetry = {})
        }
    }
}

/** 骨架與轉圈的預覽；轉圈一秒後才出現 */
@PreviewLightDark
@Composable
private fun BLSkeletonBlockPreview() {
    LKTheme {
        Column(
            Modifier.padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            BLSkeletonBlock(height = LKSpacing.spacing64)
            BLSkeletonBlock(height = LKSpacing.spacing48)
            BLDelayedSpinner()
        }
    }
}
