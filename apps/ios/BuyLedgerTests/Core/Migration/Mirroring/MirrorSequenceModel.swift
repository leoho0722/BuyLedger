//
//  MirrorSequenceModel.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

@testable import BuyLedger

/// 兩個資料庫的內容、寫入佇列與序號檔的簡化模型，用來走過各種先後與終止的位置
///
/// 內容只記哪幾筆寫入在哪一邊；序號與疑點由正式的 `MirrorSequenceTracker` 處理
struct MirrorSequenceModel: Hashable {

    // MARK: - Properties

    /// 主要來源已經提交的寫入
    private var primaryWrites: Set<Int64> = []

    /// 第二個資料庫已經套用的寫入
    private var secondaryWrites: Set<Int64> = []

    /// 第二個資料庫套用成不同內容的寫入
    private var divergedWrites: Set<Int64> = []

    /// 沒有處理完、不知道有沒有重做，或結果可能受它們影響的寫入
    private(set) var lostWrites: Set<Int64> = []

    /// 沒有遺失時就出現不同結果的寫入，只有它們可以算成語意不符
    private(set) var genuineDifferences: Set<Int64> = []

    /// 還沒重做的寫入
    private var queue: [QueuedWrite] = []

    /// 已經取得序號、主要來源還沒寫完的一筆
    private var runningWrite: Int64?

    /// 還沒結清的快照，沒有時為 `nil`
    private var snapshot: Snapshot?

    /// 主要來源寫完後是否重做
    private var isMirroring = false

    /// 開始過幾筆寫入
    private var startedCount = 0

    /// 正式的追蹤器
    private var tracker: MirrorSequenceTracker

    /// 序號檔的內容，檔案不在時為 `nil`
    private var file: MigrationSequences?

    // MARK: - Init

    /// 建立兩邊都沒有內容的模型
    ///
    /// - Parameter file: 序號檔的內容，檔案不在時為 `nil`
    init(file: MigrationSequences?) {
        self.file = file
        tracker = MirrorSequenceTracker(restoring: file)
        lostWrites = file == nil ? [tracker.intent] : []
    }
}

// MARK: - Nested Types

extension MirrorSequenceModel {

    /// 一個步驟
    enum Step: CaseIterable {

        /// 取得序號並存檔，還沒寫主要來源
        case beginWrite

        /// 主要來源寫入成功
        case commitWrite

        /// 主要來源寫入失敗
        case failWrite

        /// 處理佇列最前面的一筆，結果相同
        case repeatSame

        /// 重做佇列最前面的一筆，結果不同
        case repeatDifferent

        /// 重做佇列最前面的一筆，有寫進去但結果不明
        case repeatUnknown

        /// 佇列最前面的一筆沒有寫進去，結果不明
        case loseUnknown

        /// 沒有疑點時開始重做
        case startIfTrusted

        /// 取快照，之後的寫入留在佇列
        case takeSnapshot

        /// 第二輪比對之前，先重做留在佇列的寫入
        case releaseHeldWrites

        /// 以快照重建第二個資料庫後結清
        case rebuild

        /// 快照的兩邊相同，結清
        case confirmEqual

        /// 停止重做，丟棄佇列
        case stop

        /// 終止後重新啟動
        case terminate
    }

    /// 排在佇列的一筆
    private struct QueuedWrite: Hashable {

        /// 這一筆的序號
        let sequence: Int64

        /// 主要來源是否寫入成功；失敗的不必重做，只算處理完
        let isCommitted: Bool
    }

    /// 取得的快照
    private struct Snapshot: Hashable {

        /// 包含到哪一筆寫入
        let baseline: Int64

        /// 主要來源的內容
        let writes: Set<Int64>

        /// 兩邊的內容是否相同
        let isEqual: Bool

        /// 之後的寫入是否已經可以重做
        var isReleased = false
    }
}

// MARK: - Computed Properties

extension MirrorSequenceModel {

    /// 兩邊的內容是否不同
    var isDifferent: Bool {
        primaryWrites != secondaryWrites || !divergedWrites.isEmpty
    }

    /// 是否沒有等待中的寫入
    var isIdle: Bool {
        queue.isEmpty && runningWrite == nil
    }

    /// 執行中看到的疑點
    var suspicion: MirrorSequenceTracker.Suspicion? {
        tracker.suspicion
    }

    /// 現在終止的話，下次啟動會看到的疑點
    var suspicionAfterTermination: MirrorSequenceTracker.Suspicion? {
        MirrorSequenceTracker(restoring: file).suspicion
    }
}

// MARK: - Internal Method

extension MirrorSequenceModel {

    /// 執行一個步驟，更新追蹤器與存檔的先後和 `LedgerWriteCoordinator` 相同
    ///
    /// - Parameter step: 要執行的步驟
    /// - Returns: 現在能不能執行；不能時內容不變
    mutating func perform(_ step: Step) -> Bool {
        switch step {
        case .beginWrite:
            return beginWrite()

        case .commitWrite:
            return finishPrimaryWrite(isCommitted: true)

        case .failWrite:
            return finishPrimaryWrite(isCommitted: false)

        case .repeatSame, .repeatDifferent, .repeatUnknown, .loseUnknown:
            return repeatNextWrite(step)

        case .startIfTrusted:
            guard !isMirroring, runningWrite == nil, suspicion == nil else {
                return false
            }
            isMirroring = true
            return true

        case .takeSnapshot:
            return takeSnapshot()

        case .releaseHeldWrites:
            guard snapshot?.isReleased == false else {
                return false
            }
            snapshot?.isReleased = true
            return true

        case .rebuild:
            return rebuild()

        case .confirmEqual:
            guard let snapshot, snapshot.isEqual, runningWrite == nil else {
                return false
            }
            settle(through: snapshot.baseline)
            return true

        case .stop:
            return stop()

        case .terminate:
            terminate()
            return true
        }
    }
}

// MARK: - Private Method

private extension MirrorSequenceModel {

    /// 取得下一筆的序號並存檔；最多四筆，狀態的數量才有上限
    ///
    /// - Returns: 現在能不能執行
    mutating func beginWrite() -> Bool {
        guard runningWrite == nil, startedCount < 4 else {
            return false
        }

        startedCount += 1
        let sequence = tracker.beginWrite()
        runningWrite = sequence
        var content = file ?? MigrationSequences()
        content.writeIntent = sequence
        file = content
        return true
    }

    /// 結束主要來源的寫入
    ///
    /// - Parameter isCommitted: 主要來源是否寫入成功
    /// - Returns: 現在能不能執行
    mutating func finishPrimaryWrite(isCommitted: Bool) -> Bool {
        guard let sequence = runningWrite else {
            return false
        }

        runningWrite = nil
        if isCommitted {
            primaryWrites.insert(sequence)
        }
        if isCommitted && !isMirroring {
            lostWrites.insert(sequence)
            tracker.recordGap(through: sequence)
            saveProgress()
        } else {
            queue.append(QueuedWrite(sequence: sequence, isCommitted: isCommitted))
        }
        return true
    }

    /// 處理佇列最前面的一筆
    ///
    /// - Parameter step: 重做的結果
    /// - Returns: 現在能不能執行
    mutating func repeatNextWrite(_ step: Step) -> Bool {
        guard snapshot?.isReleased != false, let write = queue.first,
            write.isCommitted || step == .repeatSame
        else {
            return false
        }

        queue.removeFirst()
        let sequence = write.sequence
        if write.isCommitted && step != .loseUnknown {
            secondaryWrites.insert(sequence)
        }
        switch step {
        case .repeatDifferent:
            divergedWrites.insert(sequence)
            if lostWrites.isEmpty {
                genuineDifferences.insert(sequence)
            } else {
                // 可能是前面遺失的寫入造成的，和遺失一起等比對
                lostWrites.insert(sequence)
            }
            tracker.recordDifference(at: sequence)

        case .repeatUnknown, .loseUnknown:
            lostWrites.insert(sequence)
            tracker.recordGap(through: sequence)

        default:
            break
        }
        tracker.resolve(sequence)
        saveProgress()
        return true
    }

    /// 取快照；之前的寫入都已經處理完
    ///
    /// - Returns: 現在能不能執行
    mutating func takeSnapshot() -> Bool {
        guard snapshot == nil, isIdle else {
            return false
        }

        isMirroring = true
        snapshot = Snapshot(
            baseline: tracker.intent,
            writes: primaryWrites,
            isEqual: !isDifferent
        )
        return true
    }

    /// 以快照重建第二個資料庫後結清
    ///
    /// - Returns: 現在能不能執行
    mutating func rebuild() -> Bool {
        guard let snapshot, !snapshot.isReleased, runningWrite == nil else {
            return false
        }

        secondaryWrites = snapshot.writes
        divergedWrites = []
        settle(through: snapshot.baseline)
        return true
    }

    /// 結清到指定的一筆為止
    ///
    /// - Parameter baseline: 確認相同的快照包含到哪一筆寫入
    mutating func settle(through baseline: Int64) {
        lostWrites = lostWrites.filter { $0 > baseline }
        genuineDifferences = genuineDifferences.filter { $0 > baseline }
        snapshot = nil
        tracker.settle(through: baseline)
        saveProgress()
    }

    /// 停止重做，丟棄佇列
    ///
    /// - Returns: 現在能不能執行
    mutating func stop() -> Bool {
        guard isMirroring, runningWrite == nil else {
            return false
        }

        isMirroring = false
        snapshot = nil
        if !queue.isEmpty {
            lostWrites.formUnion(queue.map(\.sequence))
            queue = []
            tracker.recordGap(through: tracker.intent)
            saveProgress()
        }
        return true
    }

    /// 終止後以序號檔的內容重新啟動，還沒處理完的寫入都不見了
    mutating func terminate() {
        lostWrites.formUnion(queue.map(\.sequence))
        if let runningWrite {
            lostWrites.insert(runningWrite)
        }
        queue = []
        runningWrite = nil
        snapshot = nil
        isMirroring = false
        tracker = MirrorSequenceTracker(restoring: file)
    }

    /// 把處理的進度寫進序號檔
    mutating func saveProgress() {
        var content = file ?? MigrationSequences()
        if let applied = tracker.persistableApplied {
            content.secondaryApplied = applied
        }
        content.unresolvedMismatch = tracker.mismatchEnd
        file = content
    }
}
