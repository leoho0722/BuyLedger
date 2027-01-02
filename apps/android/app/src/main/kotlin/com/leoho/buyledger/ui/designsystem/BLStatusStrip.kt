package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** [BLStatusStrip] 的種類，決定圖示與顏色 */
enum class BLStatusStripKind {

    /** 正在處理，顯示轉圈 */
    LOADING,

    /** 出了問題，但內容照常顯示；出現時會朗讀 */
    WARNING,

    /** 已經完成 */
    SUCCESS,

    /** 一般的說明 */
    INFO,
}

/**
 * 放在內容上方的一列狀態
 *
 * @param kind 種類
 * @param message 目前的狀態
 * @param modifier 套用在整列的 modifier
 * @param onRetry 再試一次；不能重試時為 `null`，不顯示按鈕
 */
@Composable
fun BLStatusStrip(
    kind: BLStatusStripKind,
    message: String,
    modifier: Modifier = Modifier,
    onRetry: (() -> Unit)? = null,
) {
    val colors = LKTheme.colors
    val stripModifier = modifier
        .fillMaxWidth()
        .background(
            color = when (kind) {
                BLStatusStripKind.LOADING, BLStatusStripKind.INFO -> colors.bgSubtle
                BLStatusStripKind.WARNING -> colors.warningSubtle
                BLStatusStripKind.SUCCESS -> colors.successSubtle
            },
            shape = LKShapes.md,
        ).padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing12)
    if (onRetry != null && usesStackedLayout()) {
        Column(stripModifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
            StripMessage(kind, message)
            RetryButton(onRetry)
        }
    } else {
        Row(
            modifier = stripModifier,
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            StripMessage(kind, message, Modifier.weight(1f))
            if (onRetry != null) RetryButton(onRetry)
        }
    }
}

/**
 * 圖示與訊息；警告出現時朗讀
 *
 * @param kind 種類
 * @param message 目前的狀態
 * @param modifier 套用在圖示與訊息外層的 modifier
 */
@Composable
private fun StripMessage(
    kind: BLStatusStripKind,
    message: String,
    modifier: Modifier = Modifier,
) {
    val colors = LKTheme.colors
    val isWarning = kind == BLStatusStripKind.WARNING
    Row(
        modifier = modifier.semantics(mergeDescendants = true) {
            if (isWarning) liveRegion = LiveRegionMode.Polite
        },
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val color = when (kind) {
            BLStatusStripKind.LOADING, BLStatusStripKind.INFO -> colors.textSecondary
            BLStatusStripKind.WARNING -> colors.warningInk
            BLStatusStripKind.SUCCESS -> colors.successInk
        }
        when (kind) {
            // 訊息已經說明狀態，轉圈不另外朗讀
            BLStatusStripKind.LOADING -> LKSpinner(contentDescription = "", Modifier.clearAndSetSemantics {})

            BLStatusStripKind.WARNING -> StripIcon(BLIcons.WarningTriangle, color)

            BLStatusStripKind.SUCCESS -> StripIcon(BLIcons.CheckCircleFilled, color)

            BLStatusStripKind.INFO -> StripIcon(LKIcons.Info, color)
        }
        Text(message, color = color, style = LKTheme.typography.callout)
    }
}

/**
 * 訊息前面的圖示，只是裝飾
 *
 * @param icon 圖示
 * @param tint 顏色
 */
@Composable
private fun StripIcon(icon: ImageVector, tint: Color) {
    Icon(icon, contentDescription = null, Modifier.size(LKSize.iconMd), tint = tint)
}

/**
 * 重試的按鈕
 *
 * @param onClick 使用者點了按鈕
 */
@Composable
private fun RetryButton(onClick: () -> Unit) {
    BLPlainButton(stringResource(R.string.common_action_button_retry), onClick = onClick)
}

/** 每一種狀態的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun BLStatusStripPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            BLStatusStrip(BLStatusStripKind.LOADING, "正在更新匯率")
            BLStatusStrip(BLStatusStripKind.SUCCESS, "已連線，更新於 4/30 08:00")
            BLStatusStrip(BLStatusStripKind.INFO, "使用上次的匯率")
            BLStatusStrip(BLStatusStripKind.WARNING, "匯率更新失敗", onRetry = {})
        }
    }
}
