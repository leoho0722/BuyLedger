//
//  SwiftExportCoroutineTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerShared
import BuyLedgerSharedInteropProbe
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// 共用函式與串流在 Swift 的例外、取消與併發行為
///
/// - Note: 結果記錄在 `shared/README.md` 的「Swift Export 互通實測」；取消沒有傳到 Kotlin 時，
///   測試在時間上限記錄失敗，但不會結束，要手動停止或等 CI 的時限
@Suite(.timeLimit(.minutes(1)))
struct SwiftExportCoroutineTests {

    /// 驗證 `suspend` 函式拋出的例外成為 Swift 錯誤，內容是例外的訊息
    @Test
    func suspendThrow_Kotlin拋出例外_Swift收到帶有訊息的錯誤() async {
        // Given
        let probe = makeCoroutineProbe()

        // When
        let error = await #expect(throws: (any Error).self) {
            try await probe.fail(message: "失敗原因")
        }

        // Then
        #expect(error.map { String(describing: $0) } == "失敗原因")
    }

    /// 驗證串流中途拋出例外時，Swift 先收到已送出的值，再收到錯誤
    @Test
    func flowThrow_串流中途拋出例外_先收到值再收到錯誤() async {
        // Given
        let probe = makeCoroutineProbe()
        var received: [Int32] = []
        var failure: (any Error)?

        // When
        do {
            for try await value in probe.failingFlow(message: "失敗原因").asAsyncSequence() {
                received.append(value)
            }
        } catch {
            failure = error
        }

        // Then
        #expect(received == [1])
        #expect(failure.map { String(describing: $0) } == "失敗原因")
    }

    // spectra-scenario: swift-export-interop / A shared suspending call is cancelled
    /// 驗證取消 Swift 的 `Task` 時，呼叫端收到 `CancellationError`，Kotlin 的 coroutine 也收到取消
    @Test
    func taskCancel_取消等待中的呼叫_兩端都結束() async throws {
        // Given
        let probe = KotlinReference(makeCoroutineProbe())
        let task = Task { try await probe.object.waitUntilCancelled() }
        try await probe.object.awaitWaitingStarted()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
        try await probe.object.awaitWaitingStopped()
    }

    /// 驗證 Swift 離開迴圈後，Kotlin 端停止收集
    @Test
    func flowCancel_中途離開迴圈_Kotlin停止收集() async throws {
        // Given
        let probe = KotlinReference(makeCoroutineProbe())
        var received: [Int32] = []

        // When
        for try await value in probe.object.ticks().asAsyncSequence() {
            received.append(value)
            if received.count == 3 { break }
        }

        // Then
        #expect(received == [0, 1, 2])
        try await probe.object.awaitTicksStopped()
    }

    /// 驗證離開迴圈後重新收集，會從還沒收到的值接續，順序不變
    @Test
    func flowResume_離開迴圈後重新收集_收到其餘的值() async throws {
        // Given
        let probe = makeCoroutineProbe()
        probe.sendOutputs(first: 1, last: 10)
        var received: [Int32] = []
        var remaining: [Int32] = []

        // When
        for try await value in probe.outputs().asAsyncSequence() {
            received.append(value)
            if received.count == 3 { break }
        }
        probe.finishOutputs()
        for try await value in probe.outputs().asAsyncSequence() {
            remaining.append(value)
        }

        // Then
        #expect(received == [1, 2, 3])
        #expect(remaining == [4, 5, 6, 7, 8, 9, 10])
    }

    // spectra-scenario: swift-export-interop / A Swift service captures a shared repository
    /// 驗證 `@Sendable` 閉包可以經 ``KotlinReference`` 使用 Kotlin 物件
    @Test
    func sendable_經包裝捕捉_可以在其他Task使用() async {
        // Given
        let probe = KotlinReference(makeValueProbe())
        let echo: @Sendable (String) -> String = { probe.object.echo(text: $0) }

        // When
        let result = await Task { echo("內容") }.value

        // Then
        #expect(result == "內容")
    }

    // spectra-scenario: swift-export-interop / Exposing the state of a screen to Swift
    /// 驗證 `StateFlow` 可以同步讀取目前的值，收集時先收到目前的值
    @Test
    func stateFlow_更新後讀取與收集_都是目前的值() async throws {
        // Given
        let probe = makeCoroutineProbe()
        let initialValue = probe.state.value
        var collected: Int32?

        // When
        probe.updateState(value: 5)
        for try await value in probe.state.asAsyncSequence() {
            collected = value
            break
        }

        // Then
        #expect(initialValue == 0)
        #expect(probe.state.value == 5)
        #expect(collected == 5)
    }
}
