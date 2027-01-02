package com.leoho.buyledger.ui.orders.edit

import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditContent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditProblem
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLNoticeDialog
import io.github.leoho0722.leokit.LKTheme

/** 訂單表單這一刻要顯示的確認框或通知 */
internal sealed interface OrderEditDialog {

    /** 先前的修改沒有還原 */
    data object LostDraft : OrderEditDialog

    /** 確認捨棄還沒儲存的修改 */
    data object DiscardConfirmation : OrderEditDialog

    /**
     * 訂單沒有儲存，或選項沒有新增
     *
     * @property problem 沒有完成的原因
     */
    data class Failure(val problem: OrderEditProblem) : OrderEditDialog
}

/**
 * 決定要顯示哪一個，同時最多一個：草稿沒有還原的說明優先，確認框先於失敗的通知；不能編輯時不詢問是否捨棄
 *
 * @param content 表單的內容
 * @param isDraftLost 是否要說明先前的修改沒有還原
 * @return 要顯示的內容；沒有時為 `null`
 */
internal fun orderEditDialog(content: OrderEditContent, isDraftLost: Boolean): OrderEditDialog? = when {
    isDraftLost -> OrderEditDialog.LostDraft

    content.phase == OrderEditPhase.Editing && content.isDiscardConfirmationPresented ->
        OrderEditDialog.DiscardConfirmation

    else -> content.problem?.let { OrderEditDialog.Failure(it) }
}

/**
 * 訂單表單的確認框與通知
 *
 * @param content 表單的內容
 * @param isDraftLost 是否要說明先前的修改沒有還原
 * @param onIntent 送出畫面的意圖
 * @param onLostDraftDismiss 使用者看過草稿沒有還原的說明
 */
@Composable
internal fun OrderEditDialogs(
    content: OrderEditContent,
    isDraftLost: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
    onLostDraftDismiss: () -> Unit,
) {
    when (val dialog = orderEditDialog(content, isDraftLost)) {
        null -> Unit

        OrderEditDialog.LostDraft -> BLNoticeDialog(
            title = stringResource(R.string.orders_edit_draft_not_restored_title),
            message = stringResource(R.string.orders_edit_draft_not_restored_message),
            onDismiss = onLostDraftDismiss,
        )

        OrderEditDialog.DiscardConfirmation -> DiscardConfirmation(onIntent)

        is OrderEditDialog.Failure -> BLNoticeDialog(
            title = stringResource(R.string.orders_list_label_operation_failed),
            message = stringResource(dialog.problem.messageId),
            onDismiss = { onIntent(OrderEditIntent.ProblemDismissed) },
        )
    }
}

/**
 * 詢問是否捨棄修改
 *
 * @param onIntent 送出使用者的選擇
 */
@Composable
private fun DiscardConfirmation(onIntent: (OrderEditIntent) -> Unit) {
    val discardLabel = stringResource(R.string.orders_list_label_discard_changes)
    BLConfirmDialog(
        title = discardLabel,
        message = stringResource(R.string.orders_edit_message_order_has_unsaved),
        actions = listOf(
            BLDialogAction(discardLabel, isDestructive = true) { onIntent(OrderEditIntent.DiscardConfirmed) },
        ),
        cancelLabel = stringResource(R.string.orders_list_label_keep_editing),
        onCancel = { onIntent(OrderEditIntent.DiscardCancelled) },
    )
}

/** 訂單沒有儲存，或選項沒有新增的原因 */
@get:StringRes
private val OrderEditProblem.messageId: Int
    get() = when (this) {
        OrderEditProblem.SAVE_FAILED -> R.string.orders_general_message_order_save_failed
        OrderEditProblem.MERGE_FAILED -> R.string.orders_general_message_merged_order_save_failed
        OrderEditProblem.PHOTO_UNAVAILABLE -> R.string.orders_edit_message_photo_unavailable
        OrderEditProblem.OPTION_NOT_ADDED -> R.string.orders_edit_message_option_not_added
    }

/** 確認捨棄的預覽 */
@PreviewLightDark
@Composable
private fun OrderEditDialogsDiscardPreview() {
    LKTheme { DiscardConfirmation(onIntent = {}) }
}

/** 草稿沒有還原的說明的預覽 */
@PreviewLightDark
@Composable
private fun OrderEditDialogsLostDraftPreview() {
    LKTheme {
        OrderEditDialogs(
            content = sampleOrderEditContent(OrderEditPhase.Loading),
            isDraftLost = true,
            onIntent = {},
            onLostDraftDismiss = {},
        )
    }
}
