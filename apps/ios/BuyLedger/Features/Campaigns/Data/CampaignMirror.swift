//
//  CampaignMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared

/// 依主要來源讀寫開團，並可以比較兩個資料庫的讀取結果
struct CampaignMirror: Sendable {

    // MARK: - Properties

    /// 兩個資料庫的開團 Service
    let pair: MirroredPair<CampaignService>
}

// MARK: - Init

extension CampaignMirror {

    /// 以兩個資料庫建立；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - database: SwiftData 的資料庫
    ///   - environment: 共用模組的物件
    ///   - mirroring: 決定主要來源與要求比對的方式
    init(
        database: any BuyLedgerDatabaseProtocol,
        environment: KotlinReference<SharedEnvironment>,
        mirroring: LedgerMirroring
    ) {
        let adapter = SharedCampaignAdapter(
            environment: environment,
            onUnreadableResult: mirroring.confirmUnreadableWrite
        )
        pair = MirroredPair(
            legacy: .swiftData(database: database),
            shared: adapter.service,
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension CampaignMirror {

    /// 讀寫都用主要來源的開團 Service
    var service: CampaignService {
        CampaignService(
            fetchCampaigns: { () throws(PersistenceError) in
                try await pair.read { service throws(PersistenceError) in
                    try await service.fetchCampaigns()
                }
            },
            saveCampaign: { campaign throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.saveCampaign(campaign)
                }
            },
            removeCampaign: { id, name throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.removeCampaign(id, name)
                }
            },
            renameCampaign: { campaign, previousName throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.renameCampaign(campaign, previousName)
                }
            },
            fetchReminderLinks: { () throws(PersistenceError) in
                try await pair.read { service throws(PersistenceError) in
                    try await service.fetchReminderLinks()
                }
            },
            saveReminderLink: { campaignID, link throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.saveReminderLink(campaignID, link)
                }
            },
            removeReminderLink: { campaignID throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.removeReminderLink(campaignID)
                }
            }
        )
    }

    /// 比較兩個資料庫讀取結果的探針
    var readProbes: [LedgerReadProbe] {
        [
            pair.readProbe("fetchCampaigns", describing: describe(campaigns:)) {
                service throws(PersistenceError) in
                try await service.fetchCampaigns()
            },
            pair.readProbe("fetchReminderLinks", describing: describe(reminderLinks:)) {
                service throws(PersistenceError) in
                try await service.fetchReminderLinks()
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
