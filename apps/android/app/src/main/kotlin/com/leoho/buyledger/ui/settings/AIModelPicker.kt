package com.leoho.buyledger.ui.settings

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.AIMenuModel
import com.leoho.buyledger.shared.capabilities.AIMenuProvider
import com.leoho.buyledger.shared.capabilities.AIModelMenu
import com.leoho.buyledger.shared.capabilities.AISummaryProviderOption
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.presentation.settings.AIModelOptions
import com.leoho.buyledger.shared.presentation.settings.SettingsState
import com.leoho.buyledger.ui.designsystem.BLOptionPicker
import com.leoho.buyledger.ui.designsystem.BLTextPromptDialog
import com.leoho.buyledger.ui.designsystem.OptionAddition
import com.leoho.buyledger.ui.designsystem.OptionEmptyState
import com.leoho.buyledger.ui.designsystem.OptionSelection
import io.github.leoho0722.leokit.LKTheme

/**
 * 選擇 AI 摘要的模型；選項是後端提供的選單，開發版另外可以自行輸入名稱
 *
 * 選定時只呼叫 [onSelect]，由呼叫端的狀態關閉
 *
 * @param state 設定頁的狀態
 * @param onSelect 選定時接收模型代碼
 * @param onDismissRequest 使用者沒有選擇就關閉時呼叫
 */
@Composable
internal fun AIModelPicker(
    state: SettingsState,
    onSelect: (String) -> Unit,
    onDismissRequest: () -> Unit,
) {
    var customName by rememberSaveable { mutableStateOf<String?>(null) }
    BLOptionPicker(
        title = stringResource(R.string.settings_preference_label_select_ai_model),
        options = (state.aiModelOptions as? AIModelOptions.Available)?.models.orEmpty(),
        displayName = AIMenuModel::name,
        selection = OptionSelection.Single(state.aiModel) { onSelect(it.id) },
        emptyState = OptionEmptyState(
            title = stringResource(R.string.settings_preference_label_no_models),
            message = stringResource(
                if (state.allowsCustomAIModel) {
                    R.string.settings_preference_message_enter_custom_model
                } else {
                    R.string.settings_preference_message_ai_models_unavailable
                },
            ),
        ),
        onDismissRequest = onDismissRequest,
        addition = if (state.allowsCustomAIModel) {
            OptionAddition(stringResource(R.string.settings_preference_label_custom_model)) { customName = "" }
        } else {
            null
        },
    )
    customName?.let { name ->
        BLTextPromptDialog(
            title = stringResource(R.string.settings_preference_label_custom_ai_model),
            message = stringResource(R.string.settings_preference_message_enter_model_name),
            value = name,
            onValueChange = { customName = it },
            fieldLabel = stringResource(R.string.settings_preference_message_model_name_for),
            submitLabel = stringResource(R.string.orders_list_button_add),
            canSubmit = name.trimmedWhitespace().isNotEmpty(),
            isSaving = false,
            errorMessage = null,
            onSubmit = { onSelect(name.trimmedWhitespace()) },
            onCancel = { customName = null },
        )
    }
}

/** 預覽使用的選單 */
internal val previewAIModelMenu: AIModelMenu = AIModelMenu(
    listOf(
        AIMenuProvider(
            id = AISummaryProviderOption.ANTHROPIC.id,
            defaultModel = "claude-sonnet-5-6",
            models = listOf(
                AIMenuModel("claude-haiku-5-5", "Claude Haiku 5.5"),
                AIMenuModel("claude-sonnet-5-6", "Claude Sonnet 5.6"),
                AIMenuModel("claude-opus-5-6", "Claude Opus 5.6"),
            ),
        ),
    ),
)

/** 可以自行輸入的預覽 */
@PreviewLightDark
@Composable
private fun AIModelPickerPreview() {
    LKTheme {
        AIModelPicker(
            state = previewSettingsState(allowsCustomAIModel = true),
            onSelect = {},
            onDismissRequest = {},
        )
    }
}
