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

    /// 驗證回到前景與重大時間變更各自送出對應的事件
    @Test("回到前景與重大時間變更各自送出對應的事件")
    func observe_兩種來源_送出對應的事件() async {
        // Given
        let signal = AppForegroundSignal()
        let foregroundSubscribed = Signal()
        let (timeChanges, timeContinuation) = AsyncStream.makeStream(of: Void.self)
        let events = KotlinReference(
            SharedAppEnvironmentEvents(
                makeForegroundEvents: {
                    let stream = signal.events()
                    foregroundSubscribed.send()
                    return stream
                },
                makeSignificantTimeChanges: { timeChanges }
            )
        )
        let emitter = KotlinReference(RecordingEnvironmentEventEmitter())
        var received = emitter.object.events.makeAsyncIterator()
        let task = Task { try await events.object.observe(emitter: emitter.object) }
        await foregroundSubscribed.wait()

        // When
        signal.send()
        let first = await received.next()
        timeContinuation.yield(())
        let second = await received.next()
        task.cancel()

        // Then
        #expect(first == "environmentChanged")
        #expect(second == "environmentChanged")
        await #expect(throws: CancellationError.self) { try await task.value }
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
