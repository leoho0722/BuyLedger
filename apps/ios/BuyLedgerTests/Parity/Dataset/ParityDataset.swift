//
//  ParityDataset.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SwiftData

@testable import BuyLedger

/// 對照檔內的整個帳本；各清單的順序就是寫入資料庫的順序
struct ParityDataset: Codable, Sendable {

    // MARK: - Properties

    /// 商品類別的名稱
    var categories: [String] = []

    /// 付款方式
    var paymentMethods: [ParityPaymentMethod] = []

    /// 訂單來源
    var orderSources: [ParityOrderSource] = []

    /// 對帳狀態的名稱
    var reconciliationStatuses: [String] = []

    /// 費用項目
    var feeItems: [ParityFeeItem] = []

    /// 開團
    var campaigns: [ParityCampaign] = []

    /// 開團的行事曆提醒
    var reminderLinks: [ParityReminderLink] = []

    /// 訂單
    var orders: [ParityOrder] = []
}

// MARK: - Internal Method

extension ParityDataset {

    /// 建立記憶體資料庫，依清單的順序寫入全部內容
    ///
    /// - Returns: 已儲存全部內容的資料庫
    /// - Throws: 儲存失敗時拋出錯誤
    func makeContainer() throws -> ModelContainer {
        let container = TestContainerCreationLock().withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
        let context = ModelContext(container)
        insertLookups(into: context)
        for campaign in campaigns {
            context.insert(CampaignRecord(campaign: campaign.campaign))
        }
        for link in reminderLinks {
            context.insert(
                CampaignReminderRecord(
                    campaignID: link.campaignID,
                    eventIdentifier: link.eventIdentifier,
                    reminderTimestamp: link.reminderTimestampEpochMillis.date
                )
            )
        }
        for order in orders {
            context.insert(OrderRecord(order: order.ledgerOrder))
        }
        try context.save()
        return container
    }
}

// MARK: - Private Method

private extension ParityDataset {

    /// 寫入五種主檔
    ///
    /// - Parameter context: 寫入用的 context
    func insertLookups(into context: ModelContext) {
        for name in categories {
            context.insert(CategoryRecord(name: name))
        }
        for method in paymentMethods {
            context.insert(method.record)
        }
        for source in orderSources {
            context.insert(source.record)
        }
        for name in reconciliationStatuses {
            context.insert(ReconciliationStatusRecord(name: name))
        }
        for item in feeItems {
            context.insert(item.record)
        }
    }
}
