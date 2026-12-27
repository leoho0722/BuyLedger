//
//  CustomersStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `CustomersStoreFactory` 的單元測試，涵蓋建立的 handle 與 Preview 的固定資料
@MainActor
struct CustomersStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始是載入中
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 一開始是載入中")
    func make_共用資料庫_初始狀態是載入中() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let factory = CustomersStoreFactory.live(environment: environment)

            // When
            let handle = factory.make()

            // Then
            #expect(handle.host.viewState.screenState == .loading)
            #expect(handle.close() == [])
        }
    }

    /// 驗證經宿主送出點選客戶的意圖後，handle 交出一次前往該客戶訂單的輸出
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("點客戶後 handle 交出前往該客戶訂單的輸出")
    func send_點客戶_交出對映後的輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = CustomersStoreFactory.live(environment: environment).make()
            var outputs: [CustomersViewOutput] = []

            // When
            handle.host.send(
                SharedPresentation.customers.CustomersIntent.CustomerTapped(name: "Amy")
            )
            handle.deliverOutputs {
                outputs.append($0)
            }

            // Then
            #expect(outputs == [.navigate(.ordersOfCustomer(customerName: "Amy"))])
            #expect(handle.close() == [])
        }
    }

    /// 驗證 Preview 的 handle 顯示固定的客戶清單，送出意圖不產生輸出
    @Test("Preview 的 handle 顯示固定清單而且沒有輸出")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = CustomersStoreFactory.previewValue.make()

        // When
        handle.host.send(
            SharedPresentation.customers.CustomersIntent.CustomerTapped(name: "陳小美")
        )

        // Then
        #expect(handle.host.viewState == CustomersViewState.sample)
        #expect(handle.close() == [])
    }
}
