//
//  MirrorSequenceTracker.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 記住第二個資料庫處理到哪一筆寫入，以及有沒有還沒查清楚的差異
///
/// 只要兩邊的內容可能不同，寫進序號檔的內容就一定看得出來，App 在任何時候終止都能在下次啟動時發現
///
/// - Note: 裝回沒有寫入序號的版本時例外，那段期間的寫入要等下一次比對才會發現
struct MirrorSequenceTracker: Hashable, Sendable {

    // MARK: - Properties

    /// 最後一筆寫入的序號
    private(set) var intent: Int64

    /// 處理完的最後一筆；沒有缺口時，之前的全部都處理過
    private(set) var resolved: Int64

    /// 缺口的最後一筆；到這一筆為止，可能有寫入沒有重做
    private(set) var gapEnd: Int64?

    /// 重做的結果不同的最後一筆
    private(set) var mismatchEnd: Int64?

    // MARK: - Init

    /// 由序號檔的內容還原；檔案不在或兩個序號不等時，視為有缺口
    ///
    /// - Parameter stored: 序號檔的內容，檔案不在或讀不懂時為 `nil`
    init(restoring stored: MigrationSequences?) {
        let sequences = stored ?? MigrationSequences()
        intent = max(sequences.writeIntent, sequences.secondaryApplied)
        resolved = sequences.secondaryApplied
        gapEnd = sequences.writeIntent == sequences.secondaryApplied ? nil : intent
        mismatchEnd = sequences.unresolvedMismatch
    }
}

// MARK: - Nested Types

extension MirrorSequenceTracker {

    /// 兩邊可能不同的原因
    enum Suspicion: Equatable, Sendable {

        /// 有寫入沒有重做，或不知道有沒有重做
        case lostWrites

        /// 重做的結果和主要來源不同
        case difference
    }
}

// MARK: - Computed Properties

extension MirrorSequenceTracker {

    /// 兩邊可能不同的原因，沒有疑點時為 `nil`；兩種都有時以結果不同為準
    var suspicion: Suspicion? {
        if mismatchEnd != nil {
            return .difference
        }
        return gapEnd == nil ? nil : .lostWrites
    }

    /// 可以寫進序號檔的「已套用」序號；有缺口時為 `nil`，檔案要維持原本的值
    var persistableApplied: Int64? {
        gapEnd == nil ? resolved : nil
    }
}

// MARK: - Internal Method

extension MirrorSequenceTracker {

    /// 開始一筆寫入
    ///
    /// - Returns: 這一筆的序號
    mutating func beginWrite() -> Int64 {
        intent += 1
        return intent
    }

    /// 一筆寫入處理完了，包含主要來源沒寫成功、不必重做的
    ///
    /// - Parameter sequence: 這一筆的序號
    mutating func resolve(_ sequence: Int64) {
        resolved = max(resolved, sequence)
    }

    /// 到這一筆為止，有寫入沒有重做，或不知道有沒有重做
    ///
    /// - Parameter sequence: 最後一筆的序號
    mutating func recordGap(through sequence: Int64) {
        gapEnd = max(gapEnd ?? sequence, sequence)
    }

    /// 這一筆的結果不同；已經有缺口時分不出是不是缺口造成的，只延長缺口
    ///
    /// - Parameter sequence: 這一筆的序號
    mutating func recordDifference(at sequence: Int64) {
        guard gapEnd == nil else {
            recordGap(through: sequence)
            return
        }

        mismatchEnd = max(mismatchEnd ?? sequence, sequence)
    }

    /// 兩邊到這一筆為止已經確認相同；之後才發生的疑點保留
    ///
    /// - Parameter sequence: 確認到哪一筆
    mutating func settle(through sequence: Int64) {
        resolve(sequence)
        if let gapEnd, gapEnd <= sequence {
            self.gapEnd = nil
        }
        if let mismatchEnd, mismatchEnd <= sequence {
            self.mismatchEnd = nil
        }
    }
}
