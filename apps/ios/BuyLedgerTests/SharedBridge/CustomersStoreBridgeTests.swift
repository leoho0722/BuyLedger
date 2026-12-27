//
//  CustomersStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用客戶頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct CustomersStoreBridgeTests {

    // spectra-scenario: customer-summary / Aggregate orders by customer
    // spectra-scenario: customer-summary / Aggregate orders by customer / three customers ranked by spend
    // spectra-scenario: swift-export-interop / Exposing a generic store
    /// 驗證建立後是載入中，讀到訂單後的狀態依客戶彙總並依累計消費排列
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("讀到訂單後的狀態依客戶彙總並依累計消費排列")
    func makeCustomersStore_寫入三位客戶的訂單_依消費彙總排序() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await createOrders(
                [
                    makeOrder(id: "1", customerName: "Amy", amount: 300, day: 1),
                    makeOrder(id: "2", customerName: "Amy", amount: 200, day: 5),
                    makeOrder(id: "3", customerName: "Bob", amount: 400, day: 2),
                    makeOrder(id: "4", customerName: "Cara", amount: 100, day: 3),
                ],
                in: environment
            )

            // When
            let facade = environment.object.makeCustomersStore()
            let initialContent = CustomersViewState(
                facade.currentState(),
                reader: .failingOnUnreadable
            ).content
            for try await state in facade.state.asAsyncSequence() {
                if CustomersViewState(state, reader: .failingOnUnreadable).content != .loading {
                    break
                }
            }
            let customers = CustomersViewState(
                facade.currentState(),
                reader: .failingOnUnreadable
            ).customers
            facade.close()

            // Then
            #expect(initialContent == .loading)
            #expect(customers.map(\.name) == ["Amy", "Bob", "Cara"])
            #expect(customers.map(\.orderCount) == [2, 1, 1])
            #expect(customers.map(\.totalSpent) == [500, 400, 100])
            #expect(
                customers.map(\.lastOrderDate) == [
                    Date(timeIntervalSince1970: 1_772_668_800),
                    Date(timeIntervalSince1970: 1_772_409_600),
                    Date(timeIntervalSince1970: 1_772_496_000),
                ]
            )
        }
    }

    // spectra-scenario: customer-summary / Cancelled orders do not count toward spending
    /// 驗證同一位客戶有一筆成立與一筆取消的訂單時，累計消費與筆數只算成立的那一筆
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("取消的訂單寫進共用資料庫後不計入累計消費與筆數")
    func makeCustomersStore_含取消訂單_消費與筆數只算成立的訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await createOrders(
                [
                    makeOrder(id: "1", customerName: "Amy", amount: 300, day: 1),
                    makeOrder(
                        id: "2",
                        customerName: "Amy",
                        amount: 200,
                        day: 2,
                        status: .cancelled
                    ),
                ],
                in: environment
            )

            // When
            let facade = environment.object.makeCustomersStore()
            for try await state in facade.state.asAsyncSequence() {
                if CustomersViewState(state, reader: .failingOnUnreadable).content != .loading {
                    break
                }
            }
            let customers = CustomersViewState(
                facade.currentState(),
                reader: .failingOnUnreadable
            ).customers
            facade.close()

            // Then
            #expect(customers.map(\.name) == ["Amy"])
            #expect(customers.map(\.orderCount) == [1])
            #expect(customers.map(\.totalSpent) == [300])
        }
    }

    /// 驗證同一個 Kotlin 狀態每次讀出都是同一個 Swift 物件；宿主與 `SharedRowCache` 以此略過沒有改變的內容
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("同一個狀態每次讀出都是同一個物件")
    func currentState_同一個狀態_取得同一個物件() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeCustomersStore()
            for try await state in facade.state.asAsyncSequence() {
                if CustomersViewState(state, reader: .failingOnUnreadable).content != .loading {
                    break
                }
            }
            let state = facade.currentState()

            // When
            let stateReadAgain = facade.currentState()
            var receivedState: SharedPresentation.customers.CustomersState?
            for try await element in facade.state.asAsyncSequence() {
                receivedState = element
                break
            }
            facade.close()

            // Then
            #expect(stateReadAgain === state)
            #expect(receivedState === state)
        }
    }

    // spectra-scenario: customer-summary / Orders change while the screen is open
    /// 驗證客戶列顯示中新增訂單時直接換成新的彙總，不回到載入中
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("顯示中新增訂單時直接換成新的彙總")
    func state_顯示中新增訂單_直接換成新的彙總() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await createOrders(
                [
                    makeOrder(id: "1", customerName: "Amy", amount: 500, day: 1),
                    makeOrder(id: "2", customerName: "Bob", amount: 400, day: 2),
                ],
                in: environment
            )
            let facade = environment.object.makeCustomersStore()
            for try await state in facade.state.asAsyncSequence() {
                if CustomersViewState(state, reader: .failingOnUnreadable).content != .loading {
                    break
                }
            }
            var contents: [CustomersViewState.Content] = []

            // When
            try await createOrders(
                [makeOrder(id: "3", customerName: "Bob", amount: 200, day: 3)],
                in: environment
            )
            for try await state in facade.state.asAsyncSequence() {
                let viewState = CustomersViewState(state, reader: .failingOnUnreadable)
                contents.append(viewState.content)
                if viewState.customers.first?.name == "Bob" {
                    break
                }
            }
            let customers = CustomersViewState(
                facade.currentState(),
                reader: .failingOnUnreadable
            ).customers
            facade.close()

            // Then
            #expect(!contents.contains(.loading))
            #expect(customers.map(\.name) == ["Bob", "Amy"])
            #expect(customers.map(\.totalSpent) == [600, 500])
        }
    }

    /// 驗證點客戶後收到輸出通知，輸出只能取走一次，內容是該客戶的訂單
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("點客戶後取得一次前往該客戶訂單的輸出")
    func send_點客戶_取得一次輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeCustomersStore()
            var outputCount: Int64 = 0

            // When
            facade.send(
                intent: SharedPresentation.customers.CustomersIntent.CustomerTapped(name: "Amy")
            )
            for try await count in facade.outputSequence.asAsyncSequence() {
                if count > 0 {
                    outputCount = count
                    break
                }
            }
            let outputs = facade.takeOutputs().map { CustomersViewOutput($0) }
            let remaining = facade.takeOutputs().map { CustomersViewOutput($0) }
            facade.close()

            // Then
            #expect(outputCount == 1)
            #expect(outputs == [.navigate(.ordersOfCustomer(customerName: "Amy"))])
            #expect(remaining == [])
        }
    }

    /// 驗證關閉後丟棄還沒取走的輸出，再送出意圖不改變狀態也沒有輸出
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("關閉後沒有輸出而且送出意圖沒有作用")
    func close_關閉後_沒有輸出而且送出意圖沒有作用() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeCustomersStore()
            for try await state in facade.state.asAsyncSequence() {
                if CustomersViewState(state, reader: .failingOnUnreadable).content != .loading {
                    break
                }
            }
            facade.send(
                intent: SharedPresentation.customers.CustomersIntent.CustomerTapped(name: "Amy")
            )

            // When
            facade.close()
            facade.send(intent: SharedPresentation.customers.CustomersIntent.RetryRequested.shared)
            facade.send(
                intent: SharedPresentation.customers.CustomersIntent.CustomerTapped(name: "Amy")
            )
            let outputs = facade.takeOutputs().map { CustomersViewOutput($0) }
            facade.close()

            // Then
            let viewState = CustomersViewState(facade.currentState(), reader: .failingOnUnreadable)
            #expect(outputs == [])
            #expect(viewState.content == .loaded([], topCustomerLimit: 3))
        }
    }
}

// MARK: - Private Method

private extension CustomersStoreBridgeTests {

    /// 把訂單依序寫進共用資料庫
    ///
    /// - Parameters:
    ///   - orders: 要寫入的訂單
    ///   - environment: 共用物件
    /// - Throws: 寫入失敗時丟出錯誤
    func createOrders(
        _ orders: [LedgerOrder],
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let access = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
        for order in orders {
            try await access.putOrder(order)
        }
    }

    /// 建立只區分客戶、收款金額與日期的訂單
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - customerName: 客戶姓名
    ///   - amount: 收款金額
    ///   - day: 訂單日期在 2026 年 3 月的第幾天，時間是 UTC 零時
    ///   - status: 訂單狀態
    /// - Returns: 訂單
    func makeOrder(
        id: String,
        customerName: String,
        amount: Decimal,
        day: Int,
        status: OrderStatus = .confirmed
    ) -> LedgerOrder {
        LedgerOrder.fixture(
            id: id,
            customer: LedgerCustomer(name: customerName, initials: "XX", tier: .regular),
            status: status,
            date: Date(timeIntervalSince1970: 1_772_323_200 + Double(day - 1) * 86_400),
            chargedAmount: amount
        )
    }
}
