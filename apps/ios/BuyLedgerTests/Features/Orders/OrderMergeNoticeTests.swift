//
//  OrderMergeNoticeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderMergeNotice` 的單元測試，涵蓋共用通知的對映與內文
@MainActor
struct OrderMergeNoticeTests {

    /// 驗證共用模組的每個通知各對映成一種
    @Test("每個通知逐一對映")
    func init_共用模組的每個通知_逐一對映() {
        // Given
        let notices: [SharedPresentation.ordermerge.OrderMergeNotice] = [
            .LOAD_FAILED,
            .SOURCES_CHANGED,
        ]

        // When
        let mapped = notices.map { OrderMergeNotice($0) }

        // Then
        #expect(mapped == [.loadFailed, .sourcesChanged])
        #expect(notices.count == SharedPresentation.ordermerge.OrderMergeNotice.allCases.count)
    }

    /// 驗證每個通知的內文說明不能繼續的原因
    ///
    /// - Parameters:
    ///   - notice: 要告知使用者的事
    ///   - expected: 正體中文的內文
    @Test(
        "每個通知的內文說明不能繼續的原因",
        arguments: zip(
            [OrderMergeNotice.loadFailed, .sourcesChanged],
            [
                "訂單載入失敗，請稍後再試。",
                "要合併的訂單已在別處變更或刪除，無法合併。請重新選擇。",
            ]
        )
    )
    func message_每個通知_說明不能繼續的原因(notice: OrderMergeNotice, expected: String) {
        // Given
        let language = AppLanguage.traditionalChinese

        // When
        let text = language.resolve(notice.message)

        // Then
        #expect(text == expected)
    }
}
