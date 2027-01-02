package com.leoho.buyledger.ui.settings

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.presentation.settings.AIKeyEditor
import com.leoho.buyledger.shared.presentation.settings.AIKeyFailure
import com.leoho.buyledger.shared.presentation.settings.AIKeyOperation
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import com.leoho.buyledger.ui.designsystem.BLActionRow
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLFormProblem
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLSheet
import com.leoho.buyledger.ui.designsystem.BLSheetAction
import com.leoho.buyledger.ui.designsystem.BLTextField
import com.leoho.buyledger.ui.designsystem.formRowPadding
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * sheet 顯示的內容
 *
 * @property editor 輸入畫面的狀態
 * @property hasOwnKey 是否存過自己的金鑰
 */
private data class AIKeySheetContent(val editor: AIKeyEditor, val hasOwnKey: Boolean)

/**
 * 輸入、儲存與清除自填 AI 摘要金鑰的 sheet，以及清除前的確認
 *
 * @param editor sheet 的狀態；不顯示時為 `null`，會播完關閉動畫
 * @param hasOwnKey 是否存過自己的金鑰，有才能清除
 * @param input 輸入中的金鑰，關閉後清空
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun AIKeySheet(
    editor: AIKeyEditor?,
    hasOwnKey: Boolean,
    input: AIKeyInputModel,
    onIntent: (SettingsIntent) -> Unit,
) {
    val isClosed = editor == null
    LaunchedEffect(isClosed) { if (isClosed) input.text = "" }
    val isWriting = editor?.isWriting == true
    val canSave = editor != null && !isWriting && input.text.trimmedWhitespace().isNotEmpty()
    val save = { onIntent(SettingsIntent.AIKeySaveTapped(SecretText(input.text))) }
    val title = stringResource(R.string.settings_preference_label_ai_key)
    val saveLabel = stringResource(R.string.settings_preference_label_save_ai_key)
    BLSheet(
        // 是否存過金鑰也放進來，關閉動畫期間才會維持最後的內容
        item = editor?.let { AIKeySheetContent(it, hasOwnKey) },
        title = { title },
        closeLabel = stringResource(R.string.common_action_cancel),
        onDismissRequest = { if (!isWriting) onIntent(SettingsIntent.AIKeyEditorDismissed) },
        // 有輸入時不能下滑關閉，避免誤觸後要重新貼上
        isDismissBlocked = isWriting || input.text.isNotEmpty(),
        isCloseEnabled = !isWriting,
        confirm = { BLSheetAction(label = saveLabel, isEnabled = canSave, onClick = save) },
    ) { (shownEditor, showsClear) ->
        AIKeyForm(
            text = input.text,
            isEnabled = !shownEditor.isWriting,
            hasOwnKey = showsClear,
            failure = shownEditor.failure,
            onTextChange = { input.text = it },
            onDone = { if (canSave) save() },
            onClear = { onIntent(SettingsIntent.AIKeyClearTapped) },
        )
    }
    if (editor?.isConfirmingClear == true) {
        BLConfirmDialog(
            title = stringResource(R.string.settings_preference_label_clear_ai_key_confirmation),
            message = stringResource(R.string.settings_ai_key_clear_message),
            actions = listOf(
                BLDialogAction(
                    label = stringResource(R.string.settings_preference_label_clear_ai_key),
                    isDestructive = true,
                    onClick = { onIntent(SettingsIntent.AIKeyClearConfirmed) },
                ),
            ),
            cancelLabel = stringResource(R.string.common_action_cancel),
            onCancel = { onIntent(SettingsIntent.AIKeyClearCancelled) },
        )
    }
}

/**
 * 輸入欄、存放位置的說明、沒有完成的原因與清除
 *
 * @param text 輸入中的金鑰，以圓點顯示
 * @param isEnabled 是否可以輸入與清除，寫入中不行
 * @param hasOwnKey 是否存過自己的金鑰
 * @param failure 最近一次沒有完成的寫入；沒有時為 `null`
 * @param onTextChange 使用者改了輸入
 * @param onDone 使用者按了鍵盤的「完成」
 * @param onClear 使用者要清除自己的金鑰
 */
@Composable
private fun AIKeyForm(
    text: String,
    isEnabled: Boolean,
    hasOwnKey: Boolean,
    failure: AIKeyFailure?,
    onTextChange: (String) -> Unit,
    onDone: () -> Unit,
    onClear: () -> Unit,
) {
    val providerName = stringResource(R.string.ai_summary_provider_name)
    BLFormSection(footer = stringResource(R.string.settings_ai_key_storage, providerName)) {
        BLTextField(
            value = text,
            onValueChange = onTextChange,
            label = stringResource(R.string.settings_preference_label_provider_api_key, providerName),
            modifier = Modifier.formRowPadding(),
            placeholder = stringResource(R.string.settings_preference_message_paste_ai_key),
            isSecret = true,
            enabled = isEnabled,
            onDone = onDone,
        )
    }
    BLFormProblem(message = failure?.let { stringResource(it.messageId) })
    if (hasOwnKey) {
        BLFormSection(footer = stringResource(R.string.settings_preference_message_own_ai_key_in_use)) {
            BLActionRow(
                label = stringResource(R.string.settings_preference_label_clear_ai_key),
                icon = BLIcons.Trash,
                onClick = onClear,
                enabled = isEnabled,
                isDestructive = true,
            )
        }
    }
}

/** 沒有完成的動作與原因 */
@get:StringRes
private val AIKeyFailure.messageId: Int
    get() = when (operation) {
        AIKeyOperation.SAVE -> when (reason) {
            CredentialStorageFailure.UNAVAILABLE -> R.string.settings_ai_key_save_unavailable
            CredentialStorageFailure.FAILED -> R.string.settings_preference_message_ai_key_save_failed
        }

        AIKeyOperation.CLEAR -> when (reason) {
            CredentialStorageFailure.UNAVAILABLE -> R.string.settings_ai_key_clear_unavailable
            CredentialStorageFailure.FAILED -> R.string.settings_preference_message_ai_key_clear_failed
        }
    }

/** 存過自己的金鑰，而且清除失敗的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f, heightDp = 1400)
@Composable
internal fun AIKeyFormPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            AIKeyForm(
                text = "",
                isEnabled = true,
                hasOwnKey = true,
                failure = AIKeyFailure(AIKeyOperation.CLEAR, CredentialStorageFailure.FAILED),
                onTextChange = {},
                onDone = {},
                onClear = {},
            )
        }
    }
}
