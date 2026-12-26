//
//  MockCustomersStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

/// 客戶頁 Store 工廠的替身，記下建立與關閉的次數，並交出測試安排的輸出
///
/// 持有 handle 讓 `isolated deinit` 不會發生，關閉次數只反映明確的關閉
@MainActor
final class MockCustomersStoreFactory {

    // MARK: - Properties

    /// 依建立順序的 handle
    private(set) var handles: [CustomersStoreFactory.Handle] = []

    /// 各 handle 的關閉次數，順序和 `handles` 相同
    private(set) var closeCounts: [Int] = []

    /// 等待取走的輸出，由下一個取走輸出的 handle 全部拿走
    var pendingOutputs: [CustomersViewOutput] = []
}

// MARK: - Computed Properties

extension MockCustomersStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: CustomersStoreFactory {
        CustomersStoreFactory(make: {
            MainActor.assumeIsolated {
                self.makeHandle()
            }
        })
    }
}

// MARK: - Internal Method

extension MockCustomersStoreFactory {

    /// 建立一個停在載入中的 handle，送出意圖沒有作用
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> CustomersStoreFactory.Handle {
        let index = handles.count
        // 宿主以物件辨認狀態有沒有改變，固定回傳同一個物件就不會重新對映
        let state = NSObject()
        let handle = SharedStoreHandle(
            source: CustomersStoreFactory.Source(
                currentState: { state },
                makeViewState: { _ in CustomersViewState(content: .loading) },
                send: { _ in },
                takeOutputs: { [weak self] in self?.takeOutputs() ?? [] },
                observeState: { _ in },
                observeOutputs: { _ in },
                close: { [weak self] in self?.closeCounts[index] += 1 }
            )
        )
        handles.append(handle)
        closeCounts.append(0)
        return handle
    }
}

// MARK: - Private Method

private extension MockCustomersStoreFactory {

    /// 取走全部等待中的輸出
    ///
    /// - Returns: 依發出順序的輸出
    func takeOutputs() -> [CustomersViewOutput] {
        defer { pendingOutputs = [] }
        return pendingOutputs
    }
}
