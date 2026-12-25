//
//  StubAiSummaryGenerator.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 送出測試指定的片段後回報完成的摘要能力，不連網
final class StubAiSummaryGenerator: KotlinBase, SharedCapabilities.AiSummaryGenerator {

    // MARK: - Properties

    /// 收到接收片段的物件時執行
    private let push: Push

    // MARK: - Init

    /// 指定產生摘要時送出的內容
    ///
    /// - Parameter push: 收到接收片段的物件時執行，預設不送出任何內容
    init(push: @escaping Push = { _ in }) {
        self.push = push
        super.init()
    }

    // MARK: - Internal Method

    /// 執行 `push` 後回報完成
    ///
    /// - Parameters:
    ///   - request: 不使用
    ///   - emitter: 接收片段的物件
    /// - Returns: 完成
    func generate(
        request: SharedCapabilities.AiSummaryRequest,
        emitter: any SharedCapabilities.AiSummaryEmitter
    ) async throws -> any SharedCapabilities.AiSummaryResult {
        push(emitter)
        return SharedCapabilities.AiSummaryResult.Completed.shared
    }

    /// 固定表示可以產生摘要
    ///
    /// - Returns: `true`
    func isAvailable() -> Bool {
        true
    }
}

// MARK: - Nested Types

extension StubAiSummaryGenerator {

    /// 產生摘要時執行的動作
    ///
    /// - Parameter emitter: 接收片段的物件
    typealias Push = @Sendable (_ emitter: any SharedCapabilities.AiSummaryEmitter) -> Void
}
