//
//  LaunchRecord.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

/// 啟動紀錄的內容，帳本打不開時也讀得到；不含帳本的內容與檔案路徑
struct LaunchRecord: Codable, Equatable, Sendable {

    // MARK: - Properties

    /// 還沒做完的移開；沒有時為 `nil`
    var unfinishedMove: UnfinishedMove?

    /// 連續幾次在開啟帳本的途中結束
    var interruptionCount = 0

    /// 有沒有成功開啟過帳本；開啟過而帳本不見時，不可以當成第一次使用
    var hasOpenedLedger = false

    /// 使用者是否同意從空白帳本開始；新的帳本可以使用之後撤回
    var hasConfirmedEmptyLedger = false

    /// 舊版 App 留下的檔案可不可以刪除
    var legacyFiles = LegacyFileStatus.unconfirmed
}

// MARK: - Nested Types

extension LaunchRecord {

    /// 還沒做完的移開
    struct UnfinishedMove: Codable, Equatable, Sendable {

        /// 移開後的目錄名稱
        let directoryName: String

        /// 移開之前不能使用的原因，是 `LaunchFailureReason` 的名稱
        let reasonName: String
    }

    /// 舊版 App 留下的檔案可不可以刪除；名稱會寫進檔案，不可以改名
    enum LegacyFileStatus: String, Codable, Sendable {

        /// 帳本還沒有確認可以使用
        case unconfirmed

        /// 之前有一次啟動確認過，再確認一次就可以刪除
        case confirmedOnce

        /// 可能是唯一的一份資料，不自動刪除
        case kept
    }
}
