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
    private let stream = AsyncStream.makeStream(of: String.self)

    // MARK: - Internal Method

    /// 收到環境改變時送出一個元素到 `events`
    func environmentChanged() {
        stream.continuation.yield("environmentChanged")
    }
}

// MARK: - Computed Properties

extension RecordingEnvironmentEventEmitter {

    /// 依收到順序的通知
    var events: AsyncStream<String> {
        stream.stream
    }
}
