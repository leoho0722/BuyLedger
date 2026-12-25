//
//  LedgerSeedBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedDebugSupport
import Foundation
import Testing

@testable import BuyLedger

#if DEBUG

/// 從 Swift 把 UI 測試的種子寫進共用資料庫的單元測試
struct LedgerSeedBridgeTests {

    /// 驗證寫入種子之後讀得到訂單，同一個資料庫再寫入另一組時保留原本的內容
    ///
    /// - Throws: 建立資料庫、寫入種子或讀取訂單失敗時丟出錯誤
    @Test("寫入種子之後讀得到訂單，再寫一次不改變內容")
    func seedLedger_寫入兩次_保留第一次的內容() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service

            // When
            let first = try await seedLedger(
                environment: environment.object,
                profile: .MINIMAL_ORDERS
            )
            let second = try await seedLedger(
                environment: environment.object,
                profile: .FULL_ORDERS
            )

            // Then
            guard case .seeded = first.sealedType(),
                  case .alreadySeeded = second.sealedType() else {
                Issue.record("寫入種子的結果不是預期的種類")
                return
            }
            #expect(
                try await service.fetchOrders().map(\.id).sorted() == [
                    "UITEST-MIN-001",
                    "UITEST-MIN-002",
                    "UITEST-MIN-003",
                ]
            )
        }
    }
}

#endif
