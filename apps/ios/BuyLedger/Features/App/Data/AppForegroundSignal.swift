//
//  AppForegroundSignal.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Synchronization

/// App 回到前景的訊號，由 `AppSession` 送出，和 App 鎖定的回到前景是同一個來源
final class AppForegroundSignal: Sendable {

    // MARK: - Properties

    /// 由鎖保護的訂閱者
    private let registry = Mutex(Registry())

    // MARK: - Internal Method

    /// 通知每個訂閱者 App 回到前景
    func send() {
        let continuations = registry.withLock { Array($0.continuations.values) }
        for continuation in continuations {
            continuation.yield(())
        }
    }

    /// 訂閱之後的前景訊號，返回時已經註冊
    ///
    /// - Returns: 每次回到前景產生一個元素的串流，取消時停止接收
    func events() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream.makeStream(
            of: Void.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        let identifier = registry.withLock { registry in
            let identifier = registry.nextIdentifier
            registry.nextIdentifier += 1
            registry.continuations[identifier] = continuation
            return identifier
        }
        continuation.onTermination = { [weak self] _ in
            self?.registry.withLock { $0.continuations[identifier] = nil }
        }
        return stream
    }
}

// MARK: - Nested Types

private extension AppForegroundSignal {

    /// 目前的訂閱者
    struct Registry {

        /// 下一個訂閱者的編號
        var nextIdentifier = 0

        /// 以編號區分的訂閱者
        var continuations: [Int: AsyncStream<Void>.Continuation] = [:]
    }
}
