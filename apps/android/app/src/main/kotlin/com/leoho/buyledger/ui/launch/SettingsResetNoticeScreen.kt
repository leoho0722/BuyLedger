package com.leoho.buyledger.ui.launch

import androidx.compose.foundation.background
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKButtonSize

/**
 * 偏好設定檔毀損之後，說明哪些設定恢復成預設值，以及怎麼再開啟 App 鎖定
 *
 * 說明可能到下次開啟 App 才出現，這時使用者可能已經再開啟鎖定，所以依目前的狀態決定要不要提到它
 *
 * @param isAppLockEnabled App 鎖定目前是否開啟
 * @param onAcknowledge 使用者看過了
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun SettingsResetNoticeScreen(
    isAppLockEnabled: Boolean,
    onAcknowledge: () -> Unit,
    modifier: Modifier = Modifier,
) {
    LaunchScreenColumn(modifier) {
        Text(
            text = stringResource(R.string.settings_reset_title),
            modifier = Modifier.semantics { heading() },
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.title1,
        )
        Text(
            text = stringResource(R.string.settings_reset_message),
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.body,
        )
        if (!isAppLockEnabled) {
            Text(
                text = stringResource(R.string.settings_reset_message_app_lock),
                color = LKTheme.colors.textPrimary,
                style = LKTheme.typography.body,
            )
        }
        LKButton(
            label = stringResource(R.string.settings_reset_action),
            onClick = onAcknowledge,
            size = LKButtonSize.Large,
            fullWidth = true,
        )
    }
}

/** 設定重設說明的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun SettingsResetNoticeScreenPreview() {
    LKTheme {
        SettingsResetNoticeScreen(
            isAppLockEnabled = false,
            onAcknowledge = {},
            modifier = Modifier.background(LKTheme.colors.bgCanvas),
        )
    }
}
