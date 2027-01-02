package com.leoho.buyledger.ui.campaigns

import com.leoho.buyledger.shared.presentation.campaigns.CampaignConfirmationKind
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDeletionCandidate
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailConfirmation
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignGrouping
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignNotice
import com.leoho.buyledger.shared.presentation.campaigns.CampaignReminderChange
import com.leoho.buyledger.shared.presentation.campaigns.CampaignReminderFeedback
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試清單與詳情同時有幾件事要顯示時，先顯示哪一個確認框或通知 */
class CampaignDialogTest {

    /** 驗證依序處理時，確認框先於通知，詳情的通知先於清單的通知 */
    @Test
    fun campaignDialog_全部都要顯示_依固定的順序() {
        // Given
        val candidate = CampaignDeletionCandidate(campaignId = "CMP-2", name = "三月日本團")
        val confirmation = CampaignDetailConfirmation(CampaignConfirmationKind.SETTLEMENT, "四月韓國團")
        val notifyingList = makeList(notice = CampaignNotice.AUTO_CLOSE_FAILED)
        val notifyingDetail = makeDetail(notice = CampaignNotice.STATUS_CHANGE_FAILED)
        val busyDetail = makeDetail(confirmation, CampaignNotice.STATUS_CHANGE_FAILED)

        // When
        val dialogs = listOf(
            campaignDialog(makeList(candidate, CampaignNotice.AUTO_CLOSE_FAILED), busyDetail),
            campaignDialog(notifyingList, busyDetail),
            campaignDialog(notifyingList, notifyingDetail),
            campaignDialog(notifyingList, makeDetail()),
            campaignDialog(notifyingList, detail = null),
            campaignDialog(makeList(), detail = null),
        )

        // Then
        val expected = listOf(
            CampaignDialog.ListDeletion("三月日本團"),
            CampaignDialog.DetailConfirmation(confirmation),
            CampaignDialog.DetailNotice(CampaignNotice.STATUS_CHANGE_FAILED),
            CampaignDialog.ListNotice(CampaignNotice.AUTO_CLOSE_FAILED),
            CampaignDialog.ListNotice(CampaignNotice.AUTO_CLOSE_FAILED),
            null,
        )
        assertEquals(expected, dialogs)
    }

    // spectra-scenario: campaign-calendar-reminder / The confirmation waits for the form and the dialogs
    /** 驗證有確認框或通知時，提醒完成的訊息等它關閉才顯示；詳情寫入中也先等 */
    @Test
    fun campaignReminderFeedback_有確認框或通知_等它們關閉() {
        // Given
        val feedback = CampaignReminderFeedback(sequence = 1, change = CampaignReminderChange.ADDED)
        val list = makeList(reminderFeedback = feedback)
        val candidate = CampaignDeletionCandidate(campaignId = "CMP-2", name = "三月日本團")

        // When
        val shown = listOf(
            campaignReminderFeedback(makeList(candidate, reminderFeedback = feedback), detail = null),
            campaignReminderFeedback(
                makeList(notice = CampaignNotice.AUTO_CLOSE_FAILED, reminderFeedback = feedback),
                detail = null,
            ),
            campaignReminderFeedback(list, makeDetail(notice = CampaignNotice.STATUS_CHANGE_FAILED)),
            campaignReminderFeedback(list, makeDetail(isWriting = true)),
            campaignReminderFeedback(list, makeDetail()),
            campaignReminderFeedback(list, detail = null),
        )

        // Then
        assertEquals(listOf(null, null, null, null, feedback, feedback), shown)
    }

    /**
     * 建立清單的狀態，沒有指定的都不顯示
     *
     * @param deletionCandidate 要確認刪除的開團
     * @param notice 要告知使用者的事
     * @param reminderFeedback 已經完成的提醒變更
     * @return 還沒有內容的清單
     */
    private fun makeList(
        deletionCandidate: CampaignDeletionCandidate? = null,
        notice: CampaignNotice? = null,
        reminderFeedback: CampaignReminderFeedback? = null,
    ): CampaignListState = CampaignListState(
        content = CampaignListContent.Loading,
        statusFilter = null,
        grouping = CampaignGrouping.DAY,
        deletionCandidate = deletionCandidate,
        notice = notice,
        reminderFeedback = reminderFeedback,
    )

    /**
     * 建立詳情的狀態，沒有指定的都不顯示
     *
     * @param confirmation 要確認的操作
     * @param notice 要告知使用者的事
     * @param isWriting 是否寫入中
     * @return 還沒有內容的詳情
     */
    private fun makeDetail(
        confirmation: CampaignDetailConfirmation? = null,
        notice: CampaignNotice? = null,
        isWriting: Boolean = false,
    ): CampaignDetailState = CampaignDetailState(
        content = CampaignDetailContent.Loading,
        isShowingUnpaidOnly = false,
        confirmation = confirmation,
        isWriting = isWriting,
        notice = notice,
    )
}
