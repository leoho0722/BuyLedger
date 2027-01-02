//
//  MockScreenStores.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 一種畫面的 Store 工廠替身，記下每次建立時的要求與建立出來的 Store 替身
@MainActor
final class MockScreenStores<ViewState, Intent, Output, Request> where ViewState: SharedViewState, Intent: SendableMetatype, Output: SendableMetatype {

    // MARK: - Properties

    /// 新建立的 Store 一開始顯示的內容
    var initialViewState: ViewState

    /// 依建立順序，建立時收到的要求
    private(set) var requests: [Request] = []

    /// 依建立順序的 Store 替身
    private(set) var stores: [Store] = []

    // MARK: - Init

    /// 建立還沒有任何 Store 的工廠
    ///
    /// - Parameters:
    ///   - handle: 這種畫面的 handle 型別，用來決定其他型別
    ///   - request: 建立時收到的要求型別；不需要參數的畫面傳 `Void`
    ///   - initialViewState: 新建立的 Store 一開始顯示的內容
    init(
        _ handle: SharedStoreHandle<ViewState, Intent, Output>.Type,
        request: Request.Type,
        initialViewState: ViewState
    ) {
        self.initialViewState = initialViewState
    }
}

// MARK: - Nested Types

extension MockScreenStores {

    /// 這種畫面的 Store 替身
    typealias Store = MockScreenStore<ViewState, Intent, Output>
}

// MARK: - Computed Properties

extension MockScreenStores {

    /// 各 Store 的關閉次數，依建立順序
    var closeCounts: [Int] {
        stores.map(\.closeCount)
    }
}

// MARK: - Internal Method

extension MockScreenStores {

    /// 建立一個新的 Store 替身
    ///
    /// - Parameter request: 建立時的要求
    /// - Returns: 接到新替身的 handle
    func makeHandle(for request: Request) -> Store.Handle {
        let store = Store(viewState: initialViewState)
        requests.append(request)
        stores.append(store)
        return store.handle
    }
}
