package com.leoho.buyledger.ui.orders.list

import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailContent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailIntent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailNotice
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListNotice
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLNoticeDialog
import io.github.leoho0722.leokit.LKTheme

/** 訂單分頁這一刻要顯示的確認框或通知 */
internal sealed interface OrdersDialog {

    /**
     * 確認刪除清單上的一筆訂單
     *
     * @property customerName 訂單的客戶名稱
     */
    data class ListDeletion(val customerName: String) : OrdersDialog

    /**
     * 確認刪除詳情的訂單
     *
     * @property customerName 訂單的客戶名稱
     */
    data class DetailDeletion(val customerName: String) : OrdersDialog

    /** AI 摘要還沒啟用 */
    data object AiSummaryDisabled : OrdersDialog

    /**
     * 目前的詳情要告知使用者的事
     *
     * @property notice 通知的種類
     */
    data class DetailNotice(val notice: OrderDetailNotice) : OrdersDialog

    /**
     * 詳情自行關閉的原因
     *
     * @property notice 通知的種類
     */
    data class ClosedDetailNotice(val notice: OrderDetailNotice) : OrdersDialog

    /**
     * 清單要告知使用者的事
     *
     * @property notice 通知的種類
     */
    data class ListNotice(val notice: OrderListNotice) : OrdersDialog
}

/**
 * 決定要顯示哪一個，同時最多一個：確認框優先，詳情的通知先於清單的通知；篩選開著時都等它關閉
 *
 * @param list 清單的狀態
 * @param detail 詳情的狀態；沒有開啟詳情時為 `null`
 * @param closedDetailNotice 詳情自行關閉的原因；沒有時為 `null`
 * @return 要顯示的內容；沒有時為 `null`
 */
internal fun ordersDialog(
    list: OrderListState,
    detail: OrderDetailState?,
    closedDetailNotice: OrderDetailNotice?,
): OrdersDialog? {
    if (list.filterSheet != null) return null
    list.deleteConfirmation?.let { return OrdersDialog.ListDeletion(it.customerName) }
    val order = (detail?.content as? OrderDetailContent.Loaded)?.detail
    if (order != null && detail.isConfirmingDeletion) return OrdersDialog.DetailDeletion(order.customerName)
    if (list.isAiSummaryDisabledAlertShown) return OrdersDialog.AiSummaryDisabled
    // 關閉中的詳情把通知交給清單顯示
    if (detail != null && !detail.isClosing) detail.notice?.let { return OrdersDialog.DetailNotice(it) }
    closedDetailNotice?.let { return OrdersDialog.ClosedDetailNotice(it) }
    return list.notice?.let { OrdersDialog.ListNotice(it) }
}

/**
 * 清單與詳情的確認框與通知；兩個畫面各放一份，表單在最上層時沒有畫面放它，所以會等表單關閉
 *
 * @param list 清單的狀態
 * @param closedDetailNotice 詳情自行關閉的原因；沒有時為 `null`
 * @param onListIntent 送出清單的意圖
 * @param onClosedDetailNoticeDismiss 使用者看過詳情關閉的原因
 * @param detail 詳情的狀態；放在清單時為 `null`
 * @param onDetailIntent 送出詳情的意圖
 */
@Composable
internal fun OrdersDialogs(
    list: OrderListState,
    closedDetailNotice: OrderDetailNotice?,
    onListIntent: (OrderListIntent) -> Unit,
    onClosedDetailNoticeDismiss: () -> Unit,
    detail: OrderDetailState? = null,
    onDetailIntent: (OrderDetailIntent) -> Unit = {},
) {
    when (val dialog = ordersDialog(list, detail, closedDetailNotice)) {
        null -> Unit

        is OrdersDialog.ListDeletion -> DeletionDialog(
            customerName = dialog.customerName,
            onConfirm = { onListIntent(OrderListIntent.DeleteConfirmed) },
            onCancel = { onListIntent(OrderListIntent.DeleteCancelled) },
        )

        is OrdersDialog.DetailDeletion -> DeletionDialog(
            customerName = dialog.customerName,
            onConfirm = { onDetailIntent(OrderDetailIntent.DeleteConfirmed) },
            onCancel = { onDetailIntent(OrderDetailIntent.DeleteCancelled) },
        )

        OrdersDialog.AiSummaryDisabled -> BLNoticeDialog(
            title = stringResource(R.string.orders_general_label_ai_item_summary),
            message = stringResource(R.string.orders_general_message_enable_ai_item),
            onDismiss = { onListIntent(OrderListIntent.AiSummaryAlertDismissed) },
            dismissLabel = stringResource(R.string.common_action_label_close),
            action = BLDialogAction(stringResource(R.string.orders_general_label_open_settings2)) {
                onListIntent(OrderListIntent.AiSettingsTapped)
            },
        )

        is OrdersDialog.DetailNotice ->
            FailureDialog(dialog.notice.messageId) { onDetailIntent(OrderDetailIntent.NoticeDismissed) }

        is OrdersDialog.ClosedDetailNotice -> FailureDialog(dialog.notice.messageId, onClosedDetailNoticeDismiss)

        is OrdersDialog.ListNotice ->
            FailureDialog(dialog.notice.messageId) { onListIntent(OrderListIntent.NoticeDismissed) }
    }
}

/**
 * 確認刪除一筆訂單
 *
 * @param customerName 訂單的客戶名稱
 * @param onConfirm 使用者確認刪除
 * @param onCancel 使用者取消
 */
@Composable
private fun DeletionDialog(
    customerName: String,
    onConfirm: () -> Unit,
    onCancel: () -> Unit,
) {
    BLConfirmDialog(
        title = stringResource(R.string.orders_detail_label_delete_order),
        message = stringResource(R.string.orders_detail_message_delete_cannot_be_undone, customerName),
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

/**
 * 操作沒有成功的通知
 *
 * @param messageId 原因的字串資源
 * @param onDismiss 使用者看過了
 */
@Composable
private fun FailureDialog(@StringRes messageId: Int, onDismiss: () -> Unit) {
    BLNoticeDialog(
        title = stringResource(R.string.orders_list_label_operation_failed),
        message = stringResource(messageId),
        onDismiss = onDismiss,
    )
}

/** 清單通知的說明 */
@get:StringRes
internal val OrderListNotice.messageId: Int
    get() = when (this) {
        OrderListNotice.MERGED_STATUS_REJECTED,
        OrderListNotice.STATUS_UPDATE_FAILED,
        -> R.string.orders_general_message_order_status_update_failed

        OrderListNotice.BATCH_STATUS_UPDATE_FAILED -> R.string.orders_general_message_batch_status_update_failed

        OrderListNotice.DELETE_FAILED -> R.string.orders_general_message_order_deletion_failed

        OrderListNotice.CHANGED_ELSEWHERE -> R.string.orders_general_message_order_changed_elsewhere

        OrderListNotice.NO_LONGER_EXISTS -> R.string.orders_general_message_order_no_longer_exists
    }

/** 詳情通知的說明 */
@get:StringRes
internal val OrderDetailNotice.messageId: Int
    get() = when (this) {
        OrderDetailNotice.MERGED_STATUS_REJECTED,
        OrderDetailNotice.STATUS_UPDATE_FAILED,
        -> R.string.orders_general_message_order_status_update_failed

        OrderDetailNotice.DELETE_FAILED -> R.string.orders_general_message_order_deletion_failed

        OrderDetailNotice.CHANGED_ELSEWHERE -> R.string.orders_general_message_order_changed_elsewhere

        OrderDetailNotice.REMOVED_ELSEWHERE -> R.string.orders_general_message_order_no_longer_exists
    }

/** 確認刪除的預覽 */
@PreviewLightDark
@Composable
private fun OrdersDialogsDeletionPreview() {
    LKTheme { DeletionDialog(customerName = "林書宇", onConfirm = {}, onCancel = {}) }
}

/** 詳情自行關閉的通知的預覽 */
@PreviewLightDark
@Composable
private fun OrdersDialogsNoticePreview() {
    LKTheme {
        OrdersDialogs(
            list = previewOrderListState(),
            closedDetailNotice = OrderDetailNotice.REMOVED_ELSEWHERE,
            onListIntent = {},
            onClosedDetailNoticeDismiss = {},
        )
    }
}
