//
//  LedgerReadProbe.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 以同一個讀取操作各讀兩個資料庫一次並比較，由各 Feature 提供、在 `App/` 註冊
struct LedgerReadProbe: Sendable {

    // MARK: - Properties

    /// 寫進問題紀錄的操作名稱
    let operationName: String

    /// 讀主要來源；存檔會等它讀完，所以另一邊留給回傳的操作讀
    let readPrimary: ReadPrimary
}

// MARK: - Nested Types

extension LedgerReadProbe {

    /// 讀主要來源的內容，讀不出來時丟出錯誤
    typealias ReadPrimary = @Sendable () async throws(PersistenceError) -> CompareSecondary

    /// 讀第二個資料庫並和已讀出的內容比較，可以在寫入恢復之後才執行
    typealias CompareSecondary = @Sendable () async -> MirroredWriteOutcome
}
