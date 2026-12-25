//
//  SharedStoreHost+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Observation

@testable import BuyLedger

// MARK: - Internal Method

extension SharedStoreHost {

    /// 訂閱狀態，直到畫面的值符合條件
    ///
    /// - Note: 一直不符合時不會返回，測試以時間上限判定失敗
    /// - Parameter isExpected: 判斷畫面的值是否符合
    func waitUntil(_ isExpected: (ViewState) -> Bool) async {
        let observation = Task { await self.observe {} }
        defer { observation.cancel() }
        while !isExpected(viewState) {
            await withCheckedContinuation { continuation in
                withObservationTracking {
                    _ = self.viewState
                } onChange: {
                    // 在改變之前呼叫，恢復之後主執行緒已經換成新的值
                    continuation.resume()
                }
            }
        }
    }

    /// 訂閱輸出的通知，有輸出時取走全部
    ///
    /// - Note: 一直沒有輸出時不會返回，測試以時間上限判定失敗
    /// - Returns: 依發出順序的輸出
    func waitForOutputs() async -> [Output] {
        let arrivals = AsyncStream<Void>.makeStream()
        let observation = Task { await self.observe { arrivals.continuation.yield(()) } }
        defer { observation.cancel() }
        var outputs = takeOutputs()
        var iterator = arrivals.stream.makeAsyncIterator()
        while outputs.isEmpty {
            _ = await iterator.next()
            outputs = takeOutputs()
        }
        return outputs
    }
}
