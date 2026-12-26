//
//  OrderServiceMergeFailureMappingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderService` 的單元測試，涵蓋資料庫替身回報寫入錯誤時合併入口保留錯誤包裝
struct OrderServiceMergeFailureMappingTests {

    /// 驗證資料庫替身在合併寫入後回報持久層錯誤時，Service 保留錯誤與底層說明，且交易不落盤
    ///
    /// - Throws: 種子寫入或訂單讀取失敗時丟出 `.saveFailed(underlying:)` 或
    ///   `.fetchFailed(underlying:)`；未取得預期錯誤或來源訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func mergeOrders_資料庫回報讀取錯誤_保留持久層錯誤包裝() async throws {
        // Given
        let source = OrderServiceTestSupport.makeOrder(id: "ORDER-MERGE-FAIL-SOURCE")
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        try await OrderServiceTestSupport.seed([source], database: database)
        let mock = MockBuyLedgerDatabase(database: database)
        let underlyingError = TestErrors.makeUnderlyingError(message: "來源查詢失敗")
        mock.mode = .writeFailureAfterBody(
            error: OrderError.storage(.fetchFailed(underlying: underlyingError))
        )
        let service = OrderServiceTestSupport.makeService(database: mock)
        var actualError: OrderError?

        // When
        do {
            try await service.mergeOrders(
                OrderServiceTestSupport.makeOrder(id: "ORDER-MERGE-FAIL-RESULT"),
                [source]
            )
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualFailureDescription: String?
        switch error {
        case .storage(.fetchFailed(let underlying)):
            actualFailureDescription = underlying.localizedDescription

        case .identifierCollision, .conflict, .statusConflict, .mergeSourcesChanged,
            .storage(.saveFailed), .storage(.containerCreationFailed):
            actualFailureDescription = nil
        }
        let failureDescription = try #require(actualFailureDescription)
        #expect(failureDescription == "來源查詢失敗")
        let stored = try await service.fetchOrders()
        #expect(stored.map(\.id) == [source.id])
        let storedSource = try #require(stored.first)
        #expect(storedSource.status == source.status)
    }
}
