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

    /// 已經讀過主要來源、還沒讀第二個資料庫的探針
    struct PendingRead: Sendable {

        /// 寫進問題紀錄的操作名稱
        let operationName: String

        /// 讀第二個資料庫並和主要來源的結果比較
        let compareSecondary: CompareSecondary

        // MARK: - Internal Method

        /// 讀第二個資料庫，並把不同的結果轉成問題紀錄
        ///
        /// - Returns: 結果不同時的問題，只有一邊交回的紀錄各記一個；相同時是空的
        func findIssues() async -> [MigrationIssue] {
            switch await compareSecondary() {
            case .same:
                return []

            case .different(let difference):
                let detail = difference.detail(of: operationName)
                guard !difference.unmatchedRecords.isEmpty else {
                    return [MigrationIssue(.shadowReadMismatch, detail: detail)]
                }
                return difference.unmatchedRecords.map { record in
                    MigrationIssue(
                        .shadowReadMismatch,
                        entity: record.entity,
                        reference: record.id.text,
                        detail: detail
                    )
                }

            case .unknown:
                return [MigrationIssue(.shadowReadMismatch, detail: operationName)]
            }
        }
    }
}

// MARK: - Internal Method

extension LedgerReadProbe {

    /// 讀主要來源，第二個資料庫留給回傳的探針讀
    ///
    /// - Returns: 還沒讀第二個資料庫的探針
    /// - Throws: 主要來源讀不出來時丟出 `PersistenceError`
    func read() async throws(PersistenceError) -> PendingRead {
        PendingRead(operationName: operationName, compareSecondary: try await readPrimary())
    }
}
