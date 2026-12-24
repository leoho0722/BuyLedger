//
//  MigrationSequences.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 序號檔記錄的內容：打算寫入與已經套用到的序號
struct MigrationSequences: Equatable, Decodable, Sendable {

    // MARK: - Properties

    /// 最後一筆打算寫入的序號
    var writeIntent: Int64

    /// 另一個資料庫已經套用到的序號
    var secondaryApplied: Int64
}

// MARK: - Nested Types

extension MigrationSequences {

    /// 序號檔內各欄位的鍵名
    enum CodingKeys: String, CodingKey {

        /// 打算寫入的序號
        case writeIntent = "writeIntentSequence"

        /// 已經套用的序號
        case secondaryApplied = "secondaryAppliedSequence"
    }
}
