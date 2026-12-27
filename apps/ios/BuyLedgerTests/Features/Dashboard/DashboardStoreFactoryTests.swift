//
//  DashboardStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `DashboardStoreFactory` 的單元測試，涵蓋建立的 handle 與 Preview 的固定資料
@MainActor
struct DashboardStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始是載入中
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 一開始是載入中")
    func make_共用資料庫_初始狀態是載入中() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let factory = DashboardStoreFactory.live(environment: environment)

            // When
            let handle = factory.make()

            // Then
            #expect(handle.host.viewState.screenState == .loading)
            #expect(handle.close() == [])
        }
    }

    /// 驗證經宿主送出查看全部訂單的意圖後，handle 交出一次前往訂單清單的輸出
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("查看全部訂單後 handle 交出前往訂單清單的輸出")
    func send_查看全部訂單_交出對映後的輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = DashboardStoreFactory.live(environment: environment).make()
            var outputs: [DashboardViewOutput] = []

            // When
            handle.host.send(SharedPresentation.dashboard.DashboardIntent.AllOrdersTapped.shared)
            handle.deliverOutputs {
                outputs.append($0)
            }

            // Then
            #expect(outputs == [.navigate(.allOrders)])
            #expect(handle.close() == [])
        }
    }

    /// 驗證 Preview 的 handle 顯示固定的總覽統計，送出意圖不產生輸出
    @Test("Preview 的 handle 顯示固定的統計而且沒有輸出")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = DashboardStoreFactory.previewValue.make()

        // When
        handle.host.send(SharedPresentation.dashboard.DashboardIntent.AllOrdersTapped.shared)

        // Then
        #expect(handle.host.viewState == DashboardViewState.sample)
        #expect(handle.close() == [])
    }
}
