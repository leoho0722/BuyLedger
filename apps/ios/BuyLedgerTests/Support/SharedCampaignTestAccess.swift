//
//  SharedCampaignTestAccess.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedDebugSupport
import Foundation

@testable import BuyLedger

/// 測試準備與讀回共用資料庫的開團與行事曆提醒
struct SharedCampaignTestAccess: Sendable {

    // MARK: - Properties

    /// 讀回內容的方式
    private let reader: SharedContentTestReader

    /// 寫入內容的方式
    private let writer: SharedContentTestWriter

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameter environment: 共用模組的物件，資料庫要已經開啟
    init(environment: KotlinReference<SharedEnvironment>) {
        reader = SharedContentTestReader(environment: environment)
        writer = SharedContentTestWriter(environment: environment)
    }
}

// MARK: - Internal Method

extension SharedCampaignTestAccess {

    /// 讀取全部開團
    ///
    /// - Returns: 開團
    /// - Throws: 讀取失敗或有讀不懂的值時丟出錯誤
    func fetchCampaigns() async throws -> [Campaign] {
        try await reader.read().object.campaigns.map { try SharedContentTestDecoder().decode($0) }
    }

    /// 讀取全部行事曆提醒
    ///
    /// - Returns: 開團編號對應的行事曆提醒
    /// - Throws: 讀取失敗時丟出錯誤
    func fetchReminderLinks() async throws -> [String: CampaignReminderLink] {
        try await reader.read().object.reminderLinks.reduce(into: [:]) { links, link in
            links[link.campaignId] = SharedContentTestDecoder().decode(link)
        }
    }

    /// 放進一筆開團，名稱改變時訂單上的名稱跟著改
    ///
    /// - Parameter campaign: 開團
    /// - Throws: 名稱已經被另一筆開團使用，或內容沒有寫入時丟出錯誤
    func putCampaign(_ campaign: Campaign) async throws {
        try await writer.write { writer in
            try await writer.object.putCampaign(
                campaign: SharedContentTestConverter().convert(campaign)
            )
        }
    }

    /// 像匯入之前的帳本一樣放進新的開團，允許名稱相同；已經建立的 Store 不會收到變更
    ///
    /// - Parameter campaigns: 開團，編號都還不存在
    /// - Throws: 編號已經存在，或內容沒有寫入時丟出錯誤
    func importCampaigns(_ campaigns: [Campaign]) async throws {
        try await writer.write { writer in
            try await writer.object.importCampaigns(
                campaigns: campaigns.map { SharedContentTestConverter().convert($0) }
            )
        }
    }

    /// 刪除一筆開團，訂單上的名稱與行事曆提醒一起移除
    ///
    /// - Parameter id: 開團編號；不存在時不改變內容
    /// - Throws: 內容沒有寫入時丟出錯誤
    func removeCampaign(_ id: Campaign.ID) async throws {
        try await writer.write { writer in
            try await writer.object.removeCampaign(campaignId: id)
        }
    }

    /// 放進一筆開團的行事曆提醒
    ///
    /// - Parameters:
    ///   - link: 行事曆提醒
    ///   - campaignID: 開團編號
    /// - Throws: 沒有這筆開團或內容沒有寫入時丟出錯誤
    func putReminderLink(
        _ link: CampaignReminderLink,
        forCampaign campaignID: Campaign.ID
    ) async throws {
        try await writer.write { writer in
            try await writer.object.putReminderLink(
                link: SharedData.RawReminderLink(
                    campaignId: campaignID,
                    eventIdentifier: link.eventIdentifier,
                    reminderEpochMillis: EpochMilliseconds(link.reminderTimestamp).value
                )
            )
        }
    }
}
