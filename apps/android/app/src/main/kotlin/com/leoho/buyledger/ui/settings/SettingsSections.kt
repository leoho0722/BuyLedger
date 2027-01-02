package com.leoho.buyledger.ui.settings

import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.presentation.settings.AIKeySource
import com.leoho.buyledger.shared.presentation.settings.AIModelOptions
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import com.leoho.buyledger.shared.presentation.settings.SettingsState
import com.leoho.buyledger.ui.components.privacyPolicyOpener
import com.leoho.buyledger.ui.designsystem.BLActionRow
import com.leoho.buyledger.ui.designsystem.BLFormMessage
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLMenuRow
import com.leoho.buyledger.ui.designsystem.BLNavigationRow
import com.leoho.buyledger.ui.designsystem.BLNumberRow
import com.leoho.buyledger.ui.designsystem.BLToggleRow
import com.leoho.buyledger.ui.designsystem.BLValueRow
import com.leoho.buyledger.ui.format.UNAVAILABLE_TEXT
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currentLocale

/**
 * 介面語言
 *
 * @param language 目前的語言
 * @param onSelect 使用者選了另一個語言
 */
@Composable
internal fun LanguageSection(language: PreferredLanguage, onSelect: (PreferredLanguage) -> Unit) {
    val names = PreferredLanguage.entries.associateWith { stringResource(it.nameId) }
    BLFormSection(title = stringResource(R.string.orders_list_label_language)) {
        BLMenuRow(
            label = stringResource(R.string.orders_detail_label_app_language),
            options = PreferredLanguage.entries,
            selected = language,
            displayName = names::getValue,
            onSelect = onSelect,
        )
    }
}

/**
 * AI 商品明細總結的開關、模型，以及使用誰的金鑰；下方說明會傳出哪些內容、傳給誰
 *
 * @param state 設定頁的狀態；還在讀取使用誰的金鑰時顯示「—」
 * @param onIntent 送出畫面的意圖
 * @param onChooseModel 使用者要選擇另一個模型
 * @param onEditKey 使用者要輸入或清除自己的金鑰
 */
@Composable
internal fun AISummarySection(
    state: SettingsState,
    onIntent: (SettingsIntent) -> Unit,
    onChooseModel: () -> Unit,
    onEditKey: () -> Unit,
) {
    BLFormSection(
        title = stringResource(R.string.orders_general_label_ai_item_summary),
        footer = stringResource(
            R.string.settings_preference_message_tap_ai_summary,
            stringResource(R.string.ai_summary_provider_name),
        ),
    ) {
        BLToggleRow(
            label = stringResource(R.string.settings_preference_label_enable_ai_summary),
            isOn = state.preferences.isAISummaryEnabled,
            onChange = { onIntent(SettingsIntent.AISummaryToggled(it)) },
        )
        AIModelRow(state, onChooseModel)
        if (state.aiModelOptions == AIModelOptions.Unavailable) {
            BLFormMessage(
                text = stringResource(R.string.settings_preference_message_ai_models_unavailable),
                actionLabel = stringResource(R.string.common_action_button_retry),
                onAction = { onIntent(SettingsIntent.AIModelMenuRetryTapped) },
            )
        }
        BLNavigationRow(
            label = stringResource(R.string.settings_preference_label_ai_key),
            onClick = onEditKey,
            value = state.aiKeySource?.let { stringResource(it.labelId) } ?: UNAVAILABLE_TEXT,
        )
    }
}

/**
 * 目前使用的模型；有選單，或可以自行輸入時才能點選
 *
 * @param state 設定頁的狀態
 * @param onChoose 使用者要選擇另一個模型
 */
@Composable
private fun AIModelRow(state: SettingsState, onChoose: () -> Unit) {
    val label = stringResource(R.string.orders_general_label_model)
    val options = state.aiModelOptions
    when {
        options is AIModelOptions.Available || state.allowsCustomAIModel ->
            BLNavigationRow(label = label, onClick = onChoose, value = state.aiModel.name)

        else -> BLValueRow(label, state.aiModel.name, isLoading = options == AIModelOptions.Loading)
    }
}

/**
 * 新訂單的預設幣別
 *
 * @param currencyCode 目前的幣別代碼
 * @param onClick 使用者要選擇另一個幣別
 */
@Composable
internal fun DefaultCurrencySection(currencyCode: String, onClick: () -> Unit) {
    BLFormSection(title = stringResource(R.string.orders_edit_label_default_currency)) {
        BLNavigationRow(
            label = stringResource(R.string.orders_general_label_new_order_default),
            onClick = onClick,
            value = currencyName(currencyCode, currentLocale),
        )
    }
}

/**
 * 每月淨獲利的目標
 *
 * @param goalTwd 目前的目標，單位是新台幣
 * @param onChange 使用者輸入時呼叫
 */
@Composable
internal fun MonthlyGoalSection(goalTwd: String, onChange: (String) -> Unit) {
    BLFormSection(
        title = stringResource(R.string.settings_preference_label_monthly_net_profit_goal),
        footer = stringResource(R.string.settings_preference_message_dashboard_hero_progress),
    ) {
        BLNumberRow(stringResource(R.string.dashboard_overview_label_goal_amount), goalTwd, onChange)
    }
}

/**
 * App 鎖定的開關；通過驗證之後才會變成開啟
 *
 * @param biometryKind 裝置支援的生物辨識，決定名稱與說明
 * @param isEnabled 是否啟用
 * @param onChange 使用者切換時呼叫
 */
@Composable
internal fun AppLockSection(
    biometryKind: BiometryKind,
    isEnabled: Boolean,
    onChange: (Boolean) -> Unit,
) {
    BLFormSection(
        title = stringResource(R.string.settings_preference_label_app_lock),
        footer = stringResource(biometryKind.protectionDescriptionId),
    ) {
        BLToggleRow(stringResource(biometryKind.unlockTitleId), isEnabled, onChange)
    }
}

/**
 * 要不要收集使用情形、當機與執行速度的紀錄，以及隱私權政策的連結
 *
 * @param isAllowed 是否同意；還沒選擇時是不同意
 * @param onChange 使用者切換時呼叫
 */
@Composable
internal fun PrivacySection(isAllowed: Boolean, onChange: (Boolean) -> Unit) {
    val openLabel = stringResource(R.string.settings_accessibility_open_in_browser)
    BLFormSection(
        title = stringResource(R.string.settings_preference_label_privacy),
        footer = stringResource(R.string.settings_preference_message_share_usage_records),
    ) {
        BLToggleRow(stringResource(R.string.settings_preference_label_share_usage_records), isAllowed, onChange)
        BLActionRow(
            label = stringResource(R.string.settings_preference_label_privacy_policy),
            icon = BLIcons.OpenInNew,
            onClick = privacyPolicyOpener(),
            modifier = Modifier.semantics { onClick(openLabel, action = null) },
        )
    }
}

/**
 * 版本與作者
 *
 * @param appVersion App 版本與 build 號
 */
@Composable
internal fun AboutSection(appVersion: String) {
    BLFormSection(title = stringResource(R.string.settings_preference_label_about)) {
        BLValueRow(stringResource(R.string.settings_preference_label_version), appVersion)
        BLValueRow(
            label = stringResource(R.string.settings_preference_label_author),
            value = stringResource(R.string.settings_author_name),
        )
    }
}

/** 語言的名稱，不隨介面語言翻譯 */
@get:StringRes
private val PreferredLanguage.nameId: Int
    get() = when (this) {
        PreferredLanguage.TRADITIONAL_CHINESE -> R.string.settings_language_traditional_chinese
        PreferredLanguage.ENGLISH -> R.string.settings_language_english
    }

/** 目前使用誰的金鑰 */
@get:StringRes
private val AIKeySource.labelId: Int
    get() = when (this) {
        AIKeySource.OWN -> R.string.settings_preference_label_own_ai_key
        AIKeySource.PROVIDED -> R.string.settings_preference_label_provided_ai_key
    }

/** 開關與解鎖按鈕的文字，說明會用哪一種方式解鎖；裝置沒有生物辨識時不指名 */
@get:StringRes
internal val BiometryKind.unlockTitleId: Int
    get() = when (this) {
        BiometryKind.FINGERPRINT -> R.string.app_lock_unlock_fingerprint
        BiometryKind.FACE -> R.string.app_lock_unlock_face
        BiometryKind.UNAVAILABLE -> R.string.settings_preference_label_unlock
    }

/** 開啟後會發生什麼事，包含會用哪一種方式驗證 */
@get:StringRes
internal val BiometryKind.protectionDescriptionId: Int
    get() = when (this) {
        BiometryKind.FINGERPRINT -> R.string.settings_app_lock_footer_fingerprint
        BiometryKind.FACE -> R.string.settings_app_lock_footer_face
        BiometryKind.UNAVAILABLE -> R.string.settings_app_lock_footer_screen_lock
    }
