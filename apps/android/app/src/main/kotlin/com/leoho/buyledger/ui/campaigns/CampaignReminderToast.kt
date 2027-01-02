package com.leoho.buyledger.ui.campaigns

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.res.stringResource
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignReminderFeedback
import com.leoho.buyledger.ui.designsystem.BLToastState

/**
 * 決定這一刻要不要顯示提醒完成的訊息；有確認框或通知時等它關閉
 *
 * 詳情寫入中也先等：可能正在刪除這個開團，刪除完成時清單會收回訊息
 *
 * @param list 清單的狀態
 * @param detail 詳情的狀態；沒有開啟詳情時為 `null`
 * @return 要顯示的結果；沒有或要等待時為 `null`
 */
internal fun campaignReminderFeedback(
    list: CampaignListState,
    detail: CampaignDetailState?,
): CampaignReminderFeedback? =
    list.reminderFeedback.takeIf { campaignDialog(list, detail) == null && detail?.isWriting != true }

/**
 * 顯示提醒完成的訊息，訊息消失之後才告知清單
 *
 * 中途離開畫面或開啟確認框時不告知，所以之後會再顯示一次
 *
 * @param feedback 要顯示的結果；沒有時為 `null`
 * @param toast 顯示訊息的畫面使用的狀態
 * @param onShown 訊息已經顯示完，參數是結果的序號
 */
@Composable
internal fun CampaignReminderToast(
    feedback: CampaignReminderFeedback?,
    toast: BLToastState,
    onShown: (Int) -> Unit,
) {
    val message = feedback?.let { stringResource(it.change.messageId) }
    val currentOnShown by rememberUpdatedState(onShown)
    LaunchedEffect(feedback) {
        if (feedback == null || message == null) return@LaunchedEffect
        toast.show(message)
        currentOnShown(feedback.sequence)
    }
}
