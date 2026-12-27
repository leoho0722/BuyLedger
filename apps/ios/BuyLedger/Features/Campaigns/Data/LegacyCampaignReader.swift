//
//  LegacyCampaignReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData

/// 讀取 SwiftData 的開團與提醒，只用在切換之前和共用資料庫比對
struct LegacyCampaignReader: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - Internal Method

extension LegacyCampaignReader {

    /// 讀取全部開團，依開團日期由新到舊排序，日期相同時依編號
    ///
    /// - Returns: 全部開團
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`；
    ///   資料解碼失敗時丟出 `.fetchFailed(underlying: RecordDecodingError)`
    func fetchCampaigns() async throws(PersistenceError) -> [Campaign] {
        try await database.read { context throws(PersistenceError) in
            let descriptor = FetchDescriptor<CampaignRecord>(sortBy: [
                SortDescriptor(\.openDate, order: .reverse),
                // 預設的字串比較隨語系改變且數字依數值比較，指定位元組順序才和共用模組的讀取順序相同
                SortDescriptor(\.id, comparator: .lexical),
            ])
            let records = try PersistenceError.mapFetch {
                try context.fetch(descriptor)
            }
            return try records.map { record throws(PersistenceError) in
                try record.toDomain()
            }
        }
    }

    /// 讀取全部開團的提醒
    ///
    /// - Returns: 以開團編號對應提醒的字典
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`
    func fetchReminderLinks() async throws(PersistenceError) -> [String: CampaignReminderLink] {
        try await database.read { context throws(PersistenceError) in
            let records = try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<CampaignReminderRecord>())
            }
            return records.reduce(into: [String: CampaignReminderLink]()) { links, record in
                links[record.campaignID] = CampaignReminderLink(
                    eventIdentifier: record.eventIdentifier,
                    reminderTimestamp: record.reminderTimestamp
                )
            }
        }
    }
}
