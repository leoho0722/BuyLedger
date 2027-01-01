//
//  LaunchConfigurationSignal.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Synchronization

/// 啟動設定已經執行完的訊號，資料遷移等到它才開始準備
///
/// 遷移一開始就可能回報摘要，要在 Firebase 初始化之後才送得出去；先後由等待這個訊號保證，不靠兩件事發生的時間
final class LaunchConfigurationSignal: Sendable {

    // MARK: - Properties

    /// 由鎖保護的狀態
    private let lockedState = Mutex(State.pending(waiters: []))
}

// MARK: - Nested Types

private extension LaunchConfigurationSignal {

    /// 由鎖保護的狀態
    enum State {

        /// 啟動設定還沒執行完
        ///
        /// - Parameter waiters: 還在等待的呼叫端，各自的串流在執行完時結束
        case pending(waiters: [AsyncStream<Never>.Continuation])

        /// 啟動設定已經執行完
        case completed
    }
}

// MARK: - Internal Method

extension LaunchConfigurationSignal {

    /// 記為執行完並放行所有等待的呼叫端；之後的等待立刻返回
    func complete() {
        let waiters = lockedState.withLock { state -> [AsyncStream<Never>.Continuation] in
            guard case .pending(let waiters) = state else {
                return []
            }
            state = .completed
            return waiters
        }
        for waiter in waiters {
            waiter.finish()
        }
    }

    /// 等到啟動設定執行完；所在的工作被取消時也會返回，呼叫端要自己檢查
    func wait() async {
        let (stream, continuation) = AsyncStream.makeStream(of: Never.self)
        lockedState.withLock { state in
            switch state {
            case .pending(let waiters):
                state = .pending(waiters: waiters + [continuation])

            case .completed:
                continuation.finish()
            }
        }
        for await _ in stream {}
    }
}
