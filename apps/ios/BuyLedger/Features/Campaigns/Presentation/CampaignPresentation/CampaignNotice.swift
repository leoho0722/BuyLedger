//
//  CampaignNotice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團、收款狀態的寫入或行事曆提醒沒有完成時要告知使用者的事，清單與詳情共用
enum CampaignNotice: Equatable, Sendable {

    /// 收單狀態沒有寫入
    case statusChangeFailed

    /// 結團沒有寫入
    case settlementFailed

    /// 開團沒有刪除
    case deleteFailed

    /// 結單日過後自動停止收單沒有寫入
    case autoCloseFailed

    /// 使用者拒絕行事曆權限，可以前往系統設定開啟
    case calendarAccessDenied

    /// 裝置政策不允許使用行事曆
    case calendarAccessRestricted

    /// 找不到可以寫入的行事曆
    case calendarUnavailable

    /// 行事曆事件沒有建立
    case reminderCreationFailed

    /// 提醒的對應紀錄沒有清除
    case reminderLinkRemovalFailed

    /// 提醒已關閉，但行事曆事件沒有移除
    case reminderEventRemovalFailed

    /// 提醒已更新，但舊的行事曆事件沒有移除
    case oldReminderRemovalFailed

    /// 開團已刪除，但行事曆事件沒有移除
    case reminderRemovalAfterDeleteFailed

    /// 訂單的收款狀態沒有寫入
    case receiptChangeFailed

    /// 要改收款狀態的訂單已在別處變更或刪除
    case receiptOrderChangedElsewhere
}

// MARK: - Init

extension CampaignNotice {

    /// 由共用模組的通知建立
    ///
    /// 列出每個通知、沒有 `default`，共用模組新增通知時編譯失敗
    ///
    /// - Parameter notice: 共用模組的通知
    init(_ notice: SharedPresentation.campaigns.CampaignNotice) {
        switch notice {
        case .STATUS_CHANGE_FAILED:
            self = .statusChangeFailed

        case .SETTLEMENT_FAILED:
            self = .settlementFailed

        case .DELETE_FAILED:
            self = .deleteFailed

        case .AUTO_CLOSE_FAILED:
            self = .autoCloseFailed

        case .CALENDAR_ACCESS_DENIED:
            self = .calendarAccessDenied

        case .CALENDAR_ACCESS_RESTRICTED:
            self = .calendarAccessRestricted

        case .CALENDAR_UNAVAILABLE:
            self = .calendarUnavailable

        case .REMINDER_CREATION_FAILED:
            self = .reminderCreationFailed

        case .REMINDER_LINK_REMOVAL_FAILED:
            self = .reminderLinkRemovalFailed

        case .REMINDER_EVENT_REMOVAL_FAILED:
            self = .reminderEventRemovalFailed

        case .OLD_REMINDER_REMOVAL_FAILED:
            self = .oldReminderRemovalFailed

        case .REMINDER_REMOVAL_AFTER_DELETE_FAILED:
            self = .reminderRemovalAfterDeleteFailed

        case .RECEIPT_CHANGE_FAILED:
            self = .receiptChangeFailed

        case .RECEIPT_ORDER_CHANGED_ELSEWHERE:
            self = .receiptOrderChangedElsewhere
        }
    }
}

// MARK: - Computed Properties

extension CampaignNotice {

    /// 通知標題；寫入失敗一律是操作失敗，行事曆的問題說明種類
    var title: LocalizedStringResource {
        switch self {
        case .calendarAccessDenied:
            "campaigns.general.label.calendarAccessRequired"

        case .calendarAccessRestricted:
            "campaigns.general.label.calendarUnavailable"

        case .calendarUnavailable:
            "campaigns.reminder.label.noWritableCalendar"

        case .reminderCreationFailed:
            "campaigns.general.label.unableCreateReminder"

        case .autoCloseFailed, .deleteFailed, .oldReminderRemovalFailed,
                .receiptChangeFailed, .receiptOrderChangedElsewhere,
                .reminderEventRemovalFailed, .reminderLinkRemovalFailed,
                .reminderRemovalAfterDeleteFailed, .settlementFailed, .statusChangeFailed:
            "orders.list.label.operationFailed"
        }
    }

    /// 通知內文；只有權限被拒時指向系統設定，其他原因照做也無法解決
    var message: LocalizedStringResource {
        switch self {
        case .statusChangeFailed:
            "campaigns.general.message.campaignStatusUpdateFailed"

        case .settlementFailed:
            "campaigns.general.message.campaignSettlementFailed"

        case .deleteFailed:
            "campaigns.general.message.campaignDeletionFailed"

        case .autoCloseFailed:
            "campaigns.general.message.campaignStatusAutoUpdateFailed"

        case .calendarAccessDenied:
            "campaigns.general.message.allowCalendarAccess"

        case .calendarAccessRestricted:
            "campaigns.general.message.calendarAccessRestricted"

        case .calendarUnavailable:
            "campaigns.general.message.noWritableCalendar"

        case .reminderCreationFailed:
            "campaigns.general.message.reminderCreationFailed"

        case .reminderLinkRemovalFailed:
            "campaigns.general.message.reminderLinkRemovalFailed"

        case .reminderEventRemovalFailed:
            "campaigns.general.message.reminderEventRemovalFailed"

        case .oldReminderRemovalFailed:
            "campaigns.general.message.oldReminderEventRemovalFailed"

        case .reminderRemovalAfterDeleteFailed:
            "campaigns.general.message.deletedCampaignReminderRemovalFailed"

        case .receiptChangeFailed:
            "orders.general.message.receiptStatusUpdateFailed"

        case .receiptOrderChangedElsewhere:
            "orders.general.message.orderChangedElsewhere"
        }
    }

    /// 是否附上前往系統設定的按鈕
    var offersSettings: Bool {
        self == .calendarAccessDenied
    }
}
