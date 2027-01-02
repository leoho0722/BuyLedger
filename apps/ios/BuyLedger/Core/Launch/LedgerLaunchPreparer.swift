//
//  LedgerLaunchPreparer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedData
import KotlinRuntime
import Synchronization

/// 把開啟帳本的結果交給共用的啟動階段，並執行使用者在阻擋畫面選的處置
final class LedgerLaunchPreparer: KotlinBase, SharedCapabilities.AppLaunchPreparer {

    // MARK: - Properties

    /// 開啟帳本與各種處置的步驟
    private let procedure: LedgerLaunchProcedure

    /// 等到可以開始開啟帳本
    private let waitUntilReady: WaitUntilReady

    /// 在背景開始刪除舊版 App 留下的檔案
    private let startCleanup: StartCleanup

    /// 由鎖保護的結果與接收端
    private let lockedState = Mutex(State())

    // MARK: - Init

    /// 指定開啟帳本的步驟，建立時不開始準備
    ///
    /// - Parameters:
    ///   - procedure: 開啟帳本與各種處置的步驟
    ///   - waitUntilReady: 等到可以開始開啟帳本，這段期間仍在判斷
    ///   - startCleanup: 在背景開始刪除舊版 App 留下的檔案，不等它做完
    init(
        procedure: LedgerLaunchProcedure,
        waitUntilReady: @escaping WaitUntilReady,
        startCleanup: @escaping StartCleanup = { cleanup in
            Task(priority: .utility) { cleanup() }
        }
    ) {
        self.procedure = procedure
        self.waitUntilReady = waitUntilReady
        self.startCleanup = startCleanup
        super.init()
    }

    // MARK: - Internal Method

    /// 目前的結果，第一個畫面與處置做完時使用
    ///
    /// - Returns: 目前的結果，開始準備之前是還在判斷
    func currentReadiness() -> any SharedCapabilities.LaunchReadiness {
        lockedState.withLock { $0.result }.sharedReadiness
    }

    /// 開始準備並送出每次改變的結果，帳本可以使用時返回
    ///
    /// - Parameter emitter: 接收結果的物件
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func prepare(emitter: any SharedCapabilities.LaunchReadinessEmitter) async throws {
        let receiver = KotlinReference(emitter)
        let untilUsable = AsyncStream<Never> { continuation in
            lockedState.withLock { $0.attach(receiver, continuation) }
        }
        defer {
            lockedState.withLock { $0.detach() }
        }

        await waitUntilReady()
        try Task.checkCancellation()
        finish(with: try await procedure.start())
        // 之後的結果由 `resolve` 送出，所以接收端要留到帳本可以使用
        for await _ in untilUsable {}
        try Task.checkCancellation()
    }

    /// 執行使用者選的處置，做完才返回；目前的原因和說明的不同，或沒有提供這個處置時不執行
    ///
    /// - Parameters:
    ///   - resolutionCode: `LaunchResolution` 的代碼
    ///   - explanation: 使用者做選擇時的說明
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func resolve(resolutionCode: String, explanation: String) async throws {
        let problem = lockedState.withLock {
            $0.beginResolving(resolutionCode, for: explanation)
        }
        guard let problem,
              let resolution = SharedData.LaunchResolution.Companion.shared.find(
                  code: resolutionCode
              )
        else {
            return
        }

        do {
            finish(with: try await procedure.resolve(resolution, for: problem))
        } catch {
            lockedState.withLock { $0.change(to: .unusable(problem)) }
            throw error
        }
    }

    /// 等到沒有在開啟或移開帳本；準備已經取消時立刻返回
    func waitUntilIdle() async {
        await withCheckedContinuation { continuation in
            lockedState.withLock { $0.addIdleWaiter(continuation) }
        }
    }

    // MARK: - Private Method

    /// 送出結果，再視需要開始刪除舊版 App 留下的檔案，主內容才不必等它
    ///
    /// - Parameter result: 開啟帳本或處置的結果
    private func finish(with result: LedgerLaunchResult) {
        lockedState.withLock { $0.change(to: result) }
        if case .usable(canDeleteLegacyFiles: true) = result {
            startCleanup(procedure.legacyFiles.removeItems)
        }
    }
}

// MARK: - Nested Types

extension LedgerLaunchPreparer {

    /// 等到可以開始開啟帳本
    typealias WaitUntilReady = @Sendable () async -> Void

    /// 在背景開始執行清理，不等它做完
    typealias StartCleanup = @Sendable (_ cleanup: @escaping @Sendable () -> Void) -> Void
}

private extension LedgerLaunchPreparer {

    /// 由鎖保護的結果與接收端
    ///
    /// 在鎖裡送出結果，順序才會一致，`prepare(emitter:)` 返回之後也不會再送出；接收端只把結果放進佇列，不會等待
    struct State: Sendable {

        /// 目前的結果
        private(set) var result = LedgerLaunchResult.preparing(isResolving: false)

        /// 接收結果的物件，沒有在觀察時為 `nil`
        private var receiver: KotlinReference<any SharedCapabilities.LaunchReadinessEmitter>?

        /// 帳本可以使用時結束的串流
        private var untilUsable: AsyncStream<Never>.Continuation?

        /// 正在等工作結束的呼叫端
        private var idleWaiters: [CheckedContinuation<Void, Never>] = []

        /// 換成新的接收端，先送出目前的結果
        ///
        /// - Parameters:
        ///   - receiver: 接收結果的物件
        ///   - untilUsable: 帳本可以使用時結束的串流
        mutating func attach(
            _ receiver: KotlinReference<any SharedCapabilities.LaunchReadinessEmitter>,
            _ untilUsable: AsyncStream<Never>.Continuation
        ) {
            self.receiver = receiver
            self.untilUsable = untilUsable
            send()
        }

        /// 不再送出結果
        mutating func detach() {
            receiver = nil
            untilUsable = nil
            resumeIdleWaiters()
        }

        /// 正在工作時記下呼叫端，結束時才讓它繼續；沒有在工作時立刻繼續
        ///
        /// - Parameter waiter: 等工作結束的呼叫端
        mutating func addIdleWaiter(_ waiter: CheckedContinuation<Void, Never>) {
            guard receiver != nil, case .preparing = result else {
                waiter.resume()
                return
            }

            idleWaiters.append(waiter)
        }

        /// 換成新的結果並送出
        ///
        /// - Parameter result: 新的結果
        mutating func change(to result: LedgerLaunchResult) {
            self.result = result
            send()
            if case .preparing = result {
                return
            }
            resumeIdleWaiters()
        }

        /// 可以執行處置時換成執行中，同一個處置因此不會執行兩次
        ///
        /// - Parameters:
        ///   - resolutionCode: 處置的代碼
        ///   - explanation: 使用者做選擇時的說明
        /// - Returns: 使用者做選擇時的原因；不能執行時為 `nil`
        mutating func beginResolving(
            _ resolutionCode: String,
            for explanation: String
        ) -> LedgerLaunchResult.LedgerProblem? {
            guard case .unusable(let problem) = result,
                  problem.explanation == explanation,
                  problem.reason.choices.contains(where: { $0.resolution.code == resolutionCode })
            else {
                return nil
            }

            change(to: .preparing(isResolving: true))
            return problem
        }

        /// 讓等工作結束的呼叫端繼續
        private mutating func resumeIdleWaiters() {
            for waiter in idleWaiters {
                waiter.resume()
            }
            idleWaiters = []
        }

        /// 送出目前的結果
        private func send() {
            receiver?.object.emit(readiness: result.sharedReadiness)
            if case .usable = result {
                untilUsable?.finish()
            }
        }
    }
}
