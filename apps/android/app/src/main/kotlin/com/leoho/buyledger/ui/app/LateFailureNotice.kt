package com.leoho.buyledger.ui.app

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLNoticeDialog
import io.github.leoho0722.leokit.LKTheme

/**
 * 告知剛才離開的畫面有操作沒有完成；不寫名稱與金額，多次失敗也只顯示一則
 *
 * @param onDismiss 使用者看過了，包含返回鍵與點外側
 */
@Composable
fun LateFailureNotice(onDismiss: () -> Unit) {
    BLNoticeDialog(
        title = stringResource(R.string.common_general_label_action_not_finished),
        message = stringResource(R.string.common_general_message_left_screen_action_not_finished),
        onDismiss = onDismiss,
    )
}

/** 通知的預覽 */
@PreviewLightDark
@Composable
private fun LateFailureNoticePreview() {
    LKTheme { LateFailureNotice(onDismiss = {}) }
}
