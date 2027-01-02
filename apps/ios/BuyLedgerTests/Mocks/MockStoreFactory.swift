//
//  MockStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

/// 各畫面 Store 工廠替身的共同部分，記下建立、意圖與關閉，並交出測試安排的輸出
///
/// 持有 handle 讓 `isolated deinit` 不會發生，關閉次數只反映明確的關閉
@MainActor
class MockStoreFactory<ViewState, Intent, Output> where ViewState: SharedViewState, Intent: SendableMetatype, Output: SendableMetatype {

    // MARK: - Properties

    /// 依建立順序的 handle
    private(set) var handles: [Handle] = []

    /// 各 handle 的關閉次數，順序和 `handles` 相同
    private(set) var closeCounts: [Int] = []

    /// 畫面依序送出的意圖，不分 handle；送出後狀態不會改變
    private(set) var intents: [Intent] = []

    /// 等待取走的輸出，由下一個取走輸出的 handle 全部拿走
    var pendingOutputs: [Output] = []
}

// MARK: - Nested Types

extension MockStoreFactory {

    /// 替身建立的 handle 型別
    typealias Handle = SharedStoreHandle<ViewState, Intent, Output>
}

// MARK: - Internal Method

extension MockStoreFactory {

    /// 建立一個一直顯示同一份內容的 handle
    ///
    /// - Parameter viewState: 顯示的內容
    /// - Returns: 新的 handle
    func makeHandle(showing viewState: ViewState) -> Handle {
        let index = handles.count
        // 宿主以物件辨認狀態有沒有改變，固定回傳同一個物件就不會重新對映
        let state = NSObject()
        let handle = Handle(
            source: SharedStoreSource(
                currentState: { state },
                makeViewState: { _ in viewState },
                send: { [weak self] in self?.intents.append($0) },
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

private extension MockStoreFactory {

    /// 取走全部等待中的輸出
    ///
    /// - Returns: 依發出順序的輸出
    func takeOutputs() -> [Output] {
        defer { pendingOutputs = [] }
        return pendingOutputs
    }
}
