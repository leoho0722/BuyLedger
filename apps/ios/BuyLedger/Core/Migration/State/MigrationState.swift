//
//  MigrationState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 遷移狀態檔記錄的內容
struct MigrationState: Equatable, Sendable {

    // MARK: - Properties

    /// 目前以哪一個資料庫為主
    var primaryStore: MigrationPrimaryStore

    /// 最後一次改寫狀態檔的 App 組建版號
    var writerBuild: String

    /// 共用資料庫是否有還沒寫回 SwiftData 的資料
    var hasUnlandedSharedData: Bool

    /// 正在把共用資料庫移到哪個目錄，沒有進行中的移開時為 `nil`
    var pendingMoveAsideDirectoryName: String?

    /// 最近一次改用共用資料庫為主的時間
    var switchedAt: EpochMilliseconds?

    /// 最近一次把資料寫回 SwiftData 的時間
    var landedAt: EpochMilliseconds?

    /// 連續幾次匯入開始之後沒有結束，例如 App 在匯入中途被關閉
    var unfinishedImportCount = 0

    /// 上一次中止的切換當時 SwiftData 的資料集 checksum，沒有中止過或已經切換時為 `nil`
    var lastSwitchAttemptSourceChecksum: String?
}

// MARK: - Nested Types

extension MigrationState {

    /// 狀態檔內各欄位的鍵名
    enum CodingKeys: String, CodingKey {

        /// 檔案的格式版本
        case schemaVersion

        /// 目前的主要來源
        case primaryStore

        /// 寫入者的組建版號
        case writerBuild

        /// 是否有尚未寫回的資料
        case hasUnlandedSharedData = "everSharedPrimary"

        /// 進行中的移開目錄
        case pendingMoveAsideDirectoryName = "pendingMoveAside"

        /// 改用共用資料庫的時間
        case switchedAt

        /// 寫回 SwiftData 的時間
        case landedAt

        /// 連續沒有結束的匯入次數
        case unfinishedImportCount

        /// 上一次中止的切換當時的 checksum
        case lastSwitchAttemptSourceChecksum
    }
}

// MARK: - Computed Properties

extension MigrationState {

    /// 推斷時打不開共用資料庫，只能先當成以它為主；讀得到它的紀錄之後要重新推斷
    var isPrimaryUnconfirmed: Bool {
        primaryStore == .shared && switchedAt == nil
    }
}

// MARK: - Decodable

extension MigrationState: Decodable {

    /// 從狀態檔的內容建立
    ///
    /// - Parameter decoder: 狀態檔的解碼器
    /// - Throws: 缺少必要欄位或欄位型別不符時丟出 `DecodingError`
    init(from decoder: any Decoder) throws(any Error) {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        primaryStore = try container.decode(MigrationPrimaryStore.self, forKey: .primaryStore)
        writerBuild = try container.decodeIfPresent(String.self, forKey: .writerBuild) ?? ""
        hasUnlandedSharedData = try container.decode(Bool.self, forKey: .hasUnlandedSharedData)
        pendingMoveAsideDirectoryName = try container.decodeIfPresent(
            String.self,
            forKey: .pendingMoveAsideDirectoryName
        )
        switchedAt = try container.decodeIfPresent(Int64.self, forKey: .switchedAt)
            .map { EpochMilliseconds($0) }
        landedAt = try container.decodeIfPresent(Int64.self, forKey: .landedAt)
            .map { EpochMilliseconds($0) }
        unfinishedImportCount = try container.decodeIfPresent(
            Int.self,
            forKey: .unfinishedImportCount
        ) ?? 0
        lastSwitchAttemptSourceChecksum = try container.decodeIfPresent(
            String.self,
            forKey: .lastSwitchAttemptSourceChecksum
        )
    }
}
