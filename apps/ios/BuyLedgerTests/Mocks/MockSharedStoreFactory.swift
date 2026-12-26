//
//  MockSharedStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 依序建立 `MockSharedStore` 與它的 handle，並一直持有它們
///
/// 持有 handle 讓 `isolated deinit` 不會發生，關閉次數只反映明確的關閉
@MainActor
final class MockSharedStoreFactory {

    // MARK: - Properties

    /// 依建立順序的 Store 替身
    private(set) var stores: [MockSharedStore] = []

    /// 依建立順序的 handle
    private(set) var handles: [Handle] = []
}

// MARK: - Nested Types

extension MockSharedStoreFactory {

    /// 替身使用的 handle 型別
    typealias Handle = SharedStoreHandle<MockSharedStore.ViewState, MockSharedStore.Intent, String>
}

// MARK: - Internal Method

extension MockSharedStoreFactory {

    /// 建立一個新的 Store 替身與它的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        let store = MockSharedStore()
        let handle = SharedStoreHandle(source: store.source)
        stores.append(store)
        handles.append(handle)
        return handle
    }
}
