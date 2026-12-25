//
//  RecordingPreferenceChangeEmitter.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 把偏好可能改變的通知轉進串流的接收物件
final class RecordingPreferenceChangeEmitter: KotlinBase,
    SharedCapabilities.PreferenceChangeEmitter {

    // MARK: - Properties

    /// 通知的串流與寫入端
    private let stream = AsyncStream.makeStream(of: Void.self)

    // MARK: - Internal Method

    /// 送出一個元素到 `changes`
    func emit() {
        stream.continuation.yield(())
    }
}

// MARK: - Computed Properties

extension RecordingPreferenceChangeEmitter {

    /// 每次通知送出一個元素
    var changes: AsyncStream<Void> {
        stream.stream
    }
}
