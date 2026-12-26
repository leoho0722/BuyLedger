//
//  CampaignWriteBack.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData

/// 把共用資料庫提交的開團寫入，在 SwiftData 重做一次
struct CampaignWriteBack: Sendable {

    // MARK: - Properties

    /// 只讀寫 SwiftData 的開團 Service
    private let service: CampaignService

    // MARK: - Init

    /// 以 SwiftData 的資料庫建立
    ///
    /// - Parameter database: 要寫入的資料庫
    init(database: any BuyLedgerDatabaseProtocol) {
        service = .swiftData(database: database)
    }
}

// MARK: - Internal Method

extension CampaignWriteBack {

    /// 重做一筆寫入
    ///
    /// - Parameter operation: 共用資料庫提交的寫入
    /// - Returns: 重做的結果；寫入的內容讀不懂時是 `.unknown`，這時 SwiftData 不變
    func replay(
        _ operation: any SharedData.CampaignWriteBackOperation
    ) async -> MirroredWriteOutcome {
        do throws(SharedLedgerError) {
            let sealedOperation: SharedData.CampaignWriteBackOperation_SealedType =
                operation.sealedType()
            switch sealedOperation {
            case .save(let operation):
                let campaign = try SharedRecordDecoder().decode(operation.value.campaign)
                return await MirroredWriteOutcome { () throws(PersistenceError) in
                    try await service.saveCampaign(campaign)
                    return ReturnedContent()
                }

            case .remove(let operation):
                let id = operation.value.campaignId
                let name = operation.value.campaignName
                let committed = describe(eventIdentifier: operation.value.eventIdentifier)
                return await MirroredWriteOutcome(comparingWith: committed) {
                    () throws(PersistenceError) in
                    describe(eventIdentifier: try await service.removeCampaign(id, name))
                }

            case .rename(let operation):
                let campaign = try SharedRecordDecoder().decode(operation.value.campaign)
                let previousName = operation.value.previousName
                return await MirroredWriteOutcome { () throws(PersistenceError) in
                    try await service.renameCampaign(campaign, previousName)
                    return ReturnedContent()
                }

            case .saveReminderLink(let operation):
                let campaignID = operation.value.link.campaignId
                let link = SharedRecordDecoder().decode(operation.value.link)
                return await MirroredWriteOutcome { () throws(PersistenceError) in
                    try await service.saveReminderLink(campaignID, link)
                    return ReturnedContent()
                }

            case .removeReminderLink(let operation):
                let campaignID = operation.value.campaignId
                return await MirroredWriteOutcome { () throws(PersistenceError) in
                    try await service.removeReminderLink(campaignID)
                    return ReturnedContent()
                }
            }
        } catch {
            return .unknown
        }
    }
}

// MARK: - Private Method

private extension CampaignWriteBack {

    /// 攤平刪除開團交回的內容
    ///
    /// - Parameter eventIdentifier: 被刪除的行事曆事件識別碼，沒有提醒時為 `nil`
    /// - Returns: 可以比較的內容
    func describe(eventIdentifier: String?) -> ReturnedContent {
        ReturnedContent(
            fields: ["eventIdentifier": eventIdentifier.map { .string($0) } ?? .null]
        )
    }
}
