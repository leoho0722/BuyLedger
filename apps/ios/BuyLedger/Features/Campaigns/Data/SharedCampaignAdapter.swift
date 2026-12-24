//
//  SharedCampaignAdapter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation

/// 以共用資料庫執行 `CampaignService` 的操作
struct SharedCampaignAdapter: Sendable {

    // MARK: - Properties

    /// 共用模組的開團讀寫
    private let ledger: KotlinReference<SharedData.CampaignLedger>

    /// 執行寫入的方式
    private let writeRunner: SharedWriteRunner

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameters:
    ///   - environment: 共用模組的物件
    ///   - onUnreadableResult: 已經寫入，卻讀不懂結果時執行
    init(
        environment: KotlinReference<SharedEnvironment>,
        onUnreadableResult: @escaping @Sendable () async -> Void
    ) {
        ledger = KotlinReference(environment.object.campaignLedger())
        writeRunner = SharedWriteRunner(onUnreadableResult: onUnreadableResult)
    }
}

// MARK: - Computed Properties

extension SharedCampaignAdapter {

    /// 讀寫共用資料庫的開團 Service
    var service: CampaignService {
        CampaignService(
            fetchCampaigns: fetchCampaigns,
            saveCampaign: { campaign throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await saveCampaign(campaign)
                }
            },
            removeCampaign: { id, name throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await removeCampaign(id: id, name: name)
                }
            },
            renameCampaign: { campaign, previousName throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await renameCampaign(campaign, previousName: previousName)
                }
            },
            fetchReminderLinks: fetchReminderLinks,
            saveReminderLink: { campaignID, link throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await saveReminderLink(campaignID: campaignID, link: link)
                }
            },
            removeReminderLink: { campaignID throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await removeReminderLink(campaignID: campaignID)
                }
            }
        )
    }
}

// MARK: - Private Method

private extension SharedCampaignAdapter {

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

    /// 新增或更新一筆開團
    ///
    /// - Parameter campaign: 要新增或更新的開團
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func saveCampaign(_ campaign: Campaign) async throws(PersistenceError) {
        try await write {
            try await ledger.object.saveCampaign(campaign: rawCampaign(campaign))
        }
    }

    /// 刪除開團並清理訂單歸屬與提醒
    ///
    /// - Parameters:
    ///   - id: 開團編號
    ///   - name: 要從訂單移除的開團名稱
    /// - Returns: 被刪除的行事曆事件識別碼；沒有提醒時為 `nil`
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func removeCampaign(id: String, name: String) async throws(PersistenceError) -> String? {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await ledger.object.removeCampaign(campaignId: id, name: name)
            }
            switch result.sealedType() {
            case .removed(let result):
                return result.value.eventIdentifier

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 儲存改名後的開團，並更新訂單上的開團名稱
    ///
    /// - Parameters:
    ///   - campaign: 改名後的開團
    ///   - previousName: 改名前的名稱
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func renameCampaign(
        _ campaign: Campaign,
        previousName: String
    ) async throws(PersistenceError) {
        try await write {
            try await ledger.object.renameCampaign(
                campaign: rawCampaign(campaign),
                previousName: previousName
            )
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

    /// 新增或更新開團的提醒
    ///
    /// - Parameters:
    ///   - campaignID: 開團編號
    ///   - link: 行事曆事件與提醒時間
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func saveReminderLink(
        campaignID: String,
        link: CampaignReminderLink
    ) async throws(PersistenceError) {
        let record = LegacyReminderLink(
            campaignID: campaignID,
            eventIdentifier: link.eventIdentifier,
            reminderTimestamp: link.reminderTimestamp
        )
        try await write {
            try await ledger.object.saveReminderLink(link: LegacyRecordConverter().convert(record))
        }
    }

    /// 刪除開團的全部提醒
    ///
    /// - Parameter campaignID: 開團編號；沒有提醒時不變更資料
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func removeReminderLink(campaignID: String) async throws(PersistenceError) {
        try await write {
            try await ledger.object.removeReminderLink(campaignId: campaignID)
        }
    }

    /// 執行一次沒有回傳內容的寫入
    ///
    /// - Parameter operation: 呼叫共用模組的操作
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func write(
        _ operation: () async throws(any Error) -> any SharedData.LedgerWriteResult
    ) async throws(PersistenceError) {
        do throws(SharedLedgerError) {
            try await SharedLedgerError.mapWrite(operation)
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 組成交給共用模組的開團，經過的轉換和匯入相同
    ///
    /// - Parameter campaign: 開團
    /// - Returns: 交給共用模組的開團
    func rawCampaign(_ campaign: Campaign) -> SharedData.RawCampaign {
        LegacyRecordConverter().convert(LegacyCampaign(CampaignRecord(campaign: campaign)))
    }
}
