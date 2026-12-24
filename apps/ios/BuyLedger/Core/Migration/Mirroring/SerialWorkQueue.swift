//
//  SerialWorkQueue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Synchronization

/// 依加入的順序一次執行一件工作
///
/// 工作在不保留的 `Task` 執行，加入的人被取消時，已經加入的工作照樣做完
final class SerialWorkQueue: Sendable {

    // MARK: - Properties

    /// 執行工作的優先權；固定下來才不會隨加入的人改變
    private let priority: TaskPriority

    /// 由鎖保護的佇列
    private let lockedState = Mutex(State())

    // MARK: - Init

    /// 建立空的佇列
    ///
    /// - Parameter priority: 執行工作的優先權
    init(priority: TaskPriority) {
        self.priority = priority
    }
}

// MARK: - Nested Types

extension SerialWorkQueue {

    /// 一件工作
    typealias Work = @Sendable () async -> Void

    /// 由鎖保護的佇列
    private struct State: Sendable {

        /// 還沒開始的工作
        var pendingWork: [Work] = []

        /// 是否有工作在執行
        var isRunning = false

        /// 是否暫停；執行中的一件會做完，之後的留在佇列
        var isSuspended = false

        /// 等待沒有工作在執行的呼叫者
        var idleWaiters: [CheckedContinuation<Void, Never>] = []

        /// 該開始執行時標記為執行中
        ///
        /// - Returns: 呼叫端是否要開始執行
        mutating func startIfNeeded() -> Bool {
            guard !isRunning, !isSuspended, !pendingWork.isEmpty else {
                return false
            }

            isRunning = true
            return true
        }
    }
}

// MARK: - Internal Method

extension SerialWorkQueue {

    /// 加入一件工作後立刻返回
    ///
    /// - Parameter work: 要執行的工作
    func append(_ work: @escaping Work) {
        let shouldStart = lockedState.withLock { state in
            state.pendingWork.append(work)
            return state.startIfNeeded()
        }
        startRunning(if: shouldStart)
    }

    /// 執行中的一件做完後，不再執行下一件
    func suspend() {
        lockedState.withLock { $0.isSuspended = true }
    }

    /// 從留在佇列的第一件繼續
    func resume() {
        let shouldStart = lockedState.withLock { state in
            state.isSuspended = false
            return state.startIfNeeded()
        }
        startRunning(if: shouldStart)
    }

    /// 丟棄還沒開始的工作
    ///
    /// - Returns: 丟棄了幾件
    func removeAll() -> Int {
        lockedState.withLock { state in
            let count = state.pendingWork.count
            state.pendingWork = []
            return count
        }
    }

    /// 等到沒有工作在執行；暫停時留在佇列的不算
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

private extension SerialWorkQueue {

    /// 開始依序執行佇列裡的工作
    ///
    /// - Parameter shouldStart: 是否要開始
    func startRunning(if shouldStart: Bool) {
        guard shouldStart else {
            return
        }

        // 不繼承 `TaskLocal`：在排他區段內開始時，工作不算在區段內執行
        Task.detached(priority: priority) { [self] in
            while let work = takeNextWork() {
                await work()
            }
        }
    }

    /// 取出下一件工作；沒有可以執行的就結束，並叫醒等待者
    ///
    /// - Returns: 下一件工作，沒有時回傳 `nil`
    func takeNextWork() -> Work? {
        var waiters: [CheckedContinuation<Void, Never>] = []
        let work = lockedState.withLock { state -> Work? in
            guard state.isSuspended || state.pendingWork.isEmpty else {
                return state.pendingWork.removeFirst()
            }

            state.isRunning = false
            waiters = state.idleWaiters
            state.idleWaiters = []
            return nil
        }
        for waiter in waiters {
            waiter.resume()
        }
        return work
    }
}
