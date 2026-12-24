//
//  LedgerChangeClient.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import ComposableArchitecture
import KotlinCoroutineSupport

/// 共用帳本的變更通知入口；正式實作在 `liveValue`、Preview 假資料在 `previewValue`，測試沒有覆寫就使用時會回報 issue
struct LedgerChangeClient: Sendable {

    // MARK: - Properties

    /// 訂閱帳本內容的變更序號，取消串流時停止接收
    ///
    /// - Returns: 先送出目前的序號，之後帳本內容改變時送出較大的序號；來不及接收時只保留最新的
    var changes: Changes

    /// 目前的變更序號；讀取帳本之前記下它，之後判斷讀到的內容是否過時
    ///
    /// - Returns: 只增加不減少的序號
    var currentSequence: CurrentSequence
}

// MARK: - Nested Types

extension LedgerChangeClient {

    /// `changes` 的函式型別
    typealias Changes = @Sendable () -> AsyncStream<Int64>

    /// `currentSequence` 的函式型別
    typealias CurrentSequence = @Sendable () -> Int64
}

// MARK: - DependencyKey

extension LedgerChangeClient: DependencyKey {

    /// 正式 App 接收共用資料庫的變更通知
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        guard let environment else {
            fatalError("sharedEnvironment must be injected before LedgerChangeClient.liveValue.")
        }
        let feed = KotlinReference(environment.object.ledgerChangeFeed())
        return Self(
            changes: {
                AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
                    // 需同步回傳 `AsyncStream`，Kotlin 的串流要另開 `Task` 轉送
                    let task = Task {
                        do {
                            for try await sequence in feed.object.changes.asAsyncSequence() {
                                continuation.yield(sequence)
                            }
                        } catch {
                            // 序號的串流本身不會失敗，只會因為取消而結束
                        }
                        continuation.finish()
                    }
                    continuation.onTermination = { _ in
                        task.cancel()
                    }
                }
            },
            currentSequence: {
                feed.object.currentSequence()
            }
        )
    }

    #if DEBUG

    /// Preview 的帳本不會改變，串流立即結束
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "LedgerChangeClient.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            changes: {
                AsyncStream {
                    $0.finish()
                }
            },
            currentSequence: { 0 }
        )
    }

    #endif
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供啟動流程與載入功能得知共用帳本內容改變
    var ledgerChangeClient: LedgerChangeClient {
        get { self[LedgerChangeClient.self] }
        set { self[LedgerChangeClient.self] = newValue }
    }
}
