//
//  CampaignMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 讓開團的寫入先後在 SwiftData 與共用資料庫執行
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
    ///   - database: 主要來源的資料庫
    ///   - mirroring: 在共用資料庫重做寫入的方式
    init(database: any BuyLedgerDatabaseProtocol, mirroring: LedgerMirroring) {
        pair = MirroredPair(
            primary: .swiftData(database: database),
            secondary: SharedCampaignAdapter(environment: mirroring.environment).service,
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension CampaignMirror {

    /// 讀取只用主要來源，寫入在兩邊各做一次的開團 Service
    var service: CampaignService {
        CampaignService(
            fetchCampaigns: pair.primary.fetchCampaigns,
            saveCampaign: { campaign throws(PersistenceError) in
                try await pair.write("saveCampaign") { service throws(PersistenceError) in
                    try await service.saveCampaign(campaign)
                }
            },
            removeCampaign: { id, name throws(PersistenceError) in
                try await pair.write(
                    "removeCampaign",
                    describing: { eventIdentifier in
                        ReturnedContent(
                            fields: ["eventIdentifier": eventIdentifier.map { .string($0) } ?? .null]
                        )
                    }
                ) { service throws(PersistenceError) in
                    try await service.removeCampaign(id, name)
                }
            },
            renameCampaign: { campaign, previousName throws(PersistenceError) in
                try await pair.write("renameCampaign") { service throws(PersistenceError) in
                    try await service.renameCampaign(campaign, previousName)
                }
            },
            fetchReminderLinks: pair.primary.fetchReminderLinks,
            saveReminderLink: { campaignID, link throws(PersistenceError) in
                try await pair.write("saveReminderLink") { service throws(PersistenceError) in
                    try await service.saveReminderLink(campaignID, link)
                }
            },
            removeReminderLink: { campaignID throws(PersistenceError) in
                try await pair.write("removeReminderLink") { service throws(PersistenceError) in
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
