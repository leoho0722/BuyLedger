//
//  LedgerWriteCoordinator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import OSLog
import Synchronization

/// 帳本的每一筆寫入都經過這裡：依序寫入主要來源，再依許可在第二個資料庫重做
///
/// - Important: `writes` 佇列裡的工作不可以等待第二個資料庫，它卡住時使用者的存檔才不會跟著停住
/// - Note: 取快照、恢復與停止由遷移引擎依序呼叫，不可以同時進行
final class LedgerWriteCoordinator: Sendable {

    // MARK: - Properties

    /// 主要來源的寫入、取快照與許可的改變，都在這個佇列依序執行
    private let writes = SerialWorkQueue(priority: .userInitiated)

    /// 在第二個資料庫重做的寫入
    private let secondaryWrites = SerialWorkQueue(priority: .utility)

    /// 保存序號的檔案
    private let stateStore: MigrationStateStore

    /// 由鎖保護的許可與序號
    private let lockedState: Mutex<State>

    // MARK: - Init

    /// 以序號檔的內容建立，一開始只寫主要來源
    ///
    /// - Parameter stateStore: 保存序號的檔案
    init(stateStore: MigrationStateStore) {
        self.stateStore = stateStore
        lockedState = Mutex(
            State(tracker: MirrorSequenceTracker(restoring: stateStore.sequences))
        )
    }
}

// MARK: - Nested Types

extension LedgerWriteCoordinator {

    /// 由鎖保護的許可與序號
    private struct State: Sendable {

        /// 先寫入並負責讀取的資料庫，只在 `writes` 的工作裡改變
        var primaryStore = MigrationPrimaryStore.swiftData

        /// 目前的許可，只在 `writes` 的工作裡改變
        var permission = WritePermission.primaryOnly

        /// 寫入的序號與疑點
        var tracker: MirrorSequenceTracker
    }
}

// MARK: - Computed Properties

extension LedgerWriteCoordinator {

    /// 先寫入並負責讀取的資料庫
    var primaryStore: MigrationPrimaryStore {
        lockedState.withLock { $0.primaryStore }
    }

    /// 目前的許可
    var permission: WritePermission {
        lockedState.withLock { $0.permission }
    }

    /// 兩邊可能不同的原因，沒有疑點時為 `nil`
    var suspicion: MirrorSequenceTracker.Suspicion? {
        lockedState.withLock { $0.tracker.suspicion }
    }
}

// MARK: - Internal Method

extension LedgerWriteCoordinator {

    /// 指定先寫入並負責讀取的資料庫
    ///
    /// - Parameter store: 要當作主要來源的資料庫
    /// - Important: 只在 App 開放使用之前呼叫；之後才改變時，進行中的寫入會以舊的方向重做
    func use(_ store: MigrationPrimaryStore) async {
        await performInOrder { [self] in
            lockedState.withLock { $0.primaryStore = store }
        }
    }

    /// 記下兩邊可能不同，下一次比對確認相同之前一直保留，App 終止後也看得出來
    func markUnverified() async {
        await performInOrder { [self] in
            let sequence = beginWrite()
            updateProgress { $0.recordGap(through: sequence) }
        }
    }

    /// 執行一筆寫入，主要來源寫完就返回，不等第二個資料庫
    ///
    /// 呼叫端被取消時，已經送出的寫入照樣做完
    ///
    /// - Parameters:
    ///   - primary: 寫入主要來源
    ///   - secondary: 在第二個資料庫重做並比較結果；裡面不可以再經過這裡寫入
    ///   - onUnknownOutcome: 主要來源失敗，而且不能確定有沒有寫入時執行
    /// - Returns: 主要來源的結果
    /// - Throws: 主要來源的錯誤，這時不在第二個資料庫重做
    func write<Value: Sendable, Failure: Error>(
        primary: @escaping @Sendable () async throws(Failure) -> Value,
        secondary: @escaping @Sendable (Value) async -> MirroredWriteOutcome,
        onUnknownOutcome: @escaping @Sendable () async -> Void
    ) async throws(Failure) -> Value {
        let result: Result<Value, Failure> = await performInOrder { [self] in
            let sequence = beginWrite()
            let result = await Self.makeResult(of: primary)
            switch result {
            case .success(let value):
                if permission == .primaryOnly {
                    updateProgress { $0.recordGap(through: sequence) }
                } else {
                    secondaryWrites.append { [self] in
                        finishWrite(sequence, outcome: await secondary(value))
                    }
                }

            case .failure(let error):
                let mayHaveWritten =
                    (error as? any MirroredOperationError)?.isOutcomeUnknown ?? false
                // 仍然排進佇列：前一筆還沒處理完時，這一筆不可以先算處理完
                secondaryWrites.append { [self] in
                    guard mayHaveWritten else {
                        finishWrite(sequence, outcome: .same)
                        return
                    }

                    await onUnknownOutcome()
                    finishWrite(sequence, outcome: .unknown)
                }
            }
            return result
        }
        return try result.get()
    }

    /// 沒有疑點時直接開始重做之後的寫入
    ///
    /// - Returns: 是否已經開始；有疑點時要先取快照比對
    func startIfTrusted() async -> Bool {
        await performInOrder { [self] in
            lockedState.withLock { state in
                guard state.tracker.suspicion == nil else {
                    return false
                }

                state.permission = .shadow
                return true
            }
        }
    }

    /// 讀取主要來源的快照，並讓第二個資料庫停在同一筆寫入
    ///
    /// 之後的寫入照常存進主要來源，重做則留在佇列，直到 `resume(settlingThrough:)` 或 `stop()`；
    /// 還沒恢復時可以再取一次，留在佇列的會先做完
    ///
    /// - Parameter read: 讀取主要來源；等待期間使用者的寫入也要等，只做必要的讀取
    /// - Returns: 快照與它包含到哪一筆寫入
    /// - Throws: 讀取的錯誤，這時許可不變
    func takeSnapshot<Content: Sendable, Failure: Error>(
        reading read: @escaping @Sendable () async throws(Failure) -> Content
    ) async throws(Failure) -> LedgerWriteSnapshot<Content> {
        typealias SnapshotResult = Result<LedgerWriteSnapshot<Content>, Failure>
        let result = await withCheckedContinuation { (
            continuation: CheckedContinuation<SnapshotResult, Never>
        ) in
            writes.append { [self] in
                switch await Self.makeResult(of: read) {
                case .success(let content):
                    let baseline = beginHolding()
                    // 上一次快照可能還停著；要在排入之前恢復，否則會蓋掉下面剛停下的佇列
                    secondaryWrites.resume()
                    // 之前的寫入都重做完才輪到它，之後的留在佇列
                    secondaryWrites.append { [self] in
                        secondaryWrites.suspend()
                        let snapshot = LedgerWriteSnapshot(
                            content: content,
                            baseline: baseline,
                            suspicion: suspicion
                        )
                        continuation.resume(returning: .success(snapshot))
                    }

                case .failure(let error):
                    continuation.resume(returning: .failure(error))
                }
            }
        }
        return try result.get()
    }

    /// 依序重做留在佇列的寫入
    ///
    /// - Parameter baseline: 確認相同的快照包含到哪一筆寫入，之後才發生的疑點保留；沒有確認時為 `nil`，疑點全部保留
    func resume(settlingThrough baseline: Int64?) async {
        await performInOrder { [self] in
            if let baseline {
                updateProgress { $0.settle(through: baseline) }
            }
            lockedState.withLock { $0.permission = .shadow }
            secondaryWrites.resume()
        }
    }

    /// 之後只寫主要來源，丟棄還沒重做的寫入，並等重做中的一筆結束
    ///
    /// 返回之後沒有寫入在使用第二個資料庫，可以清空或移開它
    func stop() async {
        await performInOrder { [self] in
            lockedState.withLock { $0.permission = .primaryOnly }
            if secondaryWrites.removeAll() > 0 {
                updateProgress { $0.recordGap(through: $0.intent) }
            }
            secondaryWrites.resume()
        }
        await secondaryWrites.waitUntilIdle()
    }

    /// 已經確認兩邊相同，之前的疑點都不用再查；確認之後不可以有過寫入
    func settle() async {
        await performInOrder { [self] in
            updateProgress { $0.settle(through: $0.intent) }
        }
    }

    /// 等到進行中的寫入與可以執行的重做都結束
    func waitUntilIdle() async {
        await writes.waitUntilIdle()
        await secondaryWrites.waitUntilIdle()
    }
}

// MARK: - Private Method

private extension LedgerWriteCoordinator {

    /// 執行可能失敗的操作，把結果包成值才能帶出佇列
    ///
    /// - Parameter operation: 要執行的操作
    /// - Returns: 操作的結果或錯誤
    static func makeResult<Value: Sendable, Failure: Error>(
        of operation: @Sendable () async throws(Failure) -> Value
    ) async -> Result<Value, Failure> {
        do throws(Failure) {
            return .success(try await operation())
        } catch {
            return .failure(error)
        }
    }

    /// 排進寫入的佇列並等待結果
    ///
    /// - Parameter work: 要執行的工作
    /// - Returns: 工作的結果
    func performInOrder<Output: Sendable>(
        _ work: @escaping @Sendable () async -> Output
    ) async -> Output {
        await withCheckedContinuation { continuation in
            writes.append {
                continuation.resume(returning: await work())
            }
        }
    }

    /// 取得這一筆寫入的序號，在寫入主要來源之前先存檔
    ///
    /// - Returns: 這一筆的序號
    func beginWrite() -> Int64 {
        lockedState.withLock { state in
            let sequence = state.tracker.beginWrite()
            // 存不進去時不擋使用者的存檔，下一筆會補上
            save { store throws(MigrationStateError) in
                try store.recordWriteIntent(sequence)
            }
            return sequence
        }
    }

    /// 記下一筆寫入的處理結果
    ///
    /// - Parameters:
    ///   - sequence: 這一筆的序號
    ///   - outcome: 重做的結果
    func finishWrite(_ sequence: Int64, outcome: MirroredWriteOutcome) {
        updateProgress { tracker in
            switch outcome {
            case .same:
                break

            case .different:
                tracker.recordDifference(at: sequence)

            case .unknown:
                tracker.recordGap(through: sequence)
            }
            tracker.resolve(sequence)
        }
    }

    /// 之後的寫入先留在佇列
    ///
    /// - Returns: 已經進到主要來源的最後一筆寫入
    func beginHolding() -> Int64 {
        lockedState.withLock { state in
            state.permission = .holding
            return state.tracker.intent
        }
    }

    /// 改變處理的進度並存檔；兩者在同一把鎖內，較舊的進度才不會蓋掉較新的
    ///
    /// - Parameter change: 要做的改變
    func updateProgress(_ change: (inout MirrorSequenceTracker) -> Void) {
        lockedState.withLock { state in
            change(&state.tracker)
            let tracker = state.tracker
            save { store throws(MigrationStateError) in
                try store.recordSecondaryResult(
                    applied: tracker.persistableApplied,
                    unresolvedMismatch: tracker.mismatchEnd
                )
            }
        }
    }

    /// 更新序號檔，失敗時留下紀錄
    ///
    /// - Parameter update: 要做的更新
    func save(_ update: (MigrationStateStore) throws(MigrationStateError) -> Void) {
        do throws(MigrationStateError) {
            try update(stateStore)
        } catch {
            AppLogger.persistence.error("寫入的序號沒有存檔：\(String(describing: error))")
        }
    }
}
