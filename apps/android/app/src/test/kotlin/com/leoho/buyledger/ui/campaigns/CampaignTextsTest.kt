package com.leoho.buyledger.ui.campaigns

import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.campaigns.CampaignFormProblem
import com.leoho.buyledger.shared.presentation.campaigns.CampaignNotice
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試通知與表單訊息使用的字串 */
class CampaignTextsTest {

    /** 驗證每一種通知的內文都不同，使用者才分得出發生了什麼 */
    @Test
    fun noticeMessage_全部的通知_各有自己的內文() {
        // When
        val messages = CampaignNotice.entries.map { it.messageId }

        // Then
        assertEquals(messages.distinct(), messages)
    }

    /** 驗證沒有建立提醒的四種原因各有標題，其他通知共用「操作失敗」 */
    @Test
    fun noticeTitle_沒有建立提醒_標題說明原因() {
        // Given
        val sharedTitle = R.string.orders_list_label_operation_failed

        // When
        val specificTitles = CampaignNotice.entries.associateWith { it.titleId }.filterValues { it != sharedTitle }

        // Then
        val reasons = setOf(
            CampaignNotice.CALENDAR_ACCESS_DENIED,
            CampaignNotice.CALENDAR_ACCESS_RESTRICTED,
            CampaignNotice.CALENDAR_UNAVAILABLE,
            CampaignNotice.REMINDER_CREATION_FAILED,
        )
        assertEquals(reasons, specificTitles.keys)
        assertEquals(reasons.size, specificTitles.values.distinct().size)
    }

    /** 驗證表單沒有完成的每一種原因都有自己的訊息 */
    @Test
    fun formMessage_全部的原因_各有自己的訊息() {
        // When
        val messages = CampaignFormProblem.entries.map { it.messageId }

        // Then
        assertEquals(messages.distinct(), messages)
    }
}
