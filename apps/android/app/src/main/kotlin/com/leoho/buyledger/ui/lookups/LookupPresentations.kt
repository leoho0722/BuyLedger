package com.leoho.buyledger.ui.lookups

import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLNoticeDialog
import com.leoho.buyledger.ui.overlay.LocalPresentationTracker
import com.leoho.buyledger.ui.overlay.PresentationTracker
import com.leoho.buyledger.ui.overlay.TrackPresentation
import io.github.leoho0722.leokit.LKTheme

/** 主檔清單這一刻要顯示的確認框或通知 */
internal sealed interface LookupDialog {

    /**
     * 確認刪除一個項目
     *
     * @property name 要刪除的名稱
     */
    data class Deletion(val name: String) : LookupDialog

    /**
     * 清單要告知使用者的事
     *
     * @property message 沒有完成的操作
     */
    data class Notice(val message: String) : LookupDialog
}

/**
 * 決定要顯示哪一個，同時最多一個：刪除確認優先；表單還沒關閉時，通知等它關閉
 *
 * @param isFormShown 表單是否開著，或還在播關閉動畫
 * @param deletionCandidate 等待確認刪除的名稱；沒有時為 `null`
 * @param noticeMessage 沒有完成的操作；沒有時為 `null`
 * @return 要顯示的內容；沒有時為 `null`
 */
internal fun lookupDialog(
    isFormShown: Boolean,
    deletionCandidate: String?,
    noticeMessage: String?,
): LookupDialog? {
    // 表單開著時 Store 不接受刪除，所以刪除確認不必等
    deletionCandidate?.let { return LookupDialog.Deletion(it) }
    if (isFormShown) return null
    return noticeMessage?.let { LookupDialog.Notice(it) }
}

/**
 * 主檔清單上方的表單、刪除確認與失敗通知，一次最多一個
 *
 * 表單開著時收到的通知，等到表單的關閉動畫播完才顯示，兩個視窗才不會疊在一起
 *
 * @param isFormPresented 是否有表單
 * @param deletionCandidate 等待確認刪除的名稱；沒有時為 `null`
 * @param noticeMessage 沒有完成的操作；沒有時為 `null`
 * @param onDeleteConfirm 使用者確認刪除
 * @param onDeleteCancel 使用者取消刪除
 * @param onNoticeDismiss 使用者關閉通知
 * @param form 表單，沒有要顯示的內容時自己播完關閉動畫
 */
@Composable
internal fun LookupPresentations(
    isFormPresented: Boolean,
    deletionCandidate: String?,
    noticeMessage: String?,
    onDeleteConfirm: () -> Unit,
    onDeleteCancel: () -> Unit,
    onNoticeDismiss: () -> Unit,
    form: @Composable () -> Unit,
) {
    val formTracker = remember { PresentationTracker() }
    TrackPresentation(isPresented = formTracker.isPresenting)
    CompositionLocalProvider(LocalPresentationTracker provides formTracker, content = form)

    val isFormShown = isFormPresented || formTracker.isPresenting
    when (val dialog = lookupDialog(isFormShown, deletionCandidate, noticeMessage)) {
        null -> Unit

        is LookupDialog.Deletion ->
            LookupDeletionDialog(dialog.name, onConfirm = onDeleteConfirm, onCancel = onDeleteCancel)

        is LookupDialog.Notice -> BLNoticeDialog(
            title = stringResource(R.string.orders_list_label_operation_failed),
            message = dialog.message,
            onDismiss = onNoticeDismiss,
        )
    }
}

/**
 * 刪除一個項目之前的確認
 *
 * @param name 要刪除的名稱
 * @param onConfirm 使用者確認刪除
 * @param onCancel 使用者取消
 */
@Composable
private fun LookupDeletionDialog(
    name: String,
    onConfirm: () -> Unit,
    onCancel: () -> Unit,
) {
    BLConfirmDialog(
        title = stringResource(R.string.orders_detail_label_delete_item),
        message = stringResource(R.string.orders_lookup_message_delete_cannot_be_undone, name),
        actions = listOf(
            BLDialogAction(
                label = stringResource(R.string.common_action_button_delete),
                isDestructive = true,
                onClick = onConfirm,
            ),
        ),
        cancelLabel = stringResource(R.string.common_action_cancel),
        onCancel = onCancel,
    )
}

/** 主檔清單失敗通知的內容 */
@get:StringRes
internal val LookupNotice.messageId: Int
    get() = when (this) {
        LookupNotice.DELETE_FAILED -> R.string.orders_lookup_message_item_deletion_failed
        LookupNotice.OPEN_FAILED -> R.string.common_general_message_content_not_opened
        LookupNotice.REMOVED_ELSEWHERE -> R.string.common_general_message_item_already_removed
    }

/** 刪除確認的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun LookupDeletionDialogPreview() {
    LKTheme { LookupDeletionDialog(name = "美妝", onConfirm = {}, onCancel = {}) }
}
