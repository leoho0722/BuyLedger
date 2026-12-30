//
//  SharedAppEnvironmentEventsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Testing

@testable import BuyLedger

/// `SharedAppEnvironmentEvents` 回報環境事件的單元測試
@Suite(.timeLimit(.hangLimit))
struct SharedAppEnvironmentEventsTests {

    /// 驗證只有回到前景時剛好通知一次環境改變
    ///
    /// - Throws: 觀察中斷時丟出錯誤
    @Test("回到前景時通知一次環境改變")
    func observe_回到前景_通知一次() async throws {
        // Given
        let events = SharedAppEnvironmentEvents(
            makeForegroundEvents: { Self.singleEvent() },
            makeSignificantTimeChanges: { AsyncStream { $0.finish() } }
        )
        let emitter = RecordingEnvironmentEventEmitter()

        // When
        try await events.observe(emitter: emitter)
        emitter.finish()
        var count = 0
        for await _ in emitter.events {
            count += 1
        }

        // Then
        #expect(count == 1)
    }

    /// 驗證只有重大時間變更時剛好通知一次環境改變
    ///
    /// - Throws: 觀察中斷時丟出錯誤
    @Test("重大時間變更時通知一次環境改變")
    func observe_重大時間變更_通知一次() async throws {
        // Given
        let events = SharedAppEnvironmentEvents(
            makeForegroundEvents: { AsyncStream { $0.finish() } },
            makeSignificantTimeChanges: { Self.singleEvent() }
        )
        let emitter = RecordingEnvironmentEventEmitter()

        // When
        try await events.observe(emitter: emitter)
        emitter.finish()
        var count = 0
        for await _ in emitter.events {
            count += 1
        }

        // Then
        #expect(count == 1)
    }

    /// 驗證呼叫端取消時立刻返回取消錯誤，來源的訂閱也結束
    @Test("取消後返回取消錯誤，結束來源的訂閱")
    func observe_呼叫端取消_結束訂閱() async {
        // Given
        let subscribed = Signal()
        let terminated = Signal()
        let (timeChanges, timeContinuation) = AsyncStream.makeStream(of: Void.self)
        timeContinuation.onTermination = { _ in terminated.send() }
        let events = KotlinReference(
            SharedAppEnvironmentEvents(
                makeForegroundEvents: { AsyncStream { _ in } },
                makeSignificantTimeChanges: {
                    subscribed.send()
                    return timeChanges
                }
            )
        )
        let task = Task {
            try await events.object.observe(emitter: RecordingEnvironmentEventEmitter())
        }
        await subscribed.wait()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
        await terminated.wait()
    }

    /// 驗證兩個來源都結束時正常返回
    @Test("兩個來源都結束時返回")
    func observe_來源都結束_返回() async {
        // Given
        let events = SharedAppEnvironmentEvents(
            makeForegroundEvents: { AsyncStream { $0.finish() } },
            makeSignificantTimeChanges: { AsyncStream { $0.finish() } }
        )
        var actualError: (any Error)?

        // When
        do {
            try await events.observe(emitter: RecordingEnvironmentEventEmitter())
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == nil)
    }

    /// 驗證建立能力時不訂閱任何來源
    @Test("建立時不訂閱任何來源")
    func init_建立能力_不訂閱() {
        // Given
        let subscriptions = EventLog()

        // When
        _ = SharedAppEnvironmentEvents(
            makeForegroundEvents: {
                subscriptions.append("foreground")
                return AsyncStream { $0.finish() }
            },
            makeSignificantTimeChanges: {
                subscriptions.append("significantTimeChange")
                return AsyncStream { $0.finish() }
            }
        )

        // Then
        #expect(subscriptions.events == [])
    }
}

// MARK: - Private Method

private extension SharedAppEnvironmentEventsTests {

    /// 建立送出一個事件就結束的來源
    ///
    /// - Returns: 只有一個元素的串流
    static func singleEvent() -> AsyncStream<Void> {
        AsyncStream { continuation in
            continuation.yield(())
            continuation.finish()
        }
    }
}
