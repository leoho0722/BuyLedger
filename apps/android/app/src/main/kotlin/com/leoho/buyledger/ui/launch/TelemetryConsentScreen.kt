package com.leoho.buyledger.ui.launch

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.offset
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.components.privacyPolicyOpener
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKButtonSize
import io.github.leoho0722.leokit.components.LKButtonVariant
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 還沒選擇要不要收集紀錄時，在一般介面之前顯示的同意頁
 *
 * @param onChoose 使用者選好了，同意時為 `true`
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun TelemetryConsentScreen(onChoose: (isAllowed: Boolean) -> Unit, modifier: Modifier = Modifier) {
    val openLabel = stringResource(R.string.settings_accessibility_open_in_browser)
    LaunchScreenColumn(modifier) {
        Text(
            text = stringResource(R.string.launch_onboarding_label_title),
            modifier = Modifier.semantics { heading() },
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.title1,
        )
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            listOf(
                R.string.launch_onboarding_message_purpose,
                R.string.launch_onboarding_message_not_included,
                R.string.launch_onboarding_message_optional,
            ).forEach { Text(stringResource(it), color = LKTheme.colors.textPrimary, style = LKTheme.typography.body) }
            BLPlainButton(
                label = stringResource(R.string.settings_preference_label_privacy_policy),
                onClick = privacyPolicyOpener(),
                // 抵銷按鈕左右的留白，文字才會和上面的說明對齊
                modifier = Modifier
                    .offset(x = -LKSpacing.spacing8)
                    .semantics { onClick(openLabel, action = null) },
            )
        }
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            // 兩個選擇的大小與樣式相同，不引導使用者選哪一個
            listOf(
                R.string.launch_onboarding_button_allow to true,
                R.string.launch_onboarding_button_decline to false,
            ).forEach { (labelId, isAllowed) ->
                LKButton(
                    label = stringResource(labelId),
                    onClick = { onChoose(isAllowed) },
                    variant = LKButtonVariant.Secondary,
                    size = LKButtonSize.Large,
                    fullWidth = true,
                )
            }
        }
    }
}

/** 同意頁的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun TelemetryConsentScreenPreview() {
    LKTheme { TelemetryConsentScreen(onChoose = {}, Modifier.background(LKTheme.colors.bgCanvas)) }
}
