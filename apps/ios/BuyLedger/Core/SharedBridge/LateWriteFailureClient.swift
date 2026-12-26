//
//  LateWriteFailureClient.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import ComposableArchitecture
import KotlinCoroutineSupport

/// 畫面關閉後寫入失敗的次數來源；正式實作在 `liveValue`、Preview 假資料在 `previewValue`，測試沒有覆寫就使用時會回報 issue
struct LateWriteFailureClient: Sendable {

    // MARK: - Properties

    /// 訂閱需要告知使用者的累計失敗次數，取消串流時停止接收
    ///
    /// - Returns: 先送出目前的累計次數，之後有新的失敗時送出較大的次數；來不及接收時只保留最新的
    var counts: Counts
}

// MARK: - Nested Types

extension LateWriteFailureClient {

    /// `counts` 的函式型別
    typealias Counts = @Sendable () -> AsyncStream<Int64>
}

// MARK: - DependencyKey

extension LateWriteFailureClient: DependencyKey {

    /// 正式 App 接收共用 Store 回報的失敗次數
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        guard let environment else {
            fatalError(
                "sharedEnvironment must be injected before LateWriteFailureClient.liveValue."
            )
        }
        return Self(
            counts: {
                AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
                    // 需同步回傳 `AsyncStream`，Kotlin 的串流要另開 `Task` 轉送
                    let task = Task {
                        do {
                            let counts = environment.object.lateFailureCount()
                            for try await count in counts.asAsyncSequence() {
                                continuation.yield(count)
                            }
                        } catch {
                            // 次數的串流本身不會失敗，只會因為取消而結束
                        }
                        continuation.finish()
                    }
                    continuation.onTermination = { _ in
                        task.cancel()
                    }
                }
            }
        )
    }

    #if DEBUG

    /// Preview 沒有共用 Store，串流立即結束
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "LateWriteFailureClient.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            counts: {
                AsyncStream {
                    $0.finish()
                }
            }
        )
    }

    #endif
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供啟動流程得知有畫面關閉後才失敗的寫入
    var lateWriteFailureClient: LateWriteFailureClient {
        get { self[LateWriteFailureClient.self] }
        set { self[LateWriteFailureClient.self] = newValue }
    }
}
