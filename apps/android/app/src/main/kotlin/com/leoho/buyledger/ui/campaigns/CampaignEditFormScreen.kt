package com.leoho.buyledger.ui.campaigns

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDraft
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignFormPhase
import com.leoho.buyledger.shared.presentation.campaigns.CampaignFormProblem
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDatePickerDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLFormProblem
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLMenuRow
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import com.leoho.buyledger.ui.designsystem.BLTextField
import com.leoho.buyledger.ui.designsystem.BLTimePickerDialog
import com.leoho.buyledger.ui.designsystem.formRowPadding
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/** 備註至少顯示的行數 */
private const val MIN_NOTES_LINES = 2

/** 備註最多顯示的行數，超過時在欄位裡捲動 */
private const val MAX_NOTES_LINES = 5

/**
 * 新增與編輯開團的表單
 *
 * @param state 畫面的狀態
 * @param timeZone 顯示與選擇日期的時區
 * @param onIntent 送出畫面的意圖
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun CampaignEditFormScreen(
    state: CampaignEditFormState,
    timeZone: ZoneId,
    onIntent: (CampaignEditFormIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    BLScreen(
        title = stringResource(
            if (state.isNewCampaign) {
                R.string.campaigns_list_label_add_campaign
            } else {
                R.string.campaigns_list_label_edit_campaign
            },
        ),
        modifier = modifier,
        leading = BLScreenLeading.Close(
            label = stringResource(R.string.common_action_cancel),
            isEnabled = !state.isSaving,
            onClick = { onIntent(CampaignEditFormIntent.CloseRequested) },
        ),
        actions = {
            BLPlainButton(
                label = stringResource(R.string.orders_edit_button_save),
                onClick = { onIntent(CampaignEditFormIntent.SaveTapped) },
                enabled = state.canSave,
            )
        },
    ) { padding ->
        when (state.phase) {
            CampaignFormPhase.LOADING -> BLCenteredContent(padding) {
                LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
            }

            CampaignFormPhase.LOAD_FAILED -> BLCenteredContent(padding) {
                BLLoadFailure(
                    title = stringResource(R.string.common_ui_label_unable_load),
                    message = stringResource(R.string.common_general_message_content_not_opened),
                    onRetry = { onIntent(CampaignEditFormIntent.RetryRequested) },
                )
            }

            CampaignFormPhase.READY -> FormFields(state, timeZone, contentPadding = padding, onIntent)
        }
    }
    if (state.isDiscardConfirmationPresented) {
        DiscardDialog(
            onDiscard = { onIntent(CampaignEditFormIntent.DiscardConfirmed) },
            onCancel = { onIntent(CampaignEditFormIntent.DiscardCancelled) },
        )
    }
}

/**
 * 表單的欄位；儲存中不能修改，也不保留焦點
 *
 * @param state 畫面的狀態，內容已經讀到
 * @param timeZone 顯示與選擇日期的時區
 * @param contentPadding 避開標題列與系統列的距離
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun FormFields(
    state: CampaignEditFormState,
    timeZone: ZoneId,
    contentPadding: PaddingValues,
    onIntent: (CampaignEditFormIntent) -> Unit,
) {
    val draft = state.draft
    val isEditable = !state.isSaving
    val focusManager = LocalFocusManager.current
    var pickedField by rememberSaveable { mutableStateOf<CampaignDateField?>(null) }
    LaunchedEffect(isEditable) {
        if (!isEditable) focusManager.clearFocus()
    }
    Column(
        modifier = Modifier
            .fillMaxSize()
            // 捲動的範圍不含標題列與系統列，捲進畫面的原因才不會被它們蓋住
            .padding(contentPadding)
            .verticalScroll(rememberScrollState())
            .wrapContentWidth(Alignment.CenterHorizontally)
            .widthIn(max = LKSize.contentMax)
            .fillMaxWidth()
            .padding(start = LKSpacing.spacing16, end = LKSpacing.spacing16, bottom = LKSpacing.spacing16),
    ) {
        BLFormSection(title = stringResource(R.string.campaigns_detail_label_campaign_information)) {
            BLTextField(
                value = draft.name,
                onValueChange = { onIntent(CampaignEditFormIntent.NameChanged(it)) },
                label = stringResource(R.string.orders_detail_label_campaign_name),
                modifier = Modifier.formRowPadding(),
                enabled = isEditable,
                supportingText = if (state.isNameTaken) {
                    stringResource(R.string.campaigns_edit_message_another_campaign_already)
                } else {
                    null
                },
                isError = state.isNameTaken,
            )
            CampaignDateRows(
                draft = draft,
                timeZone = timeZone,
                isEditable = isEditable,
                onSelect = {
                    focusManager.clearFocus()
                    pickedField = it
                },
            )
            StatusRow(draft.status, isEditable, onSelect = { onIntent(CampaignEditFormIntent.StatusSelected(it)) })
            CampaignReminderFields(
                draft = draft,
                timeZone = timeZone,
                isEditable = isEditable,
                onToggle = { onIntent(CampaignEditFormIntent.ReminderToggled(it)) },
                onSelect = {
                    focusManager.clearFocus()
                    pickedField = it
                },
            )
        }
        BLFormSection(modifier = Modifier.padding(top = LKSpacing.spacing16)) {
            BLTextField(
                value = draft.notes,
                onValueChange = { onIntent(CampaignEditFormIntent.NotesChanged(it)) },
                label = stringResource(R.string.orders_detail_label_notes),
                modifier = Modifier.formRowPadding(),
                placeholder = stringResource(R.string.orders_edit_label_optional),
                minLines = MIN_NOTES_LINES,
                maxLines = MAX_NOTES_LINES,
                enabled = isEditable,
            )
        }
        ProblemSection(
            problem = state.problem,
            onLoadLatest = if (state.canLoadLatest) {
                { onIntent(CampaignEditFormIntent.LatestContentRequested) }
            } else {
                null
            },
        )
    }
    pickedField?.let { field ->
        DateFieldDialog(field, draft, timeZone, onIntent, onClose = { pickedField = null })
    }
}

/**
 * 選擇是否仍在收單
 *
 * @param status 目前的狀態
 * @param isEditable 是否可以修改
 * @param onSelect 使用者選了另一個狀態
 */
@Composable
private fun StatusRow(
    status: CampaignStatus,
    isEditable: Boolean,
    onSelect: (CampaignStatus) -> Unit,
) {
    val names = CampaignStatus.entries.associateWith { stringResource(it.titleId) }
    BLMenuRow(
        label = stringResource(R.string.orders_list_label_status),
        options = CampaignStatus.entries,
        selected = status,
        displayName = { names.getValue(it) },
        onSelect = onSelect,
        enabled = isEditable,
    )
}

/**
 * 沒有儲存的原因，可以重新載入時附上按鈕
 *
 * @param problem 沒有完成的原因；沒有時是 `null`，不顯示
 * @param onLoadLatest 使用者要求載入最新內容；不能載入時為 `null`
 */
@Composable
private fun ProblemSection(problem: CampaignFormProblem?, onLoadLatest: (() -> Unit)?) {
    BLFormProblem(
        message = problem?.let { stringResource(it.messageId) },
        modifier = Modifier.padding(top = LKSpacing.spacing16),
        actionLabel = stringResource(R.string.common_general_label_load_latest_content),
        onAction = onLoadLatest,
    )
}

/**
 * 選擇一個日期或時間，完成後關閉
 *
 * @param field 正在選擇的欄位
 * @param draft 目前的內容
 * @param timeZone 選擇日期的時區
 * @param onIntent 送出畫面的意圖
 * @param onClose 關閉對話框
 */
@Composable
private fun DateFieldDialog(
    field: CampaignDateField,
    draft: CampaignDraft,
    timeZone: ZoneId,
    onIntent: (CampaignEditFormIntent) -> Unit,
    onClose: () -> Unit,
) {
    val pick = { intent: CampaignEditFormIntent ->
        onClose()
        onIntent(intent)
    }
    when (field) {
        CampaignDateField.OPEN_DATE -> BLDatePickerDialog(
            epochMillis = draft.openDateEpochMillis,
            timeZone = timeZone,
            onPick = { pick(CampaignEditFormIntent.OpenDateChanged(it)) },
            onDismiss = onClose,
        )

        CampaignDateField.CLOSE_DATE -> BLDatePickerDialog(
            epochMillis = draft.closeDateEpochMillis,
            timeZone = timeZone,
            onPick = { pick(CampaignEditFormIntent.CloseDateChanged(it)) },
            onDismiss = onClose,
        )

        CampaignDateField.REMINDER_DATE -> BLDatePickerDialog(
            epochMillis = draft.reminderEpochMillis,
            timeZone = timeZone,
            onPick = { pick(CampaignEditFormIntent.ReminderTimeChanged(it)) },
            onDismiss = onClose,
        )

        CampaignDateField.REMINDER_TIME -> BLTimePickerDialog(
            epochMillis = draft.reminderEpochMillis,
            timeZone = timeZone,
            onPick = { pick(CampaignEditFormIntent.ReminderTimeChanged(it)) },
            onDismiss = onClose,
        )
    }
}

/**
 * 確認捨棄還沒儲存的修改
 *
 * @param onDiscard 使用者捨棄
 * @param onCancel 使用者繼續編輯，包含返回鍵與點外側
 */
@Composable
private fun DiscardDialog(onDiscard: () -> Unit, onCancel: () -> Unit) {
    val title = stringResource(R.string.orders_list_label_discard_changes)
    BLConfirmDialog(
        title = title,
        message = stringResource(R.string.campaigns_edit_message_campaign_has_unsaved),
        actions = listOf(BLDialogAction(title, isDestructive = true, onClick = onDiscard)),
        cancelLabel = stringResource(R.string.orders_list_label_keep_editing),
        onCancel = onCancel,
    )
}

/**
 * 建立預覽使用的狀態
 *
 * @param phase 讀取的階段
 * @param problem 沒有儲存的原因；沒有時為 `null`
 * @return 已經輸入名稱、有提醒的狀態
 */
private fun previewState(phase: CampaignFormPhase = CampaignFormPhase.READY, problem: CampaignFormProblem? = null) =
    CampaignEditFormState(
        isNewCampaign = true,
        phase = phase,
        draft = CampaignDraft(
            name = "四月韓國團",
            openDateEpochMillis = 0,
            closeDateEpochMillis = 604_800_000,
            status = CampaignStatus.ONGOING,
            notes = "",
            wantsReminder = true,
            reminderEpochMillis = 637_200_000,
        ),
        isNameTaken = problem == null,
        problem = problem,
        isSaving = false,
        isDiscardConfirmationPresented = false,
    )

/** 名稱重複的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun CampaignEditFormScreenPreview() {
    LKTheme { CampaignEditFormScreen(previewState(), ZoneOffset.UTC, onIntent = {}) }
}

/** 內容在別處修改的預覽 */
@PreviewLightDark
@Composable
internal fun CampaignEditFormScreenProblemPreview() {
    LKTheme {
        CampaignEditFormScreen(
            state = previewState(problem = CampaignFormProblem.CHANGED_ELSEWHERE),
            timeZone = ZoneOffset.UTC,
            onIntent = {},
        )
    }
}

/** 讀取失敗的預覽 */
@PreviewLightDark
@Composable
internal fun CampaignEditFormScreenFailedPreview() {
    LKTheme { CampaignEditFormScreen(previewState(CampaignFormPhase.LOAD_FAILED), ZoneOffset.UTC, onIntent = {}) }
}
