//
//  CampaignMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared

/// 比較兩個資料庫讀取開團的結果，只用在資料遷移的比對
struct CampaignMirror: Sendable {

    // MARK: - Properties

    /// 兩個資料庫的開團讀取
    let pair: MirroredPair<Reads>
}

// MARK: - Nested Types

extension CampaignMirror {

    /// 一個資料庫要比較的讀取
    struct Reads: Sendable {

        /// 讀取全部開團
        let fetchCampaigns: CampaignService.FetchCampaigns

        /// 讀取全部開團的提醒
        let fetchReminderLinks: CampaignService.FetchReminderLinks
    }
}

// MARK: - Init

extension CampaignMirror {

    /// 以兩個資料庫建立；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - database: SwiftData 的資料庫
    ///   - environment: 共用模組的物件
    ///   - mirroring: 決定先讀哪一個資料庫
    init(
        database: any BuyLedgerDatabaseProtocol,
        environment: KotlinReference<SharedEnvironment>,
        mirroring: LedgerMirroring
    ) {
        let legacy = CampaignService.swiftData(database: database)
        let shared = SharedCampaignReader(environment: environment)
        pair = MirroredPair(
            legacy: Reads(
                fetchCampaigns: legacy.fetchCampaigns,
                fetchReminderLinks: legacy.fetchReminderLinks
            ),
            shared: Reads(
                fetchCampaigns: shared.fetchCampaigns,
                fetchReminderLinks: shared.fetchReminderLinks
            ),
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension CampaignMirror {

    /// 比較兩個資料庫讀取結果的探針
    var readProbes: [LedgerReadProbe] {
        [
            pair.readProbe("fetchCampaigns", describing: describe(campaigns:)) {
                reads throws(PersistenceError) in
                try await reads.fetchCampaigns()
            },
            pair.readProbe("fetchReminderLinks", describing: describe(reminderLinks:)) {
                reads throws(PersistenceError) in
                try await reads.fetchReminderLinks()
            },
        ]
    }
}

// MARK: - Private Method

private extension CampaignMirror {

    /// 攤平開團，保留交回的順序
    ///
    /// - Parameter campaigns: 依交回順序的開團
    /// - Returns: 可以比較的內容
    func describe(campaigns: [Campaign]) -> ReturnedContent {
        ReturnedContent(
            records: campaigns.map { DatasetLine(LegacyCampaign(CampaignRecord(campaign: $0))) }
        )
    }

    /// 攤平提醒，字典沒有順序，依開團編號排序後再比
    ///
    /// - Parameter reminderLinks: 以開團編號對應提醒的字典
    /// - Returns: 可以比較的內容
    func describe(reminderLinks: [String: CampaignReminderLink]) -> ReturnedContent {
        ReturnedContent(
            records: reminderLinks
                .sorted { $0.key.precedesInUTF8($1.key) }
                .map { campaignID, link in
                    DatasetLine(
                        LegacyReminderLink(
                            campaignID: campaignID,
                            eventIdentifier: link.eventIdentifier,
                            reminderTimestamp: link.reminderTimestamp
                        )
                    )
                }
        )
    }
}
