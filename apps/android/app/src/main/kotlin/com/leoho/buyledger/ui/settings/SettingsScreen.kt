package com.leoho.buyledger.ui.settings

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.AiModelMenu
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.presentation.settings.AiKeySource
import com.leoho.buyledger.shared.presentation.settings.SettingsAlert
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import com.leoho.buyledger.shared.presentation.settings.SettingsState
import com.leoho.buyledger.ui.components.CurrencyPicker
import com.leoho.buyledger.ui.designsystem.BLNoticeDialog
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 語言、AI 摘要、預設幣別、月目標、App 鎖定、隱私權與關於
 *
 * @param state 要顯示的狀態
 * @param keyInput 輸入中的自填金鑰
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun SettingsScreen(
    state: SettingsState,
    keyInput: AiKeyInputModel,
    onIntent: (SettingsIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    var isChoosingCurrency by rememberSaveable { mutableStateOf(false) }
    var isChoosingModel by rememberSaveable { mutableStateOf(false) }
    val focusManager = LocalFocusManager.current
    val preferences = state.preferences
    BLScreen(
        title = stringResource(R.string.orders_edit_title_settings),
        modifier = modifier,
        leading = BLScreenLeading.Back(onBack),
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(padding)
                .wrapContentWidth(Alignment.CenterHorizontally)
                .widthIn(max = LKSize.contentMax)
                .fillMaxWidth()
                .padding(start = LKSpacing.spacing16, end = LKSpacing.spacing16, bottom = LKSpacing.spacing16),
        ) {
            LanguageSection(preferences.language, onSelect = { onIntent(SettingsIntent.LanguageSelected(it)) })
            AiSummarySection(
                state = state,
                onIntent = onIntent,
                onChooseModel = {
                    focusManager.clearFocus()
                    isChoosingModel = true
                },
                onEditKey = {
                    focusManager.clearFocus()
                    onIntent(SettingsIntent.AiKeyEditorOpened)
                },
            )
            DefaultCurrencySection(
                currencyCode = preferences.defaultCurrencyCode,
                onClick = {
                    focusManager.clearFocus()
                    isChoosingCurrency = true
                },
            )
            MonthlyGoalSection(
                goalTwd = preferences.monthlyProfitGoalTwd,
                onChange = { onIntent(SettingsIntent.MonthlyGoalChanged(it)) },
            )
            AppLockSection(
                biometryKind = state.biometryKind,
                isEnabled = preferences.isBiometricUnlockEnabled,
                onChange = { onIntent(SettingsIntent.AppLockToggled(it)) },
            )
            PrivacySection(
                isAllowed = preferences.telemetryConsent == TelemetryConsent.GRANTED,
                onChange = { onIntent(SettingsIntent.TelemetryToggled(it)) },
            )
            AboutSection(state.appVersion)
        }
    }
    if (isChoosingCurrency) {
        CurrencyPicker(
            title = stringResource(R.string.settings_preference_label_select_default_currency),
            currencyCodes = state.availableCurrencyCodes,
            selectedCode = preferences.defaultCurrencyCode,
            onSelect = {
                isChoosingCurrency = false
                onIntent(SettingsIntent.DefaultCurrencySelected(it))
            },
            onDismissRequest = { isChoosingCurrency = false },
        )
    }
    if (isChoosingModel) {
        AiModelPicker(
            state = state,
            onSelect = {
                isChoosingModel = false
                onIntent(SettingsIntent.AiSummaryModelSelected(it))
            },
            onDismissRequest = { isChoosingModel = false },
        )
    }
    AiKeySheet(
        editor = state.aiKeyEditor,
        hasOwnKey = state.canClearAiKey,
        input = keyInput,
        onIntent = onIntent,
    )
    state.alert?.let { AppLockAlert(it, onDismiss = { onIntent(SettingsIntent.AlertDismissed) }) }
}

/**
 * 說明為什麼沒有啟用 App 鎖定
 *
 * @param alert 原因
 * @param onDismiss 使用者關閉說明
 */
@Composable
private fun AppLockAlert(alert: SettingsAlert, onDismiss: () -> Unit) {
    val messageId = when (alert) {
        SettingsAlert.AUTHENTICATION_FAILED -> R.string.settings_preference_message_authentication_failed_cancelled
        SettingsAlert.DEVICE_UNSUPPORTED -> R.string.settings_app_lock_message_no_screen_lock
    }
    BLNoticeDialog(
        title = stringResource(R.string.settings_preference_label_unable_enable_app),
        message = stringResource(messageId),
        onDismiss = onDismiss,
        dismissLabel = stringResource(R.string.common_action_label_close),
    )
}

/** 預設值的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun SettingsScreenPreview() {
    LKTheme {
        SettingsScreen(
            state = previewSettingsState(),
            keyInput = remember { AiKeyInputModel() },
            onIntent = {},
            onBack = {},
        )
    }
}

/** 沒有通過驗證的預覽 */
@PreviewLightDark
@Composable
private fun SettingsScreenAlertPreview() {
    LKTheme {
        SettingsScreen(
            state = previewSettingsState(alert = SettingsAlert.AUTHENTICATION_FAILED),
            keyInput = remember { AiKeyInputModel() },
            onIntent = {},
            onBack = {},
        )
    }
}

/** 從未取得模型選單的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun SettingsScreenModelsUnavailablePreview() {
    LKTheme {
        SettingsScreen(
            state = previewSettingsState(menu = null),
            keyInput = remember { AiKeyInputModel() },
            onIntent = {},
            onBack = {},
        )
    }
}

/**
 * 建立預覽用的狀態
 *
 * @param menu 模型選單；從未取得時為 `null`
 * @param alert 要顯示的說明；沒有時為 `null`
 * @param allowsCustomAiModel 是否可以自行輸入模型
 * @param aiKeySource 目前使用誰的金鑰；還沒讀完時為 `null`
 * @return 支援指紋的裝置使用預設偏好時的狀態
 */
internal fun previewSettingsState(
    menu: AiModelMenu? = previewAiModelMenu,
    alert: SettingsAlert? = null,
    allowsCustomAiModel: Boolean = false,
    aiKeySource: AiKeySource? = AiKeySource.PROVIDED,
): SettingsState = SettingsState(
    preferences = Preferences.defaults,
    availableCurrencyCodes = listOf(Preferences.defaults.defaultCurrencyCode),
    biometryKind = BiometryKind.FINGERPRINT,
    alert = alert,
    appVersion = "3.0.0 (1)",
    showsMigrationStatusEntry = false,
    aiModelMenu = menu,
    isAiModelMenuLoading = false,
    allowsCustomAiModel = allowsCustomAiModel,
    aiKeySource = aiKeySource,
    aiKeyEditor = null,
)
