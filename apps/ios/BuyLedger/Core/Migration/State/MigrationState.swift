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

    /// 共用資料庫是否有 SwiftData 沒有的資料，有時不可以清空它
    var hasUnlandedSharedData: Bool

    /// 正在把共用資料庫移到哪個目錄，沒有進行中的移開時為 `nil`
    var pendingMoveAsideDirectoryName: String?

    /// 最近一次改用共用資料庫為主的時間
    var switchedAt: EpochMilliseconds?

    /// 最近一次改回以 SwiftData 為主的時間
    var landedAt: EpochMilliseconds?

    /// SwiftData 退役的紀錄，還沒有退役時為 `nil`；是否仍然有效由 `isLegacyStoreRetired` 判斷
    var retirement: LegacyStoreRetirement?

    /// 連續幾次匯入開始之後沒有結束，例如 App 在匯入中途被關閉
    var unfinishedImportCount = 0

    /// 上一次中止的切換當時 SwiftData 的資料集 checksum，沒有中止過或已經切換時為 `nil`
    var lastMismatchedLegacyChecksum: String?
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

        /// 改回以 SwiftData 為主的時間
        case landedAt

        /// 停止寫回 SwiftData 的時間
        case writeBackStoppedAt

        /// SwiftData 退役的時間
        case legacyStoreRetiredAt

        /// SwiftData 的資料截至什麼時候
        case legacyDataThrough

        /// 連續沒有結束的匯入次數
        case unfinishedImportCount

        /// 上一次中止的切換當時的 checksum；字串是狀態檔的欄位名稱，改掉就讀不到之前的紀錄
        case lastMismatchedLegacyChecksum = "lastSwitchAttemptSourceChecksum"
    }
}

// MARK: - Computed Properties

extension MigrationState {

    /// 推斷時打不開共用資料庫，只能先當成以它為主；讀得到它的紀錄之後要重新推斷
    var isPrimaryUnconfirmed: Bool {
        primaryStore == .shared && switchedAt == nil
    }

    /// SwiftData 已經退役；之後又改回以它為主時，舊的紀錄不算
    var isLegacyStoreRetired: Bool {
        retirement?.isValid(landedAt: landedAt) ?? false
    }
}

// MARK: - Internal Method

extension MigrationState {

    /// 以共用資料庫為主時要不要寫入新的退役紀錄：沒有有效的紀錄，或之後又切換或比對過
    ///
    /// - Parameter lastMatchedAt: 共用資料庫記錄的兩邊上次相同的時間；退役之後不再比對，比退役晚代表裝回過仍會寫回的版本，
    ///   SwiftData 有較新的資料
    /// - Returns: 要寫入時為 `true`
    func isRetirementNeeded(lastMatchedAt: EpochMilliseconds?) -> Bool {
        guard isLegacyStoreRetired, let retirement else {
            return true
        }
        return [switchedAt, lastMatchedAt].compactMap(\.self).contains { $0 > retirement.retiredAt }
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
        if let stoppedAt = try container.decodeIfPresent(Int64.self, forKey: .writeBackStoppedAt),
           let retiredAt = try container.decodeIfPresent(Int64.self, forKey: .legacyStoreRetiredAt),
           let dataThrough = try container.decodeIfPresent(Int64.self, forKey: .legacyDataThrough) {
            // 三個時間一起寫入，少了任何一個就當成沒有，之後重新寫入
            retirement = LegacyStoreRetirement(
                writeBackStoppedAt: EpochMilliseconds(stoppedAt),
                retiredAt: EpochMilliseconds(retiredAt),
                dataThrough: EpochMilliseconds(dataThrough)
            )
        }
        unfinishedImportCount = try container.decodeIfPresent(
            Int.self,
            forKey: .unfinishedImportCount
        ) ?? 0
        lastMismatchedLegacyChecksum = try container.decodeIfPresent(
            String.self,
            forKey: .lastMismatchedLegacyChecksum
        )
    }
}
