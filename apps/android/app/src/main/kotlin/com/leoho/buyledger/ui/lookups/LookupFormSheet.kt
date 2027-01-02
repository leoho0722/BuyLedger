package com.leoho.buyledger.ui.lookups

import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLSheet
import com.leoho.buyledger.ui.designsystem.BLSheetAction

/**
 * 主檔表單的標題、送出與關閉，由表單目前的內容決定
 *
 * @property title 標題
 * @property submitLabel 送出按鈕的文字
 * @property canSubmit 是否可以送出
 * @property isSaving 是否正在儲存；儲存中不能關閉
 * @property hasUnsavedChanges 是否有還沒儲存的變更；有時下滑與點外側不做事
 * @property isDiscardConfirmationPresented 是否正在詢問要不要捨棄變更
 */
internal data class LookupFormFrame(
    val title: String,
    val submitLabel: String,
    val canSubmit: Boolean,
    val isSaving: Boolean,
    val hasUnsavedChanges: Boolean,
    val isDiscardConfirmationPresented: Boolean,
)

/**
 * 主檔表單的動作
 *
 * @property onSubmit 使用者送出
 * @property onCancel 使用者按了取消或返回鍵，或在沒有變更時點外側或下滑；由 Store 決定直接關閉或先詢問
 * @property onDiscardConfirm 使用者確定捨棄變更
 * @property onDiscardCancel 使用者選擇繼續編輯
 */
internal class LookupFormActions(
    val onSubmit: () -> Unit,
    val onCancel: () -> Unit,
    val onDiscardConfirm: () -> Unit,
    val onDiscardCancel: () -> Unit,
)

/**
 * 主檔的新增與編輯表單共用的外框，以及捨棄變更的確認
 *
 * @param T 表單內容的型別
 * @param form 表單的內容；不顯示時為 `null`，以最後一份內容播完關閉動畫
 * @param frameOf 由內容決定標題、送出與關閉
 * @param actions 表單的動作
 * @param discardMessage 捨棄變更的說明
 * @param content 由上而下的欄位
 */
@Composable
internal fun <T : Any> LookupFormSheet(
    form: T?,
    frameOf: (T) -> LookupFormFrame,
    actions: LookupFormActions,
    discardMessage: String = stringResource(R.string.orders_lookup_message_item_has_unsaved),
    content: @Composable ColumnScope.(T) -> Unit,
) {
    val frame = form?.let(frameOf)
    val isSaving = frame?.isSaving == true
    BLSheet(
        item = form,
        title = { frameOf(it).title },
        closeLabel = stringResource(R.string.common_action_cancel),
        onDismissRequest = { if (!isSaving) actions.onCancel() },
        isDismissBlocked = isSaving || frame?.hasUnsavedChanges == true,
        isCloseEnabled = !isSaving,
        confirm = { shownForm ->
            val shownFrame = frameOf(shownForm)
            BLSheetAction(shownFrame.submitLabel, isEnabled = shownFrame.canSubmit, onClick = actions.onSubmit)
        },
        content = content,
    )
    if (frame?.isDiscardConfirmationPresented == true) {
        BLConfirmDialog(
            title = stringResource(R.string.orders_list_label_discard_changes),
            message = discardMessage,
            actions = listOf(
                BLDialogAction(
                    label = stringResource(R.string.orders_list_label_discard_changes),
                    isDestructive = true,
                    onClick = actions.onDiscardConfirm,
                ),
            ),
            cancelLabel = stringResource(R.string.orders_list_label_keep_editing),
            onCancel = actions.onDiscardCancel,
        )
    }
}
