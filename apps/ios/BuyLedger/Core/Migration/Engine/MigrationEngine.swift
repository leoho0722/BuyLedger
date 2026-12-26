//
//  MigrationEngine.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import OSLog
import Synchronization

/// 依送入順序一次執行一件遷移工作，並發布目前的狀態
final class MigrationEngine: Sendable {

    // MARK: - Properties

    /// 執行一件工作
    private let perform: Perform

    /// 狀態、排隊中的工作與等待中的呼叫者
    private let lockedState: Mutex<State>

    // MARK: - Init

    /// 以執行工作的方式建立引擎
    ///
    /// - Parameters:
    ///   - initialGate: 一開始能不能顯示主內容；要在第一個畫面就阻擋時才指定
    ///   - perform: 執行一件工作，過程中與結束時以第二個參數更新狀態
    init(
        initialGate: MigrationStatus.LaunchGate = .checking,
        perform: @escaping Perform
    ) {
        self.perform = perform
        lockedState = Mutex(State(status: MigrationStatus(gate: initialGate)))
    }
}

// MARK: - Nested Types

extension MigrationEngine {

    /// 執行一件工作
    typealias Perform = @Sendable (_ request: MigrationRequest, _ update: Update) async -> Void

    /// 改變目前的狀態
    typealias Update = @Sendable (_ change: (inout MigrationStatus) -> Void) -> Void

    /// 接收狀態的一端
    private typealias Subscriber = AsyncStream<MigrationStatus>.Continuation

    /// 由鎖保護的引擎狀態
    private struct State: Sendable {

        /// 目前的狀態
        var status: MigrationStatus

        /// 還沒開始執行的工作
        var pendingRequests: [MigrationRequest] = []

        /// 這次啟動執行過的工作
        var startedRequests: Set<MigrationRequest> = []

        /// 是否已經有工作在依序執行佇列
        var isRunning = false

        /// 正在接收狀態的訂閱者
        var subscribers: [Int: Subscriber] = [:]

        /// 下一個訂閱者的編號
        var nextSubscriberID = 0

        /// 等待佇列清空的呼叫者
        var idleWaiters: [CheckedContinuation<Void, Never>] = []

        /// 目前的狀態是否接受一件工作
        ///
        /// - Parameter request: 要執行的工作
        /// - Returns: 可以執行時為 `true`
        func accepts(_ request: MigrationRequest) -> Bool {
            switch (request.acceptance, status.gate) {
            case (.readOnly, _):
                true

            case (.whileBlocked(let reason), .blocked(let block)):
                block.reason == reason

            case (_, .blocked), (.whileBlocked, _):
                false

            case (.whileChecking, let gate):
                gate == .checking

            case (.oncePerLaunch, _):
                !startedRequests.contains(request)

            case (.always, _):
                true
            }
        }
    }
}

// MARK: - Computed Properties

extension MigrationEngine {

    /// 目前的狀態
    var status: MigrationStatus {
        lockedState.withLock { $0.status }
    }

    /// 是否沒有工作在執行或排隊
    var isIdle: Bool {
        lockedState.withLock { !$0.isRunning }
    }
}

// MARK: - Internal Method

extension MigrationEngine {

    /// 取得狀態的串流，先收到目前的狀態，之後每次改變收到一次
    ///
    /// - Returns: 狀態串流，停止讀取後引擎不再保留它
    func statuses() -> AsyncStream<MigrationStatus> {
        let (stream, subscriber) = AsyncStream.makeStream(of: MigrationStatus.self)
        let subscriberID = lockedState.withLock { state -> Int in
            state.nextSubscriberID += 1
            return state.nextSubscriberID
        }
        subscriber.onTermination = { [weak self] _ in
            self?.removeSubscriber(subscriberID)
        }

        // 在鎖外送出目前的狀態，確認期間沒有改變才登記，收到的順序才不會顛倒
        var sentStatus: MigrationStatus?
        while true {
            let currentStatus = lockedState.withLock { state -> MigrationStatus in
                if state.status == sentStatus {
                    state.subscribers[subscriberID] = subscriber
                }
                return state.status
            }
            guard currentStatus != sentStatus else {
                return stream
            }

            subscriber.yield(currentStatus)
            sentStatus = currentStatus
        }
    }

    /// 排入一件工作後立刻返回；佇列裡已有同一種工作，或目前不接受時不排入
    ///
    /// - Parameter request: 要執行的工作
    func send(_ request: MigrationRequest) {
        let (isAccepted, shouldStart) = lockedState.withLock { state -> (Bool, Bool) in
            guard state.accepts(request) else {
                return (false, false)
            }
            guard !state.pendingRequests.contains(request) else {
                return (true, false)
            }

            state.pendingRequests.append(request)
            guard !state.isRunning else {
                return (true, false)
            }

            state.isRunning = true
            return (true, true)
        }
        guard isAccepted else {
            logRefusal(of: request)
            return
        }
        guard shouldStart else {
            return
        }

        // 不保留 Task：遷移做到一半不取消
        LedgerExclusiveWork.startOutside { [self] in
            await runPendingRequests()
        }
    }

    /// 取得關卡的串流，先收到目前的關卡，之後每次改變收到一次，主內容可以出現或要重新啟動時結束
    ///
    /// - Returns: 關卡的串流；結束時工作可能還在執行
    func launchGates() -> AsyncStream<MigrationStatus.LaunchGate> {
        let statuses = statuses()
        return AsyncStream { continuation in
            let forwarding = Task {
                var lastGate: MigrationStatus.LaunchGate?
                for await gate in statuses.map(\.gate) where gate != lastGate {
                    continuation.yield(gate)
                    lastGate = gate
                    if gate == .ready || gate == .legacyStoreUnavailable {
                        break
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                forwarding.cancel()
            }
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

    /// 移除不再接收狀態的訂閱者
    ///
    /// - Parameter subscriberID: 訂閱者的編號
    func removeSubscriber(_ subscriberID: Int) {
        lockedState.withLock { $0.subscribers[subscriberID] = nil }
    }

    /// 記下沒有執行的工作
    ///
    /// - Parameter request: 沒有執行的工作
    func logRefusal(of request: MigrationRequest) {
        let jobName = request.logName
        AppLogger.persistence.info("目前不執行遷移工作：\(jobName, privacy: .public)")
    }

    /// 依序執行佇列裡的工作，直到佇列清空
    func runPendingRequests() async {
        while let request = takeNextRequest() {
            await perform(request) { change in
                update(change)
            }
        }
    }

    /// 取出下一件可以執行的工作；佇列空了就結束執行並叫醒等待者
    ///
    /// - Returns: 下一件工作，沒有時回傳 `nil`
    func takeNextRequest() -> MigrationRequest? {
        var waiters: [CheckedContinuation<Void, Never>] = []
        var refusedRequests: [MigrationRequest] = []
        let nextRequest = lockedState.withLock { state -> MigrationRequest? in
            while !state.pendingRequests.isEmpty {
                let request = state.pendingRequests.removeFirst()
                // 排隊期間主內容可能已經出現
                if state.accepts(request) {
                    state.startedRequests.insert(request)
                    return request
                }
                refusedRequests.append(request)
            }

            state.isRunning = false
            waiters = state.idleWaiters
            state.idleWaiters = []
            return nil
        }
        refusedRequests.forEach(logRefusal(of:))
        for waiter in waiters {
            waiter.resume()
        }
        return nextRequest
    }

    /// 改變目前的狀態並通知訂閱者，狀態沒有改變時不做事
    ///
    /// - Parameter change: 要做的改變
    func update(_ change: (inout MigrationStatus) -> Void) {
        let (status, subscribers) = lockedState.withLock { state in
            let previousStatus = state.status
            change(&state.status)
            guard state.status != previousStatus else {
                return (state.status, [Subscriber]())
            }

            return (state.status, Array(state.subscribers.values))
        }
        for subscriber in subscribers {
            subscriber.yield(status)
        }
    }
}
