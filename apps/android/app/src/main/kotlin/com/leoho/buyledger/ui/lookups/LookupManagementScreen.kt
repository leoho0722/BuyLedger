package com.leoho.buyledger.ui.lookups

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementContent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementForm
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementState
import io.github.leoho0722.leokit.LKTheme

/**
 * 商品類別或對帳狀態的清單、新增與重新命名
 *
 * @param kind 要管理的主檔
 * @param state 要顯示的內容
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun LookupManagementScreen(
    kind: LookupManagementKind,
    state: LookupManagementState,
    onIntent: (LookupManagementIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val listKind = when (kind) {
        LookupManagementKind.CATEGORY -> LookupListKind.CATEGORY
        LookupManagementKind.RECONCILIATION_STATUS -> LookupListKind.RECONCILIATION_STATUS
    }
    LookupListScreen(
        kind = listKind,
        content = state.content.toListContent(),
        onAdd = { onIntent(LookupManagementIntent.AddTapped) },
        onEdit = { onIntent(LookupManagementIntent.EditTapped(it)) },
        onDelete = { onIntent(LookupManagementIntent.DeleteTapped(it)) },
        onBack = onBack,
        modifier = modifier,
    )
    LookupPresentations(
        isFormPresented = state.form != null,
        deletionCandidate = state.deletionCandidate,
        noticeMessage = state.notice?.let { stringResource(it.messageId) },
        onDeleteConfirm = { onIntent(LookupManagementIntent.DeleteConfirmed) },
        onDeleteCancel = { onIntent(LookupManagementIntent.DeleteCancelled) },
        onNoticeDismiss = { onIntent(LookupManagementIntent.NoticeDismissed) },
    ) {
        LookupManagementFormSheet(listKind, state.form, onIntent)
    }
}

/**
 * 新增或重新命名的表單
 *
 * @param kind 主檔的種類
 * @param form 表單的內容；沒有時為 `null`
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun LookupManagementFormSheet(
    kind: LookupListKind,
    form: LookupManagementForm?,
    onIntent: (LookupManagementIntent) -> Unit,
) {
    val addTitle = stringResource(kind.addFormTitleId)
    val addLabel = stringResource(R.string.orders_list_button_add)
    val renameTitle = stringResource(
        if (kind == LookupListKind.CATEGORY) {
            R.string.orders_lookup_label_rename_product_category
        } else {
            R.string.orders_lookup_label_rename_status
        },
    )
    val saveLabel = stringResource(R.string.orders_edit_button_save)
    LookupFormSheet(
        form = form,
        frameOf = { shownForm ->
            when (shownForm) {
                is LookupManagementForm.Add -> shownForm.form.toFrame(addTitle, addLabel)

                is LookupManagementForm.Edit -> LookupFormFrame(
                    title = renameTitle,
                    submitLabel = saveLabel,
                    canSubmit = shownForm.form.canSubmit,
                    isSaving = shownForm.form.isSaving,
                    hasUnsavedChanges = shownForm.form.hasUnsavedChanges,
                    isDiscardConfirmationPresented = shownForm.form.isDiscardConfirmationPresented,
                )
            }
        },
        actions = LookupFormActions(
            onSubmit = { onIntent(LookupManagementIntent.SaveTapped) },
            onCancel = { onIntent(LookupManagementIntent.CancelTapped) },
            onDiscardConfirm = { onIntent(LookupManagementIntent.DiscardConfirmed) },
            onDiscardCancel = { onIntent(LookupManagementIntent.DiscardCancelled) },
        ),
    ) { shownForm ->
        val onNameChange = { name: String -> onIntent(LookupManagementIntent.NameChanged(name)) }
        when (shownForm) {
            is LookupManagementForm.Add -> LookupNameForm(
                fieldLabel = stringResource(kind.nameFieldId),
                message = stringResource(kind.addFormMessageId),
                name = shownForm.form.name,
                isEnabled = !shownForm.form.isSaving,
                problem = shownForm.form.problem,
                saveFailedId = R.string.orders_lookup_message_item_added_try,
                onNameChange = onNameChange,
            )

            is LookupManagementForm.Edit -> LookupNameForm(
                fieldLabel = stringResource(kind.nameFieldId),
                message = stringResource(R.string.orders_lookup_message_orders_referencing_name),
                name = shownForm.form.name,
                isEnabled = !shownForm.form.isSaving,
                problem = shownForm.form.problem,
                saveFailedId = R.string.orders_lookup_message_item_renamed_try,
                onNameChange = onNameChange,
            )
        }
    }
}

/**
 * 換成清單骨架顯示的內容
 *
 * @receiver Store 目前的內容
 * @return 每一列只有名稱的清單
 */
private fun LookupManagementContent.toListContent(): LookupListContent = LookupListContent(
    items = if (this is LookupManagementContent.Loaded) items.map { LookupRowItem(it) } else emptyList(),
    hasLoaded = this is LookupManagementContent.Loaded,
    hasLoadFailed = hasLoadFailed,
)

/** 有商品類別的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun LookupManagementScreenPreview() {
    LKTheme {
        LookupManagementScreen(
            kind = LookupManagementKind.CATEGORY,
            state = LookupManagementState(
                content = LookupManagementContent.Loaded(listOf("美妝", "服飾", "精品"), isRefreshFailed = false),
                form = null,
                deletionCandidate = null,
                notice = null,
            ),
            onIntent = {},
            onBack = {},
        )
    }
}
