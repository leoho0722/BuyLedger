//
//  MigrationSequences.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 序號檔記錄的內容：寫入的序號，以及啟動時的準備有沒有做完
///
/// 預設值的兩個序號不相等：檔案不在時不能確定兩邊相同，先寫其他欄位也不可以把這個事實蓋掉
struct MigrationSequences: Hashable, Sendable {

    // MARK: - Properties

    /// 最後一筆打算寫入的序號
    var writeIntent: Int64 = 1

    /// 另一個資料庫已經套用到的序號
    var secondaryApplied: Int64 = 0

    /// 另一個資料庫的結果不同、還沒比對的最後一筆，沒有時為 `nil`
    var unresolvedMismatch: Int64?

    /// 連續幾次啟動沒有做完共用資料庫的準備
    var unfinishedLaunchCount = 0

    /// 共用資料庫可能是唯一有訂單的一份，重建時要移開它保留，不可以就地清空
    var keepsLedgerOnRebuild = false
}

// MARK: - Nested Types

extension MigrationSequences {

    /// 序號檔內各欄位的鍵名
    enum CodingKeys: String, CodingKey {

        /// 打算寫入的序號
        case writeIntent = "writeIntentSequence"

        /// 已經套用的序號
        case secondaryApplied = "secondaryAppliedSequence"

        /// 還沒比對的不同結果
        case unresolvedMismatch = "unresolvedMismatchSequence"

        /// 連續沒有做完準備的啟動次數
        case unfinishedLaunchCount

        /// 重建時要保留共用資料庫
        case keepsLedgerOnRebuild
    }
}

// MARK: - Decodable

extension MigrationSequences: Decodable {

    /// 從序號檔的內容建立
    ///
    /// - Parameter decoder: 序號檔的解碼器
    /// - Throws: 缺少兩個序號或欄位型別不符時丟出 `DecodingError`
    init(from decoder: any Decoder) throws(any Error) {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        writeIntent = try container.decode(Int64.self, forKey: .writeIntent)
        secondaryApplied = try container.decode(Int64.self, forKey: .secondaryApplied)
        unresolvedMismatch = try container.decodeIfPresent(Int64.self, forKey: .unresolvedMismatch)
        unfinishedLaunchCount = try container.decodeIfPresent(
            Int.self,
            forKey: .unfinishedLaunchCount
        ) ?? 0
        keepsLedgerOnRebuild = try container.decodeIfPresent(
            Bool.self,
            forKey: .keepsLedgerOnRebuild
        ) ?? false
    }
}
