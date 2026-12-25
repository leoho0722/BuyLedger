//
//  SharedCampaignReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData

/// 讀取共用資料庫的開團與提醒，用在依名稱找開團與資料遷移的比對
struct SharedCampaignReader: Sendable {

    // MARK: - Properties

    /// 共用模組的開團讀寫
    private let ledger: KotlinReference<SharedData.CampaignLedger>

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameter environment: 共用模組的物件
    init(environment: KotlinReference<SharedEnvironment>) {
        ledger = KotlinReference(environment.object.campaignLedger())
    }
}

// MARK: - Internal Method

extension SharedCampaignReader {

    /// 讀取全部開團，順序和 SwiftData 相同
    ///
    /// - Returns: 全部開團
    /// - Throws: 讀取失敗或有讀不懂的值時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func fetchCampaigns() async throws(PersistenceError) -> [Campaign] {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await ledger.object.fetchCampaigns()
            }
            switch result.sealedType() {
            case .loaded(let result):
                return try result.value.campaigns.map { campaign throws(SharedLedgerError) in
                    try SharedRecordDecoder().decode(campaign)
                }

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 讀取全部開團的提醒
    ///
    /// - Returns: 以開團編號對應提醒的字典
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func fetchReminderLinks() async throws(PersistenceError) -> [String: CampaignReminderLink] {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await ledger.object.fetchReminderLinks()
            }
            switch result.sealedType() {
            case .loaded(let result):
                return result.value.links.reduce(into: [:]) { links, link in
                    links[link.campaignId] = SharedRecordDecoder().decode(link)
                }

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }
}
