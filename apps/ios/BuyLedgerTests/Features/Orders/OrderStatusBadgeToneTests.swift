//
//  OrderStatusBadgeToneTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/10.
//

import LeoKit
import Testing

@testable import BuyLedger

/// `LKBadgeTone.init(_:)` 對應訂單狀態的單元測試，逐一核對各狀態的語意色調
///
/// - Note: 依 interface-consistency 規格，已採購屬進行中，不使用警示色
/// - Note: 需要注意的狀態保留警示色
struct OrderStatusBadgeToneTests {

    // spectra-scenario: interface-consistency / Purchased status reads as progress, not warning
    // spectra-scenario: interface-consistency / Statuses genuinely needing attention keep the warning color
    /// 驗證各訂單狀態的語意色調 (如 `cancelled` 為 `danger`)
    ///
    /// - Parameter testCase: 訂單狀態與預期語意色調
    @Test("各訂單狀態對應的語意色調", arguments: [
        StatusToneCase(status: .quoting, tone: .brand),
        StatusToneCase(status: .confirmed, tone: .brand),
        StatusToneCase(status: .purchased, tone: .brand),
        StatusToneCase(status: .shipping, tone: .brand),
        StatusToneCase(status: .partiallyArrived, tone: .warning),
        StatusToneCase(status: .arrived, tone: .brand),
        StatusToneCase(status: .delivered, tone: .success),
        StatusToneCase(status: .pickedUp, tone: .success),
        StatusToneCase(status: .cancelled, tone: .danger),
        StatusToneCase(status: .merged, tone: .neutral),
    ])
    func init_各訂單狀態_對應語意色調(testCase: StatusToneCase) {
        // Given
        let status = testCase.status

        // When
        let actualTone = LKBadgeTone(status)

        // Then
        #expect(actualTone == testCase.tone)
    }
}

// MARK: - Nested Types

extension OrderStatusBadgeToneTests {

    /// 訂單狀態與色調的對應
    struct StatusToneCase: Sendable {

        /// 要查詢色調的訂單狀態
        let status: OrderStatus

        /// 預期的語意色調
        let tone: LKBadgeTone
    }
}
