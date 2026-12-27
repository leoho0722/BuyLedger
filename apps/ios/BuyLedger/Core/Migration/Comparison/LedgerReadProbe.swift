//
//  LedgerReadProbe.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 以同一個讀取操作各讀兩個資料庫一次並比較，由各 Feature 提供、在 `App/` 註冊；切換之前使用
struct LedgerReadProbe: Sendable {

    // MARK: - Properties

    /// 寫進問題紀錄的操作名稱
    let operationName: String

    /// 讀 SwiftData，共用資料庫留給回傳的操作讀
    let readLegacy: ReadLegacy
}

// MARK: - Nested Types

extension LedgerReadProbe {

    /// 讀 SwiftData 的內容，讀不出來時丟出錯誤
    typealias ReadLegacy = @Sendable () async throws(PersistenceError) -> CompareShared

    /// 讀共用資料庫並和已讀出的內容比較
    typealias CompareShared = @Sendable () async -> MirroredReadOutcome

    /// 已經讀過 SwiftData、還沒讀共用資料庫的探針
    struct PendingRead: Sendable {

        /// 寫進問題紀錄的操作名稱
        let operationName: String

        /// 讀共用資料庫並和 SwiftData 的結果比較
        let compareShared: CompareShared

        /// 讀共用資料庫，並把不同的結果轉成問題紀錄
        ///
        /// - Returns: 結果不同時的問題，只有一邊交回的紀錄各記一個；相同時是空的
        func findIssues() async -> [MigrationIssue] {
            switch await compareShared() {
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

    /// 讀 SwiftData，共用資料庫留給回傳的探針讀
    ///
    /// - Returns: 還沒讀共用資料庫的探針
    /// - Throws: SwiftData 讀不出來時丟出 `PersistenceError`
    func read() async throws(PersistenceError) -> PendingRead {
        PendingRead(operationName: operationName, compareShared: try await readLegacy())
    }
}
