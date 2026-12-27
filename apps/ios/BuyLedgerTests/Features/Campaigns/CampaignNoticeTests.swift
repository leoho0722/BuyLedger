//
//  CampaignNoticeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignNotice` 的單元測試，涵蓋共用通知的對映、標題、內文與前往設定的按鈕
@MainActor
struct CampaignNoticeTests {

    /// 驗證共用模組的每個通知各對映成一種
    @Test("每個通知逐一對映")
    func init_共用模組的每個通知_逐一對映() {
        // Given
        let notices: [SharedPresentation.campaigns.CampaignNotice] = [
            .STATUS_CHANGE_FAILED,
            .SETTLEMENT_FAILED,
            .DELETE_FAILED,
            .AUTO_CLOSE_FAILED,
            .CALENDAR_ACCESS_DENIED,
            .CALENDAR_ACCESS_RESTRICTED,
            .CALENDAR_UNAVAILABLE,
            .REMINDER_CREATION_FAILED,
            .REMINDER_LINK_REMOVAL_FAILED,
            .REMINDER_EVENT_REMOVAL_FAILED,
            .OLD_REMINDER_REMOVAL_FAILED,
            .REMINDER_REMOVAL_AFTER_DELETE_FAILED,
            .RECEIPT_CHANGE_FAILED,
            .RECEIPT_ORDER_CHANGED_ELSEWHERE,
        ]

        // When
        let mapped = notices.map { CampaignNotice($0) }

        // Then
        #expect(mapped == NoticeScenario.all.map(\.notice))
        #expect(notices.count == SharedPresentation.campaigns.CampaignNotice.allCases.count)
    }

    // spectra-scenario: campaign-write-ordering / Silent failure is not possible
    /// 驗證每個通知的標題與內文說明原因，只有行事曆權限被拒時能前往設定
    ///
    /// - Parameter scenario: 通知與預期的文字
    @Test("每個通知各有標題與內文，只有權限被拒時能前往設定", arguments: NoticeScenario.all)
    func title_每個通知_說明原因並決定能否前往設定(scenario: NoticeScenario) {
        // Given
        let language = AppLanguage.traditionalChinese
        let notice = scenario.notice

        // When
        let texts = [notice.title, notice.message].map { language.resolve($0) }

        // Then
        #expect(texts == [scenario.title, scenario.message])
        #expect(notice.offersSettings == (notice == .calendarAccessDenied))
    }
}

// MARK: - Nested Types

extension CampaignNoticeTests {

    /// 一個通知與預期的文字
    struct NoticeScenario: CustomTestStringConvertible {

        /// 要告知使用者的事
        let notice: CampaignNotice

        /// 正體中文的標題
        let title: String

        /// 正體中文的內文
        let message: String
    }
}

// MARK: - Computed Properties

extension CampaignNoticeTests.NoticeScenario {

    /// 所有通知，順序和上面對映的輸入相同
    static var all: [Self] {
        [
            Self(
                notice: .statusChangeFailed,
                title: "操作失敗",
                message: "開團狀態更新失敗，請稍後再試。"
            ),
            Self(
                notice: .settlementFailed,
                title: "操作失敗",
                message: "結團失敗，請稍後再試。"
            ),
            Self(
                notice: .deleteFailed,
                title: "操作失敗",
                message: "開團刪除失敗，請稍後再試。"
            ),
            Self(
                notice: .autoCloseFailed,
                title: "操作失敗",
                message: "開團狀態自動更新失敗，請稍後再試。"
            ),
            Self(
                notice: .calendarAccessDenied,
                title: "需要行事曆權限",
                message: "請到「設定」開啟行事曆存取權限，才能新增或移除訂購提醒。"
            ),
            Self(
                notice: .calendarAccessRestricted,
                title: "無法使用行事曆",
                message: "這台裝置的行事曆存取受政策限制，暫時無法新增或移除訂購提醒。"
            ),
            Self(
                notice: .calendarUnavailable,
                title: "找不到可寫入的行事曆",
                message: "找不到可寫入的行事曆，請新增或啟用一個可寫入的行事曆後再試。"
            ),
            Self(
                notice: .reminderCreationFailed,
                title: "無法建立訂購提醒",
                message: "訂購提醒建立失敗，請稍後再試。"
            ),
            Self(
                notice: .reminderLinkRemovalFailed,
                title: "操作失敗",
                message: "提醒連結移除失敗，請稍後再試。"
            ),
            Self(
                notice: .reminderEventRemovalFailed,
                title: "操作失敗",
                message: "提醒已關閉，但行事曆上的提醒事件移除失敗，請自行到行事曆刪除。"
            ),
            Self(
                notice: .oldReminderRemovalFailed,
                title: "操作失敗",
                message: "提醒已更新，但舊的行事曆事件移除失敗，請自行到行事曆刪除。"
            ),
            Self(
                notice: .reminderRemovalAfterDeleteFailed,
                title: "操作失敗",
                message: "開團已刪除，但行事曆上的提醒事件移除失敗，請自行到行事曆刪除。"
            ),
            Self(
                notice: .receiptChangeFailed,
                title: "操作失敗",
                message: "收款狀態更新失敗，請稍後再試。"
            ),
            Self(
                notice: .receiptOrderChangedElsewhere,
                title: "操作失敗",
                message: "訂單已在其他地方更新，這次的變更沒有儲存。已顯示最新的內容，請確認後再修改。"
            ),
        ]
    }

    /// 顯示在測試結果裡的情境名稱
    var testDescription: String {
        message
    }
}
