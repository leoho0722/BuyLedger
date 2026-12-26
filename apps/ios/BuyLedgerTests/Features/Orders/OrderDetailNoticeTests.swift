//
//  OrderDetailNoticeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderDetailNotice` 的單元測試，涵蓋共用通知的對映、標題與內文
@MainActor
struct OrderDetailNoticeTests {

    /// 驗證共用模組的每個通知各對映成一種
    @Test("每個通知逐一對映")
    func init_共用模組的每個通知_逐一對映() {
        // Given
        let notices: [SharedPresentation.orderdetail.OrderDetailNotice] = [
            .STATUS_UPDATE_FAILED,
            .DELETE_FAILED,
            .CHANGED_ELSEWHERE,
            .REMOVED_ELSEWHERE,
            .MERGED_STATUS_REJECTED,
        ]

        // When
        let mapped = notices.map { OrderDetailNotice($0) }

        // Then
        #expect(mapped == NoticeScenario.all.map(\.notice))
        #expect(
            notices.count == SharedPresentation.orderdetail.OrderDetailNotice.allCases.count
        )
    }

    /// 驗證每個通知的標題相同，內文說明哪個操作沒有完成
    ///
    /// - Parameter scenario: 通知與預期的內文
    @Test("每個通知的內文說明哪個操作沒有完成", arguments: NoticeScenario.all)
    func message_每個通知_說明沒有完成的操作(scenario: NoticeScenario) {
        // Given
        let language = AppLanguage.traditionalChinese
        let notice = scenario.notice

        // When
        let texts = [notice.title, notice.message].map { language.resolve($0) }

        // Then
        #expect(texts == ["操作失敗", scenario.message])
    }
}

// MARK: - Nested Types

extension OrderDetailNoticeTests {

    /// 一個通知與預期的內文
    struct NoticeScenario: CustomTestStringConvertible {

        /// 要告知使用者的事
        let notice: OrderDetailNotice

        /// 正體中文的內文
        let message: String
    }
}

// MARK: - Computed Properties

extension OrderDetailNoticeTests.NoticeScenario {

    /// 所有通知，順序和共用模組相同
    static var all: [Self] {
        [
            Self(notice: .statusUpdateFailed, message: "訂單狀態更新失敗，請稍後再試。"),
            Self(notice: .deleteFailed, message: "訂單刪除失敗，請稍後再試。"),
            Self(
                notice: .changedElsewhere,
                message: "訂單已在其他地方更新，這次的變更沒有儲存。已顯示最新的內容，請確認後再修改。"
            ),
            Self(notice: .removedElsewhere, message: "訂單已經不存在，這次的變更沒有儲存。"),
            Self(notice: .mergedStatusRejected, message: "訂單狀態更新失敗，請稍後再試。"),
        ]
    }

    /// 顯示在測試結果裡的情境名稱
    var testDescription: String {
        String(describing: notice)
    }
}
