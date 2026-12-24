//
//  LedgerWriteCoordinator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import OSLog
import Synchronization

/// 記住帳本每一筆寫入的序號，依許可在第二個資料庫重做，並決定以哪一個資料庫為主
///
/// 提交的順序由共用模組的寫入器決定；控制方法都在它的排他區段內執行，期間沒有帳本寫入
///
/// - Important: 排他區段內不可以等待第二個資料庫，它卡住時使用者的存檔才不會跟著停住
/// - Note: 取快照、恢復與停止由遷移引擎依序呼叫，不可以同時進行
final class LedgerWriteCoordinator: Sendable {

    // MARK: - Properties

    /// 共用模組的寫入器，許可與主要來源的改變、取快照都在它的排他區段內執行
    private let writer: KotlinReference<SharedData.LedgerWriter>

    /// 還沒結束的寫入，在進入寫入器之前就算進來
    let pendingWrites = PendingWorkCounter()

    /// 在第二個資料庫重做的寫入
    private let secondaryWrites = SerialWorkQueue(priority: .utility)

    /// 保存序號的檔案
    private let stateStore: MigrationStateStore

    /// 由鎖保護的許可與序號
    private let lockedState: Mutex<State>

    // MARK: - Init

    /// 以序號檔的內容建立，一開始只寫主要來源
    ///
    /// - Parameters:
    ///   - stateStore: 保存序號的檔案
    ///   - writer: 共用模組的寫入器
    init(stateStore: MigrationStateStore, writer: KotlinReference<SharedData.LedgerWriter>) {
        self.stateStore = stateStore
        self.writer = writer
        lockedState = Mutex(
            State(tracker: MirrorSequenceTracker(restoring: stateStore.sequences))
        )
    }
}

// MARK: - Nested Types

extension LedgerWriteCoordinator {

    /// 在第二個資料庫重做一筆寫入，並和主要來源的結果比較
    typealias Replay = @Sendable () async -> MirroredWriteOutcome

    /// 由鎖保護的許可與序號
    private struct State: Sendable {

        /// 先寫入並負責讀取的資料庫，只在排他區段內改變
        var primaryStore = MigrationPrimaryStore.swiftData

        /// 目前的許可，只在排他區段內改變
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
    /// - Important: 只在 App 開放使用之前呼叫；之後才改變時，進行中的寫入仍會寫進原本的資料庫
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

    /// 取得這一筆寫入的序號，在寫入主要來源之前先存檔
    ///
    /// - Returns: 這一筆的序號
    /// - Important: 只由寫入器的掛勾與排他區段內的工作呼叫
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

    /// 一筆寫入在主要來源結束，立刻返回，不等第二個資料庫
    ///
    /// - Parameters:
    ///   - sequence: 這一筆的序號
    ///   - replay: 在第二個資料庫重做並比較結果；沒有改變任何資料時為 `nil`
    /// - Important: 只由寫入器的掛勾與排他區段內的工作呼叫
    func finishWrite(_ sequence: Int64, replay: Replay?) {
        guard let replay else {
            // 仍然排進佇列：前一筆還沒處理完時，這一筆不可以先算處理完
            secondaryWrites.append { [self] in
                resolve(sequence, outcome: .same)
            }
            return
        }
        guard permission != .primaryOnly else {
            updateProgress { $0.recordGap(through: sequence) }
            return
        }

        secondaryWrites.append { [self] in
            resolve(sequence, outcome: await replay())
        }
    }

    /// 以 SwiftData 為主時執行一筆寫入；不寫共用資料庫，只記下兩邊不同，下次啟動重新匯入
    ///
    /// 呼叫端被取消時，已經送出的寫入照樣做完
    ///
    /// - Parameter operation: 寫入 SwiftData
    /// - Returns: 寫入的結果
    /// - Throws: 寫入的錯誤
    func writeLegacyOnly<Value: Sendable, Failure: MirroredOperationError>(
        _ operation: @escaping @Sendable () async throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        let result: Result<Value, Failure> = await performInOrder { [self] in
            let sequence = beginWrite()
            let result = await Self.makeResult(of: operation)
            if case .failure(let error) = result, !error.isOutcomeUnknown {
                finishWrite(sequence, replay: nil)
            } else {
                updateProgress { $0.recordGap(through: sequence) }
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
        LedgerExclusiveWork.requireOutside()
        let result = await withCheckedContinuation { (
            continuation: CheckedContinuation<SnapshotResult, Never>
        ) in
            runExclusive { [self] in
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
        // 先進入寫入器的順序：在排他區段內誤用時要立刻回報，不可以先等同一個鎖後面的存檔
        await performInOrder {}
        await pendingWrites.waitUntilIdle()
        await secondaryWrites.waitUntilIdle()
    }
}

// MARK: - Private Method

private extension LedgerWriteCoordinator {

    /// 執行可能失敗的操作，把結果包成值才能帶出排他區段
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

    /// 在排他區段內執行並等待結果
    ///
    /// - Parameters:
    ///   - operation: 呼叫的控制方法，誤用時寫進訊息
    ///   - work: 要執行的工作
    /// - Returns: 工作的結果
    func performInOrder<Output: Sendable>(
        _ operation: StaticString = #function,
        _ work: @escaping @Sendable () async -> Output
    ) async -> Output {
        LedgerExclusiveWork.requireOutside(operation)
        return await withCheckedContinuation { continuation in
            runExclusive {
                continuation.resume(returning: await work())
            }
        }
    }

    /// 等進行中的寫入結束後，在排他區段內執行；立刻返回
    ///
    /// - Parameter work: 要執行的工作
    func runExclusive(_ work: @escaping @Sendable () async -> Void) {
        let exclusiveWork = KotlinReference(LedgerExclusiveWork(work))
        // 另起 `Task` 不繼承取消：在已取消的 `Task` 呼叫 Kotlin 時，工作可能不執行
        // 使用者的存檔會等它結束，所以不沿用呼叫端較低的優先權
        Task(priority: .userInitiated) {
            do {
                try await writer.object.runExclusive(work: exclusiveWork.object)
            } catch {
                // 寫入器不會丟出錯誤，工作也不會；真的發生時至少留下紀錄
                AppLogger.persistence.fault("排他區段沒有正常結束：\(String(describing: error))")
            }
        }
    }

    /// 記下一筆寫入的處理結果
    ///
    /// - Parameters:
    ///   - sequence: 這一筆的序號
    ///   - outcome: 重做的結果
    func resolve(_ sequence: Int64, outcome: MirroredWriteOutcome) {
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
