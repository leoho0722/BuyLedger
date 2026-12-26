//
//  RecordingEnvironmentEventEmitter.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 把環境事件的名稱轉進串流的接收物件
final class RecordingEnvironmentEventEmitter: KotlinBase,
    SharedCapabilities.AppEnvironmentEventEmitter {

    // MARK: - Properties

    /// 事件名稱的串流與寫入端
    private let stream = AsyncStream.makeStream(of: String.self)

    // MARK: - Internal Method

    /// 送出事件的名稱到 `events`
    ///
    /// - Parameter event: 收到的事件
    func emit(event: SharedCapabilities.AppEnvironmentEvent) {
        stream.continuation.yield("\(event)")
    }
}

// MARK: - Computed Properties

extension RecordingEnvironmentEventEmitter {

    /// 依收到順序的事件名稱
    var events: AsyncStream<String> {
        stream.stream
    }
}
