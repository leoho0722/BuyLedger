//
//  PendingWorkCounter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Synchronization

/// 計算還沒結束的工作，並等到全部結束
final class PendingWorkCounter: Sendable {

    // MARK: - Properties

    /// 由鎖保護的數量與等待者
    private let lockedState = Mutex(State())
}

// MARK: - Nested Types

private extension PendingWorkCounter {

    /// 由鎖保護的數量與等待者
    struct State {

        /// 還沒結束的工作數量
        var count = 0

        /// 等待全部結束的呼叫端
        var waiters: [CheckedContinuation<Void, Never>] = []

        /// 沒有還沒結束的工作時，取出全部的等待者
        ///
        /// - Returns: 可以繼續的等待者；還有工作時是空的
        mutating func takeWaitersIfIdle() -> [CheckedContinuation<Void, Never>] {
            guard count == 0 else {
                return []
            }

            let idleWaiters = waiters
            waiters = []
            return idleWaiters
        }
    }
}

// MARK: - Internal Method

extension PendingWorkCounter {

    /// 開始一件工作，結束時要呼叫一次 `end()`
    func begin() {
        lockedState.withLock { $0.count += 1 }
    }

    /// 結束一件工作；最後一件結束時，讓等待的呼叫端繼續
    func end() {
        let waiters = lockedState.withLock { state in
            state.count -= 1
            return state.takeWaitersIfIdle()
        }
        for waiter in waiters {
            waiter.resume()
        }
    }

    /// 等到沒有還沒結束的工作
    func waitUntilIdle() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let waiters = lockedState.withLock { state in
                state.waiters.append(continuation)
                return state.takeWaitersIfIdle()
            }
            for waiter in waiters {
                waiter.resume()
            }
        }
    }
}
