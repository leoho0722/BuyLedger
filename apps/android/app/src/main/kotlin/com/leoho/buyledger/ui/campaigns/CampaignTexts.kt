package com.leoho.buyledger.ui.campaigns

import androidx.annotation.StringRes
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.presentation.campaigns.CampaignFormProblem
import com.leoho.buyledger.shared.presentation.campaigns.CampaignGrouping
import com.leoho.buyledger.shared.presentation.campaigns.CampaignNotice
import com.leoho.buyledger.shared.presentation.campaigns.CampaignReminderChange
import io.github.leoho0722.leokit.components.LKBadgeTone

/** 開團狀態顯示的名稱 */
@get:StringRes
internal val CampaignStatus.titleId: Int
    get() = when (this) {
        CampaignStatus.ONGOING -> R.string.common_general_label_active
        CampaignStatus.CLOSED -> R.string.common_general_label_closed
    }

/** 開團狀態的色調，和 iOS 相同 */
internal val CampaignStatus.tone: LKBadgeTone
    get() = when (this) {
        CampaignStatus.ONGOING -> LKBadgeTone.Brand
        CampaignStatus.CLOSED -> LKBadgeTone.Neutral
    }

/** 分組方式在選單裡的名稱 */
@get:StringRes
internal val CampaignGrouping.titleId: Int
    get() = when (this) {
        CampaignGrouping.DAY -> R.string.campaigns_general_label_group_day
        CampaignGrouping.MONTH -> R.string.campaigns_general_label_group_month
        CampaignGrouping.YEAR -> R.string.campaigns_general_label_group_year
    }

/** 通知的標題 */
@get:StringRes
internal val CampaignNotice.titleId: Int
    get() = when (this) {
        CampaignNotice.CALENDAR_ACCESS_DENIED -> R.string.campaigns_general_label_calendar_access_required

        CampaignNotice.CALENDAR_ACCESS_RESTRICTED -> R.string.campaigns_general_label_calendar_unavailable

        CampaignNotice.CALENDAR_UNAVAILABLE -> R.string.campaigns_reminder_label_no_writable_calendar

        CampaignNotice.REMINDER_CREATION_FAILED -> R.string.campaigns_general_label_unable_create_reminder

        CampaignNotice.STATUS_CHANGE_FAILED,
        CampaignNotice.SETTLEMENT_FAILED,
        CampaignNotice.DELETE_FAILED,
        CampaignNotice.AUTO_CLOSE_FAILED,
        CampaignNotice.REMINDER_LINK_REMOVAL_FAILED,
        CampaignNotice.REMINDER_EVENT_REMOVAL_FAILED,
        CampaignNotice.OLD_REMINDER_REMOVAL_FAILED,
        CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED,
        CampaignNotice.RECEIPT_CHANGE_FAILED,
        CampaignNotice.RECEIPT_ORDER_CHANGED_ELSEWHERE,
        -> R.string.orders_list_label_operation_failed
    }

/** 通知的內文 */
@get:StringRes
internal val CampaignNotice.messageId: Int
    get() = when (this) {
        CampaignNotice.STATUS_CHANGE_FAILED -> R.string.campaigns_general_message_campaign_status_update_failed

        CampaignNotice.SETTLEMENT_FAILED -> R.string.campaigns_general_message_campaign_settlement_failed

        CampaignNotice.DELETE_FAILED -> R.string.campaigns_general_message_campaign_deletion_failed

        CampaignNotice.AUTO_CLOSE_FAILED -> R.string.campaigns_general_message_campaign_status_auto_update_failed

        CampaignNotice.CALENDAR_ACCESS_DENIED -> R.string.campaigns_general_message_allow_calendar_access

        CampaignNotice.CALENDAR_ACCESS_RESTRICTED -> R.string.campaigns_general_message_calendar_access_restricted

        CampaignNotice.CALENDAR_UNAVAILABLE -> R.string.campaigns_general_message_no_writable_calendar

        CampaignNotice.REMINDER_CREATION_FAILED -> R.string.campaigns_general_message_reminder_creation_failed

        CampaignNotice.REMINDER_LINK_REMOVAL_FAILED -> R.string.campaigns_general_message_reminder_link_removal_failed

        CampaignNotice.REMINDER_EVENT_REMOVAL_FAILED -> R.string.campaigns_general_message_reminder_event_removal_failed

        CampaignNotice.OLD_REMINDER_REMOVAL_FAILED ->
            R.string.campaigns_general_message_old_reminder_event_removal_failed

        CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED ->
            R.string.campaigns_general_message_deleted_campaign_reminder_removal_failed

        CampaignNotice.RECEIPT_CHANGE_FAILED -> R.string.orders_general_message_receipt_status_update_failed

        CampaignNotice.RECEIPT_ORDER_CHANGED_ELSEWHERE -> R.string.orders_general_message_order_changed_elsewhere
    }

/** 提醒完成時的訊息 */
@get:StringRes
internal val CampaignReminderChange.messageId: Int
    get() = when (this) {
        CampaignReminderChange.ADDED -> R.string.campaigns_reminder_message_added
        CampaignReminderChange.UPDATED -> R.string.campaigns_reminder_message_updated
        CampaignReminderChange.REMOVED -> R.string.campaigns_reminder_message_removed
    }

/** 表單沒有完成的原因 */
@get:StringRes
internal val CampaignFormProblem.messageId: Int
    get() = when (this) {
        CampaignFormProblem.SAVE_FAILED -> R.string.campaigns_general_message_campaign_save_failed
        CampaignFormProblem.CHANGED_ELSEWHERE -> R.string.common_general_message_content_changed_elsewhere
        CampaignFormProblem.REMOVED_ELSEWHERE -> R.string.common_general_message_content_removed_elsewhere
        CampaignFormProblem.RELOAD_FAILED -> R.string.common_general_message_latest_content_not_loaded
    }
