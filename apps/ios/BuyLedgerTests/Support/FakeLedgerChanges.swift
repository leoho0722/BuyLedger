//
//  FakeLedgerChanges.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Synchronization

@testable import BuyLedger

/// `LedgerChangeClient` 的替身：由測試推進變更序號，並記下訂閱與取消的次數
final class FakeLedgerChanges: Sendable {

    // MARK: - Properties

    /// 由鎖保護的序號與訂閱者
    private let storage = Mutex(Storage())
}

// MARK: - Nested Types

private extension FakeLedgerChanges {

    /// 鎖保護的內容
    struct Storage {

        /// 目前的變更序號
        var sequence: Int64 = 0

        /// 還沒結束的訂閱
        var continuations: [Int: AsyncStream<Int64>.Continuation] = [:]

        /// 訂閱過的次數
        var subscriptionCount = 0

        /// 被取消的訂閱次數
        var cancellationCount = 0
    }
}

// MARK: - Computed Properties

extension FakeLedgerChanges {

    /// 讀取這個替身的依賴
    var client: LedgerChangeClient {
        LedgerChangeClient(
            changes: {
                self.subscribe()
            },
            currentSequence: {
                self.storage.withLock { $0.sequence }
            }
        )
    }

    /// 訂閱過的次數
    var subscriptionCount: Int {
        storage.withLock { $0.subscriptionCount }
    }

    /// 被取消的訂閱次數
    var cancellationCount: Int {
        storage.withLock { $0.cancellationCount }
    }
}

// MARK: - Internal Method

extension FakeLedgerChanges {

    /// 帳本內容改變：序號加一並通知訂閱者
    func advance() {
        storage.withLock { storage in
            storage.sequence += 1
            for continuation in storage.continuations.values {
                continuation.yield(storage.sequence)
            }
        }
    }

    /// 結束所有訂閱，讓等待中的 effect 完成
    func finish() {
        let continuations = storage.withLock { storage in
            let continuations = Array(storage.continuations.values)
            storage.continuations = [:]
            return continuations
        }
        // 結束會同步呼叫 `onTermination`，不能在鎖內
        for continuation in continuations {
            continuation.finish()
        }
    }
}

// MARK: - Private Method

private extension FakeLedgerChanges {

    /// 建立一個訂閱，先送出目前的序號
    ///
    /// - Returns: 之後在 `advance()` 時收到新序號的串流
    func subscribe() -> AsyncStream<Int64> {
        let (stream, continuation) = AsyncStream.makeStream(
            of: Int64.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        let identifier = storage.withLock { storage in
            storage.subscriptionCount += 1
            storage.continuations[storage.subscriptionCount] = continuation
            continuation.yield(storage.sequence)
            return storage.subscriptionCount
        }
        continuation.onTermination = { termination in
            self.storage.withLock { storage in
                storage.continuations[identifier] = nil
                if case .cancelled = termination {
                    storage.cancellationCount += 1
                }
            }
        }
        return stream
    }
}
