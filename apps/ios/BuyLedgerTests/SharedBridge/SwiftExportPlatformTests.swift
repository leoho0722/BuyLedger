//
//  SwiftExportPlatformTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerShared
import BuyLedgerSharedInteropProbe
import Foundation
import KotlinRuntime
import Synchronization
import Testing

@testable import BuyLedger

/// Swift 實作 Kotlin 介面時，呼叫、錯誤與取消的行為
///
/// - Note: 結果記錄在 `shared/README.md` 的「Swift Export 互通實測」；取消沒有傳到 Swift 時，
///   測試在時間上限記錄失敗，但不會結束，要手動停止或等 CI 的時限
@Suite(.timeLimit(.hangLimit))
struct SwiftExportPlatformTests {

    /// 驗證 Kotlin 可以在背景執行緒呼叫 Swift 實作的同步介面，並收到結果與 `nil`
    ///
    /// - Parameters:
    ///   - key: 要讀取的鍵
    ///   - expected: 預期的內容；沒有內容時為 `nil`
    @Test(arguments: [("a", "內容-a"), ("missing", nil)] as [(String, String?)])
    func crossLanguageSync_Kotlin在背景呼叫_收到Swift的結果(key: String, expected: String?) async throws {
        // Given
        let platform = SyncPlatform()

        // When
        let result = try await makePlatformProbe().readInBackground(platform: platform, key: key)
        let calls = platform.calls.withLock { $0 }

        // Then
        #expect(result == expected)
        #expect(calls == [SyncPlatform.Call(key: key, isMainThread: false)])
    }

    // spectra-scenario: swift-export-interop / Kotlin calls a synchronous member from the main thread
    /// 驗證 Swift 從主執行緒呼叫 Kotlin，Kotlin 再呼叫 Swift 的同步實作時，全程留在主執行緒並直接取得結果
    @MainActor
    @Test
    func crossLanguageSync_從主執行緒呼叫_留在主執行緒並收到結果() {
        // Given
        let platform = SyncPlatform()

        // When
        let result = makePlatformProbe().read(platform: platform, key: "a")
        let calls = platform.calls.withLock { $0 }

        // Then
        #expect(result == "內容-a")
        #expect(calls == [SyncPlatform.Call(key: "a", isMainThread: true)])
    }

    /// 驗證 Kotlin 可以呼叫 Swift 以 `async` 實作的 `suspend` 成員
    @Test
    func crossLanguageSuspend_Kotlin在背景呼叫_收到Swift的結果() async throws {
        // Given
        let platform = SuspendPlatform()

        // When
        let result = try await makePlatformProbe().loadInBackground(platform: platform, key: "a")

        // Then
        #expect(result == "內容-a")
    }

    /// 驗證 Swift 拋出的錯誤在 Kotlin 成為例外，訊息含 Swift 錯誤的內容
    @Test
    func crossLanguageSuspend_Swift拋出錯誤_Kotlin收到例外() async throws {
        // Given
        let platform = SuspendPlatform()
        let key = SuspendPlatform.failingKey

        // When
        let message = try await makePlatformProbe().loadFailureMessage(platform: platform, key: key)

        // Then
        #expect(message?.contains("PlatformFailure") == true)
    }

    // spectra-scenario: swift-export-interop / A Swift implementation throws a cancellation error by itself
    /// 驗證 Swift 的工作沒有被取消卻拋出 `CancellationError` 時，Kotlin 能分辨出這是失敗，不會當成自己被取消
    @Test
    func crossLanguageSuspend_Swift自行拋出取消_Kotlin視為失敗() async throws {
        // Given
        let platform = SuspendPlatform()
        let key = SuspendPlatform.selfCancellingKey

        // When
        let message = try await makePlatformProbe().loadFailureMessage(platform: platform, key: key)

        // Then
        #expect(message != nil)
    }

    // spectra-scenario: swift-export-interop / An asynchronous Swift implementation is cancelled
    /// 驗證 Kotlin 取消呼叫時，Swift 的工作收到取消
    @Test
    func crossLanguageSuspend_Kotlin逾時取消_Swift的工作收到取消() async throws {
        // Given
        let platform = SuspendPlatform()
        let key = SuspendPlatform.endlessKey

        // When
        let result = try await makePlatformProbe()
            .loadWithTimeout(platform: platform, key: key, timeoutMillis: 50)

        // Then
        #expect(result == nil)
        await platform.cancellation.wait()
    }

    // spectra-scenario: swift-export-interop / A Swift implementation ignores the cancellation
    /// 驗證 Swift 不理會取消時，Kotlin 會等到它結束，而且仍收到結果
    @Test
    func crossLanguageSuspend_Swift不理會取消_Kotlin等到結束並收到結果() async throws {
        // Given
        let platform = SuspendPlatform()
        let key = SuspendPlatform.uncancellableKey

        // When
        let result = try await makePlatformProbe()
            .valueReceivedAfterTimeout(platform: platform, key: key, timeoutMillis: 50)

        // Then
        #expect(result == "內容-\(key)")
        await platform.cancellation.wait()
    }

    // spectra-scenario: swift-export-interop / A call whose result has to be recorded is cancelled
    /// 驗證放在不可取消範圍的呼叫，在外層取消之後 Swift 仍會做完並交回結果
    @Test
    func crossLanguageSuspend_不可取消的範圍_Swift的工作不會收到取消() async throws {
        // Given
        let platform = SuspendPlatform()
        let key = SuspendPlatform.slowKey

        // When
        let result = try await makePlatformProbe()
            .valueReceivedWithoutCancellation(platform: platform, key: key, timeoutMillis: 50)

        // Then
        #expect(result == "內容-\(key)")
    }

    /// 驗證 Swift 保留 Kotlin 傳入的回呼物件，稍後經它交回結果
    @Test
    func crossLanguageCallback_完成時呼叫回呼_Kotlin收到結果() async throws {
        // Given
        let platform = CallbackPlatform()

        // When
        let result = try await makePlatformProbe()
            .loadWithCallback(platform: platform, key: "a", timeoutMillis: 3_600_000)

        // Then
        #expect(result == "內容-a")
    }

    /// 驗證 Kotlin 取消時呼叫 Swift 回傳的工作物件，Swift 的工作收到取消
    @Test
    func crossLanguageCallback_Kotlin逾時取消_Swift的工作收到取消() async throws {
        // Given
        let platform = CallbackPlatform()
        let key = CallbackPlatform.endlessKey

        // When
        let result = try await makePlatformProbe()
            .loadWithCallback(platform: platform, key: key, timeoutMillis: 50)

        // Then
        #expect(result == nil)
        await platform.cancellation.wait()
    }

    // spectra-scenario: swift-export-interop / Swift reports changed settings
    /// 驗證 Swift 經 Kotlin 提供的物件送出的值，Kotlin 依順序全部收到
    @Test
    func swiftToKotlinStream_送出三個值後返回_Kotlin依順序收到() async throws {
        // Given
        let platform = StreamPlatform()

        // When
        let values = try await makePlatformProbe().collectAll(platform: platform, key: "a")

        // Then
        #expect(values == ["a-1", "a-2", "a-3"])
    }

    // spectra-scenario: swift-export-interop / Kotlin stops collecting
    /// 驗證 Kotlin 停止收集時，Swift 送值的工作收到取消
    @Test
    func swiftToKotlinStream_Kotlin停止收集_Swift的工作收到取消() async throws {
        // Given
        let platform = StreamPlatform()
        let key = StreamPlatform.endlessKey

        // When
        let value = try await makePlatformProbe().collectFirst(platform: platform, key: key)

        // Then
        #expect(value == "\(key)-1")
        await platform.cancellation.wait()
    }
}

// MARK: - Nested Types

private extension SwiftExportPlatformTests {

    /// Swift 實作拋出的錯誤
    struct PlatformFailure: Error {}

    /// 同步介面的 Swift 實作
    final class SyncPlatform: KotlinBase, SharedInteropProbe.ProbeSyncPlatform {

        /// 一次呼叫的紀錄
        struct Call: Equatable {

            /// 收到的鍵
            let key: String

            /// 呼叫是否發生在主執行緒
            let isMainThread: Bool
        }

        /// 收到的呼叫
        let calls = Mutex<[Call]>([])

        /// 回傳鍵對應的內容
        ///
        /// - Parameter key: 要讀取的鍵
        /// - Returns: 內容；`missing` 沒有內容
        func read(key: String) -> String? {
            let call = Call(key: key, isMainThread: Thread.isMainThread)
            calls.withLock { $0.append(call) }
            return key == "missing" ? nil : "內容-\(key)"
        }
    }

    /// 只回傳一個結果的非同步介面的 Swift 實作
    final class SuspendPlatform: KotlinBase, SharedInteropProbe.ProbeSuspendPlatform {

        /// 會拋出錯誤的鍵
        static let failingKey = "failing"

        /// 沒有被取消就拋出 `CancellationError` 的鍵
        static let selfCancellingKey = "self-cancelling"

        /// 需要 1 秒，途中被取消就會拋出錯誤的鍵
        static let slowKey = "slow"

        /// 等到被取消才結束的鍵
        static let endlessKey = "endless"

        /// 收到取消之後仍繼續做完的鍵
        static let uncancellableKey = "uncancellable"

        /// 載入收到取消時的訊號
        let cancellation = Signal()

        /// 載入鍵對應的內容
        ///
        /// - Parameter key: 要載入的鍵
        /// - Returns: 內容
        /// - Throws: `failingKey` 拋出 ``PlatformFailure``；`selfCancellingKey` 直接拋出
        ///   `CancellationError`，`slowKey` 與 `endlessKey` 在取消時拋出
        func load(key: String) async throws -> String {
            switch key {
            case Self.failingKey:
                throw PlatformFailure()

            case Self.selfCancellingKey:
                throw CancellationError()

            case Self.slowKey:
                // 分成多次短的等待，機器停住後恢復時，呼叫端的逾時仍會先發生
                for _ in 0..<100 {
                    try await Task.sleep(for: .milliseconds(10))
                }

            case Self.endlessKey:
                try await cancellation.sleepUntilCancelled()

            case Self.uncancellableKey:
                try? await cancellation.sleepUntilCancelled()

            default:
                await Task.yield()
            }
            return "內容-\(key)"
        }
    }

    /// 送出一串值的非同步介面的 Swift 實作
    final class StreamPlatform: KotlinBase, SharedInteropProbe.ProbeStreamPlatform {

        /// 送出值之後等到被取消才結束的鍵
        static let endlessKey = "endless"

        /// 送值的工作被取消時的訊號
        let cancellation = Signal()

        /// 送出三個值
        ///
        /// - Parameters:
        ///   - key: 值的開頭
        ///   - emitter: 接收值的 Kotlin 物件
        /// - Throws: `endlessKey` 在取消時拋出 `CancellationError`
        func observe(key: String, emitter: SharedInteropProbe.ProbeEmitter) async throws {
            for index in 1...3 {
                emitter.emit(value: "\(key)-\(index)")
                await Task.yield()
            }
            if key == Self.endlessKey {
                try await cancellation.sleepUntilCancelled()
            }
        }
    }

    /// 以回呼回傳結果的介面的 Swift 實作
    final class CallbackPlatform: KotlinBase, SharedInteropProbe.ProbeCallbackPlatform {

        /// 等到被取消才結束，不會回傳結果的鍵
        static let endlessKey = "endless"

        /// 工作被取消時的訊號
        let cancellation = Signal()

        /// 開始載入鍵對應的內容
        ///
        /// - Parameters:
        ///   - key: 要載入的鍵
        ///   - callback: 接收結果的 Kotlin 物件
        /// - Returns: 可以取消的工作
        func start(
            key: String,
            callback: SharedInteropProbe.ProbeCallback
        ) -> any SharedInteropProbe.ProbeJob {
            let callback = KotlinReference(callback)
            let task = Task { [cancellation] in
                if key == Self.endlessKey {
                    try await cancellation.sleepUntilCancelled()
                }
                callback.object.complete(value: "內容-\(key)")
            }
            return CallbackJob(task: task)
        }
    }

    /// 讓 Kotlin 取消 Swift 工作的物件
    final class CallbackJob: KotlinBase, SharedInteropProbe.ProbeJob {

        /// 進行中的工作
        private let task: Task<Void, any Error>

        /// 包裝進行中的工作
        ///
        /// - Parameter task: 進行中的工作
        init(task: Task<Void, any Error>) {
            self.task = task
            super.init()
        }

        /// 取消工作
        func cancel() {
            task.cancel()
        }
    }
}
