//
//  RecordingAiSummaryEmitter.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 依序記下摘要片段的接收物件
final class RecordingAiSummaryEmitter: KotlinBase, SharedCapabilities.AiSummaryEmitter {

    // MARK: - Properties

    /// 依收到順序的片段
    private let chunks = EventLog()

    /// 收到第一個片段時送出
    let firstChunk = Signal()

    // MARK: - Internal Method

    /// 記下一個片段
    ///
    /// - Parameter chunk: 摘要的一段文字
    func emit(chunk: String) {
        chunks.append(chunk)
        firstChunk.send()
    }
}

// MARK: - Computed Properties

extension RecordingAiSummaryEmitter {

    /// 目前收到的片段
    var received: [String] {
        chunks.events
    }
}
