//
//  OrderListDeleteConfirmationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderListDeleteConfirmation` 的單元測試，涵蓋對映與確認框的文字
@MainActor
struct OrderListDeleteConfirmationTests {

    // spectra-scenario: interface-consistency / Order deletion confirmation names the customer
    /// 驗證確認框以客戶姓名指出訂單，不含訂單編號，並依 App 語言顯示
    ///
    /// - Parameter scenario: App 語言與逐字的標題、內文
    @Test(
        "刪除確認以客戶姓名指出訂單",
        arguments: [
            TextScenario(
                language: .traditionalChinese,
                title: "刪除訂單",
                message: "刪除「陳美惠」的這筆訂單後無法復原。"
            ),
            TextScenario(
                language: .english,
                title: "Delete Order",
                message: "Deleting this order from “陳美惠” cannot be undone."
            ),
        ]
    )
    func message_共用模組的刪除確認_帶入客戶姓名(scenario: TextScenario) {
        // Given
        let shared = SharedPresentation.orderlist.OrderListDeleteConfirmation(
            orderId: "BL-2604-018",
            customerName: "陳美惠"
        )

        // When
        let confirmation = OrderListDeleteConfirmation(shared)

        // Then
        #expect(confirmation.orderID == "BL-2604-018")
        #expect(scenario.language.resolve(confirmation.title) == scenario.title)
        #expect(scenario.language.resolve(confirmation.message) == scenario.message)
    }
}

// MARK: - Nested Types

extension OrderListDeleteConfirmationTests {

    /// 確認框文字的情境
    struct TextScenario: Sendable {

        /// App 語言
        let language: AppLanguage

        /// 逐字的標題
        let title: String

        /// 逐字的內文
        let message: String
    }
}
