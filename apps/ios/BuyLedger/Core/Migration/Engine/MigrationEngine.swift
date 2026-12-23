//
//  MigrationEngine.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Synchronization

/// 依送入順序一次執行一件遷移工作，並發布目前的模式
final class MigrationEngine: Sendable {

    // MARK: - Properties

    /// 執行一件工作並回傳結束後的模式
    private let perform: Perform

    /// 模式、排隊中的工作與等待中的呼叫者
    private let lockedState: Mutex<State>

    // MARK: - Init

    /// 以目前的模式與執行工作的方式建立引擎
    ///
    /// - Parameters:
    ///   - mode: 建立時的模式
    ///   - perform: 執行一件工作並回傳結束後的模式，執行中可用第二個參數更新模式
    init(mode: MigrationMode, perform: @escaping Perform) {
        self.perform = perform
        lockedState = Mutex(State(mode: mode))
    }
}

// MARK: - Nested Types

extension MigrationEngine {

    /// 執行一件工作並回傳結束後的模式
    typealias Perform = @Sendable (
        _ request: MigrationRequest,
        _ updateMode: @Sendable (MigrationMode) -> Void
    ) async -> MigrationMode

    /// 接收模式的一端
    private typealias Subscriber = AsyncStream<MigrationMode>.Continuation

    /// 由鎖保護的引擎狀態
    private struct State: Sendable {

        /// 目前的模式
        var mode: MigrationMode

        /// 還沒開始執行的工作
        var pendingRequests: [MigrationRequest] = []

        /// 是否已經排入過自動匯入，這次啟動不再排入第二次
        var hasQueuedImport = false

        /// 是否已經有工作在依序執行佇列
        var isRunning = false

        /// 正在接收模式的訂閱者
        var subscribers: [Int: Subscriber] = [:]

        /// 下一個訂閱者的編號
        var nextSubscriberID = 0

        /// 等待佇列清空的呼叫者
        var idleWaiters: [CheckedContinuation<Void, Never>] = []
    }
}

// MARK: - Computed Properties

extension MigrationEngine {

    /// 目前的模式
    var mode: MigrationMode {
        lockedState.withLock { $0.mode }
    }
}

// MARK: - Internal Method

extension MigrationEngine {

    /// 取得模式的串流，先收到目前的模式，之後每次改變收到一次
    ///
    /// - Returns: 模式串流，停止讀取後引擎不再保留它
    func modes() -> AsyncStream<MigrationMode> {
        let (stream, subscriber) = AsyncStream.makeStream(of: MigrationMode.self)
        let subscriberID = lockedState.withLock { state -> Int in
            state.nextSubscriberID += 1
            return state.nextSubscriberID
        }
        subscriber.onTermination = { [weak self] _ in
            self?.removeSubscriber(subscriberID)
        }

        // 在鎖外送出目前的模式，確認期間沒有改變才登記，收到的順序才不會顛倒
        var sentMode: MigrationMode?
        while true {
            let currentMode = lockedState.withLock { state -> MigrationMode in
                if state.mode == sentMode {
                    state.subscribers[subscriberID] = subscriber
                }
                return state.mode
            }
            guard currentMode != sentMode else {
                return stream
            }

            subscriber.yield(currentMode)
            sentMode = currentMode
        }
    }

    /// 排入一件工作後立刻返回，佇列裡已有同一種工作時不重複排入
    ///
    /// `.importLegacyStore` 每次啟動只接受一次：多個視窗或解鎖後都會送出，重複執行會很快用完自動重試的次數
    ///
    /// - Parameter request: 要執行的工作
    func send(_ request: MigrationRequest) {
        let shouldStart = lockedState.withLock { state -> Bool in
            guard !state.pendingRequests.contains(request) else {
                return false
            }
            if request == .importLegacyStore {
                guard !state.hasQueuedImport else {
                    return false
                }

                state.hasQueuedImport = true
            }

            state.pendingRequests.append(request)
            guard !state.isRunning else {
                return false
            }

            state.isRunning = true
            return true
        }
        guard shouldStart else {
            return
        }

        // 不保留 Task：遷移做到一半不取消
        Task {
            await runPendingRequests()
        }
    }

    /// 等到沒有工作在執行或排隊
    func waitUntilIdle() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let isIdle = lockedState.withLock { state -> Bool in
                guard state.isRunning else {
                    return true
                }

                state.idleWaiters.append(continuation)
                return false
            }
            if isIdle {
                continuation.resume()
            }
        }
    }
}

// MARK: - Private Method

private extension MigrationEngine {

    /// 移除不再接收模式的訂閱者
    ///
    /// - Parameter subscriberID: 訂閱者的編號
    func removeSubscriber(_ subscriberID: Int) {
        lockedState.withLock { $0.subscribers[subscriberID] = nil }
    }

    /// 依序執行佇列裡的工作，直到佇列清空
    func runPendingRequests() async {
        while let request = takeNextRequest() {
            let finalMode = await perform(request) { mode in
                update(mode)
            }
            update(finalMode)
        }
    }

    /// 取出下一件工作；佇列空了就結束執行並叫醒等待者
    ///
    /// - Returns: 下一件工作，沒有時回傳 `nil`
    func takeNextRequest() -> MigrationRequest? {
        var waiters: [CheckedContinuation<Void, Never>] = []
        let request = lockedState.withLock { state -> MigrationRequest? in
            guard state.pendingRequests.isEmpty else {
                return state.pendingRequests.removeFirst()
            }

            state.isRunning = false
            waiters = state.idleWaiters
            state.idleWaiters = []
            return nil
        }
        for waiter in waiters {
            waiter.resume()
        }
        return request
    }

    /// 改變目前的模式並通知訂閱者，模式沒有改變時不做事
    ///
    /// - Parameter mode: 新的模式
    func update(_ mode: MigrationMode) {
        let subscribers = lockedState.withLock { state -> [Subscriber] in
            guard state.mode != mode else {
                return []
            }

            state.mode = mode
            return Array(state.subscribers.values)
        }
        for subscriber in subscribers {
            subscriber.yield(mode)
        }
    }
}
