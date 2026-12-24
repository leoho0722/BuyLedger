//
//  LedgerWriteSnapshot.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 主要來源在某一筆寫入之後的內容；第二個資料庫也停在同一筆
struct LedgerWriteSnapshot<Content: Sendable>: Sendable {

    // MARK: - Properties

    /// 讀出的內容
    let content: Content

    /// 內容包含到哪一筆寫入；確認兩邊相同後，以它結清疑點
    let baseline: Int64

    /// 這時兩邊可能不同的原因，沒有疑點時為 `nil`
    let suspicion: MirrorSequenceTracker.Suspicion?
}
