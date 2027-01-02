//
//  OrderStatusSharedCoreModelTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import Testing

@testable import BuyLedger

/// 共用模組的訂單狀態對映成 `OrderStatus` 的單元測試
struct OrderStatusSharedCoreModelTests {

    /// 驗證共用模組的每個狀態依宣告順序各對映成一個狀態，沒有遺漏或重複
    @Test("共用模組的每個訂單狀態各對映成一個狀態")
    func init_共用模組的每個狀態_依序對映() {
        // Given
        let sharedStatuses = SharedCoreModel.OrderStatus.allCases

        // When
        let statuses = sharedStatuses.map { OrderStatus($0) }

        // Then
        #expect(
            statuses == [
                .quoting,
                .confirmed,
                .purchased,
                .shipping,
                .partiallyArrived,
                .arrived,
                .delivered,
                .pickedUp,
                .cancelled,
                .merged,
            ]
        )
    }
}
