package com.leoho.buyledger.ui.campaigns

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.campaigns.CampaignConfirmationKind
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailConfirmation
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignNotice
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLNoticeDialog
import io.github.leoho0722.leokit.LKTheme

/** 開團分頁這一刻要顯示的確認框或通知 */
internal sealed interface CampaignDialog {

    /**
     * 確認刪除清單上的一個開團
     *
     * @property campaignName 開團的名稱
     */
    data class ListDeletion(val campaignName: String) : CampaignDialog

    /**
     * 確認詳情的結團或刪除
     *
     * @property confirmation 要確認的操作
     */
    data class DetailConfirmation(val confirmation: CampaignDetailConfirmation) : CampaignDialog

    /**
     * 目前的詳情要告知使用者的事
     *
     * @property notice 通知的種類
     */
    data class DetailNotice(val notice: CampaignNotice) : CampaignDialog

    /**
     * 清單要告知使用者的事，包含提醒的結果
     *
     * @property notice 通知的種類
     */
    data class ListNotice(val notice: CampaignNotice) : CampaignDialog
}

/**
 * 決定要顯示哪一個，同時最多一個：確認框優先，詳情的通知先於清單的通知
 *
 * @param list 清單的狀態
 * @param detail 詳情的狀態；沒有開啟詳情時為 `null`
 * @return 要顯示的內容；沒有時為 `null`
 */
internal fun campaignDialog(list: CampaignListState, detail: CampaignDetailState?): CampaignDialog? {
    list.deletionCandidate?.let { return CampaignDialog.ListDeletion(it.name) }
    detail?.confirmation?.let { return CampaignDialog.DetailConfirmation(it) }
    detail?.notice?.let { return CampaignDialog.DetailNotice(it) }
    return list.notice?.let { CampaignDialog.ListNotice(it) }
}

/**
 * 清單與詳情的確認框與通知；兩個畫面各放一份，表單在最上層時沒有畫面放它，所以會等表單關閉
 *
 * 清單的通知包含提醒的結果，而使用者可能停在詳情，所以詳情也要顯示清單的通知
 *
 * @param list 清單的狀態
 * @param onListIntent 送出清單的意圖
 * @param detail 詳情的狀態；放在清單時為 `null`
 * @param onDetailIntent 送出詳情的意圖
 */
@Composable
internal fun CampaignDialogs(
    list: CampaignListState,
    onListIntent: (CampaignListIntent) -> Unit,
    detail: CampaignDetailState? = null,
    onDetailIntent: (CampaignDetailIntent) -> Unit = {},
) {
    when (val dialog = campaignDialog(list, detail)) {
        null -> Unit

        is CampaignDialog.ListDeletion -> DeletionDialog(
            campaignName = dialog.campaignName,
            onConfirm = { onListIntent(CampaignListIntent.DeleteConfirmed) },
            onCancel = { onListIntent(CampaignListIntent.DeleteCancelled) },
        )

        is CampaignDialog.DetailConfirmation -> {
            val campaignName = dialog.confirmation.campaignName
            val confirm = { onDetailIntent(CampaignDetailIntent.ConfirmationAccepted) }
            val cancel = { onDetailIntent(CampaignDetailIntent.ConfirmationCancelled) }
            when (dialog.confirmation.kind) {
                CampaignConfirmationKind.DELETION -> DeletionDialog(campaignName, confirm, cancel)
                CampaignConfirmationKind.SETTLEMENT -> SettlementDialog(campaignName, confirm, cancel)
            }
        }

        is CampaignDialog.DetailNotice -> NoticeDialog(
            notice = dialog.notice,
            onDismiss = { onDetailIntent(CampaignDetailIntent.NoticeDismissed) },
        )

        is CampaignDialog.ListNotice -> NoticeDialog(
            notice = dialog.notice,
            onDismiss = { onListIntent(CampaignListIntent.NoticeDismissed) },
            onOpenSettings = { onListIntent(CampaignListIntent.OpenSettingsTapped) },
        )
    }
}

/**
 * 確認刪除開團
 *
 * @param campaignName 開團的名稱
 * @param onConfirm 使用者確認
 * @param onCancel 使用者取消，包含返回鍵與點外側
 */
@Composable
private fun DeletionDialog(
    campaignName: String,
    onConfirm: () -> Unit,
    onCancel: () -> Unit,
) {
    BLConfirmDialog(
        title = stringResource(R.string.orders_general_label_delete_campaign),
        message = stringResource(R.string.campaigns_detail_message_delete_cannot_be_undone, campaignName),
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
 * 確認結團
 *
 * @param campaignName 開團的名稱
 * @param onConfirm 使用者確認
 * @param onCancel 使用者取消，包含返回鍵與點外側
 */
@Composable
private fun SettlementDialog(
    campaignName: String,
    onConfirm: () -> Unit,
    onCancel: () -> Unit,
) {
    BLConfirmDialog(
        title = stringResource(R.string.campaigns_detail_label_campaign_settlement),
        message = stringResource(R.string.campaigns_detail_message_settle_cannot_be_undone, campaignName),
        actions = listOf(BLDialogAction(stringResource(R.string.campaigns_list_label_settle), onClick = onConfirm)),
        cancelLabel = stringResource(R.string.common_action_cancel),
        onCancel = onCancel,
    )
}

/**
 * 告知操作或提醒的結果；行事曆權限被拒時可以前往設定
 *
 * @param notice 要告知的事
 * @param onDismiss 使用者關閉
 * @param onOpenSettings 使用者前往系統設定；詳情自己的通知不需要，為 `null`
 */
@Composable
private fun NoticeDialog(
    notice: CampaignNotice,
    onDismiss: () -> Unit,
    onOpenSettings: (() -> Unit)? = null,
) {
    val canOpenSettings = notice == CampaignNotice.CALENDAR_ACCESS_DENIED && onOpenSettings != null
    BLNoticeDialog(
        title = stringResource(notice.titleId),
        message = stringResource(notice.messageId),
        onDismiss = onDismiss,
        action = if (canOpenSettings) {
            BLDialogAction(stringResource(R.string.orders_general_label_open_settings), onClick = onOpenSettings)
        } else {
            null
        },
    )
}

/** 刪除確認的預覽 */
@PreviewLightDark
@Composable
private fun DeletionDialogPreview() {
    LKTheme { DeletionDialog("四月韓國團", onConfirm = {}, onCancel = {}) }
}

/** 權限被拒的預覽 */
@PreviewLightDark
@Composable
private fun NoticeDialogPreview() {
    LKTheme { NoticeDialog(CampaignNotice.CALENDAR_ACCESS_DENIED, onDismiss = {}, onOpenSettings = {}) }
}
