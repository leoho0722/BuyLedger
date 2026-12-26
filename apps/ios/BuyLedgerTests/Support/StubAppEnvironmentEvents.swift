//
//  StubAppEnvironmentEvents.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 送出測試指定的事件後返回的環境事件能力
final class StubAppEnvironmentEvents: KotlinBase, SharedCapabilities.AppEnvironmentEvents {

    // MARK: - Properties

    /// 開始觀察時執行
    private let push: Push

    // MARK: - Init

    /// 指定開始觀察時送出的事件
    ///
    /// - Parameter push: 開始觀察時執行，預設不送出任何事件
    init(push: @escaping Push = { _ in }) {
        self.push = push
        super.init()
    }

    // MARK: - Internal Method

    /// 執行 `push` 後返回
    ///
    /// - Parameter emitter: 接收事件的物件
    func observe(emitter: any SharedCapabilities.AppEnvironmentEventEmitter) async throws {
        push(emitter)
    }
}

// MARK: - Nested Types

extension StubAppEnvironmentEvents {

    /// 開始觀察時執行的動作
    ///
    /// - Parameter emitter: 接收事件的物件
    typealias Push = @Sendable (
        _ emitter: any SharedCapabilities.AppEnvironmentEventEmitter
    ) -> Void
}
