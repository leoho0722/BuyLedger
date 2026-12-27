//
//  LegacyStoreLag.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 停止寫回時 SwiftData 可能少了最後幾筆的原因；原始值寫進問題紀錄，不含個人內容
enum LegacyStoreLag: String, CaseIterable, Sendable {

    /// 沒有寫回的序號，不能確定兩邊相同
    case sequenceMissing

    /// 有寫入還沒寫回
    case writeBackBehind

    /// 寫回的結果不同，還沒有再比對過
    case unresolvedMismatch

    /// 把資料寫回 SwiftData 的動作沒有做完
    case landingUnfinished

    /// 改用共用資料庫的時候沒有比對兩邊
    case notCompared
}

// MARK: - Init

extension LegacyStoreLag {

    /// 依之前的版本留下的紀錄判斷；確定 SwiftData 有全部的寫入時為 `nil`
    ///
    /// - Parameters:
    ///   - sequences: 序號檔的內容，檔案不存在或讀不懂時為 `nil`
    ///   - isLandingUnfinished: 是否有沒有完成的寫回
    init?(sequences: MigrationSequences?, isLandingUnfinished: Bool) {
        guard let sequences, sequences.hasWriteBackRecord else {
            self = .sequenceMissing
            return
        }

        if sequences.writeIntent != sequences.secondaryApplied {
            self = .writeBackBehind
        } else if sequences.unresolvedMismatch != nil {
            self = .unresolvedMismatch
        } else if isLandingUnfinished {
            self = .landingUnfinished
        } else {
            return nil
        }
    }
}
