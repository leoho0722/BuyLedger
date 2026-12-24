//
//  CustomersStoreParityTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// 客戶清單的對照測試：`customer-rows` 的訂單寫進共用資料庫，經客戶頁的共用 Store 讀出
///
/// - Note: 讀取沒有結果時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CustomersStoreParityTests {

    // spectra-scenario: financial-formula-parity / Two customers with the same total
    // spectra-scenario: financial-formula-parity / Two customers with equal totals on iOS
    // spectra-scenario: customer-summary / Customers with equal total spent are ordered by name
    // spectra-scenario: customer-summary / A customer with only cancelled orders stays visible
    // spectra-scenario: customer-summary / Merged orders are not double counted
    /// 驗證對照檔每個案例經共用資料庫讀出的客戶列，順序 (含同分) 與數值都和對照檔相同
    ///
    /// - Throws: 讀取對照檔、建立資料庫或寫入訂單失敗時丟出錯誤
    @Test("對照檔每個案例讀出的客戶列，順序與數值都相同")
    func makeCustomersStore_對照檔的訂單_客戶列和對照檔相同() async throws {
        // Given
        let fixture = try loadFixture()
        try #require(fixture.subject == "customer-rows")
        try #require(!fixture.cases.isEmpty)

        for parityCase in fixture.cases {
            let caseName = parityCase.name
            let orders = parityCase.input.orders
            let expected = parityCase.expected.rows.map(\.summary)
            try await SharedLedgerTestSupport.withLedger { @MainActor environment in
                let service = SharedOrderAdapter(
                    environment: environment,
                    makeUUID: { UUID() }
                ).service
                for order in orders {
                    try await service.createOrder(order.ledgerOrder)
                }

                // When
                let customers = try await loadedCustomers(in: environment)

                // Then
                #expect(customers == expected, "\(caseName)")
            }
        }
    }
}

// MARK: - Nested Types

private extension CustomersStoreParityTests {

    /// 一個案例的輸入
    struct Input: Decodable, Sendable {

        /// 全部訂單
        let orders: [ParityOrder]
    }

    /// 一個案例的預期結果
    struct Expected: Decodable, Sendable {

        /// 依顯示順序的客戶列
        let rows: [Row]
    }

    /// 對照檔內一位客戶的彙總
    struct Row: Decodable, Sendable {

        /// 姓名縮寫
        let initials: String

        /// 最近一筆訂單的日期
        let lastOrderDateEpochMillis: EpochMilliseconds

        /// 客戶姓名
        let name: String

        /// 計入營收的訂單筆數
        let orderCount: Int

        /// 客戶分級
        let tier: CustomerTier

        /// 累計消費
        let totalSpent: CanonicalDecimal
    }
}

private extension CustomersStoreParityTests.Row {

    /// 對照檔的這一列在畫面上應有的值
    var summary: CustomerSummary {
        CustomerSummary(
            name: name,
            initials: initials,
            tier: tier,
            orderCount: orderCount,
            totalSpent: totalSpent.value,
            lastOrderDate: lastOrderDateEpochMillis.date
        )
    }
}

// MARK: - Private Method

private extension CustomersStoreParityTests {

    /// 讀出提交的 `customer-rows` 對照檔
    ///
    /// - Returns: 對照檔的內容
    /// - Throws: 檔案讀不到或內容和型別不符時丟出錯誤
    func loadFixture() throws -> ParityFixture<Input, Expected> {
        let url = TestPaths.iosRoot
            .appending(path: "../../shared/fixtures/parity/customer-rows.json")
            .standardized
        return try JSONDecoder().decode(
            ParityFixture<Input, Expected>.self,
            from: Data(contentsOf: url)
        )
    }

    /// 建立客戶頁的共用 Store，等到讀取有結果後取出客戶列
    ///
    /// - Parameter environment: 已寫入訂單的共用物件
    /// - Returns: 客戶列；讀取失敗時是 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    func loadedCustomers(
        in environment: KotlinReference<SharedEnvironment>
    ) async throws -> [CustomerSummary]? {
        let facade = environment.object.makeCustomersStore()
        defer { facade.close() }
        for try await state in facade.state.asAsyncSequence() {
            switch CustomersViewState(state).content {
            case .loading:
                continue

            case .failed:
                return nil

            case .loaded(let customers):
                return customers
            }
        }
        return nil
    }
}
