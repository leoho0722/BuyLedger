//
//  RecordingEnvironmentEventEmitter.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 把環境改變的通知轉進串流的接收物件
final class RecordingEnvironmentEventEmitter: KotlinBase,
    SharedCapabilities.AppEnvironmentEventEmitter {

    // MARK: - Properties

    /// 通知的串流與寫入端
    private let stream = AsyncStream.makeStream(of: Void.self)

    // MARK: - Internal Method

    /// 收到環境改變時送出一個元素到 `events`
    func emit() {
        stream.continuation.yield(())
    }

    /// 結束 `events`，之後可以讀出收到的全部通知
    func finish() {
        stream.continuation.finish()
    }
}

// MARK: - Computed Properties

extension RecordingEnvironmentEventEmitter {

    /// 依收到順序的通知
    var events: AsyncStream<Void> {
        stream.stream
    }
}
