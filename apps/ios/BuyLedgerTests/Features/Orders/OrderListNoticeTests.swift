//
//  OrderListNoticeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderListNotice` 的單元測試，涵蓋共用通知的對映、標題與內文
@MainActor
struct OrderListNoticeTests {

    /// 驗證共用模組的每個通知各對映成一種
    @Test("每個通知逐一對映")
    func init_共用模組的每個通知_逐一對映() {
        // Given
        let notices: [SharedPresentation.orderlist.OrderListNotice] = [
            .MERGED_STATUS_REJECTED,
            .STATUS_UPDATE_FAILED,
            .BATCH_STATUS_UPDATE_FAILED,
            .DELETE_FAILED,
            .CHANGED_ELSEWHERE,
            .NO_LONGER_EXISTS,
        ]

        // When
        let mapped = notices.map { OrderListNotice($0) }

        // Then
        #expect(mapped == NoticeScenario.all.map(\.notice))
        #expect(notices.count == SharedPresentation.orderlist.OrderListNotice.allCases.count)
    }

    /// 驗證每個通知的標題相同，內文說明哪個操作沒有完成，並依 App 語言顯示
    ///
    /// - Parameter scenario: 通知與兩種語言的內文
    @Test("每個通知的內文說明哪個操作沒有完成", arguments: NoticeScenario.all)
    func message_每個通知_依語言說明沒有完成的操作(scenario: NoticeScenario) {
        // Given
        let notice = scenario.notice

        // When
        let chinese = [notice.title, notice.message].map {
            AppLanguage.traditionalChinese.resolve($0)
        }
        let english = [notice.title, notice.message].map {
            AppLanguage.english.resolve($0)
        }

        // Then
        #expect(chinese == ["操作失敗", scenario.chineseMessage])
        #expect(english == ["Operation Failed", scenario.englishMessage])
    }
}

// MARK: - Nested Types

extension OrderListNoticeTests {

    /// 一個通知與預期的內文
    struct NoticeScenario: CustomTestStringConvertible, Sendable {

        /// 要告知使用者的事
        let notice: OrderListNotice

        /// 正體中文的內文
        let chineseMessage: String

        /// 英文的內文
        let englishMessage: String
    }
}

// MARK: - Computed Properties

extension OrderListNoticeTests.NoticeScenario {

    /// 所有通知，順序和共用模組相同
    static var all: [Self] {
        [
            Self(
                notice: .mergedStatusRejected,
                chineseMessage: "訂單狀態更新失敗，請稍後再試。",
                englishMessage: "The order status could not be updated. Try again later."
            ),
            Self(
                notice: .statusUpdateFailed,
                chineseMessage: "訂單狀態更新失敗，請稍後再試。",
                englishMessage: "The order status could not be updated. Try again later."
            ),
            Self(
                notice: .batchStatusUpdateFailed,
                chineseMessage: "批次更新狀態失敗，請稍後再試。",
                englishMessage: "The batch status update failed. Try again later."
            ),
            Self(
                notice: .deleteFailed,
                chineseMessage: "訂單刪除失敗，請稍後再試。",
                englishMessage: "The order could not be deleted. Try again later."
            ),
            Self(
                notice: .changedElsewhere,
                chineseMessage: "訂單已在其他地方更新，這次的變更沒有儲存。已顯示最新的內容，請確認後再修改。",
                englishMessage: """
                    The order was updated elsewhere, so this change was not saved. \
                    The latest content is now shown.
                    """
            ),
            Self(
                notice: .noLongerExists,
                chineseMessage: "訂單已經不存在，這次的變更沒有儲存。",
                englishMessage: "The order no longer exists, so this change was not saved."
            ),
        ]
    }

    /// 顯示在測試結果裡的情境名稱
    var testDescription: String {
        String(describing: notice)
    }
}
