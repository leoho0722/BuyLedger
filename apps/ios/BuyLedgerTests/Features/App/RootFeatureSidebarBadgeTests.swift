//
//  RootFeatureSidebarBadgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，涵蓋側邊欄「訂單」分頁的進行中筆數
struct RootFeatureSidebarBadgeTests {

    /// 驗證十個訂單狀態各一筆時，進行中筆數只計入已確認、已採購、運送中、部分到貨與已到貨共五筆
    @Test
    func activeOrderCount_十個訂單狀態各一筆_回傳五筆進行中訂單() {
        // Given
        let state = makeState(statuses: OrderStatus.allCases)

        // When
        let activeOrderCount = state.activeOrderCount

        // Then
        #expect(activeOrderCount == 5)
    }

    /// 驗證沒有任何進行中狀態的訂單時，進行中筆數為零
    @Test
    func activeOrderCount_沒有進行中狀態的訂單_回傳零() {
        // Given
        let state = makeState(statuses: [.quoting, .delivered, .pickedUp, .cancelled, .merged])

        // When
        let activeOrderCount = state.activeOrderCount

        // Then
        #expect(activeOrderCount == 0)
    }
}

// MARK: - Private Method

private extension RootFeatureSidebarBadgeTests {

    /// 建立帶入指定訂單的根狀態，每個指定狀態各一筆訂單，識別值依狀態原始值區分
    ///
    /// - Parameter statuses: 要建立訂單的狀態清單
    /// - Returns: 以隔離儲存建立、帶入指定訂單的根狀態
    func makeState(statuses: [OrderStatus]) -> RootFeature.State {
        let orders = statuses.map {
            LedgerOrder.fixture(id: "BL-\($0.rawValue)", status: $0)
        }
        return RootFeatureTestSupport.makeIsolatedRootState {
            let state = RootFeature.State()
            state.orders.$orders.withLock {
                $0 = orders
            }
            return state
        }
    }
}
