//
//  LegacyStoreTestAccess.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData

@testable import BuyLedger

/// 測試準備與讀回 SwiftData 的帳本
struct LegacyStoreTestAccess: Sendable {

    // MARK: - Properties

    /// 要讀寫的資料庫
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - Internal Method

extension LegacyStoreTestAccess {

    /// 放進多筆訂單，取代同一個編號原本的內容與全部照片
    ///
    /// - Parameter orders: 訂單與完整的照片
    /// - Throws: 讀寫失敗時丟出 `PersistenceError`
    func putOrders(_ orders: [LedgerOrder]) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            for order in orders {
                let id = order.id
                try delete(#Predicate<OrderRecord> { $0.id == id }, in: context)
                context.insert(OrderRecord(order: order))
            }
        }
    }

    /// 刪除一筆訂單
    ///
    /// - Parameter id: 訂單編號；不存在時不改變內容
    /// - Throws: 讀寫失敗時丟出 `PersistenceError`
    func removeOrder(_ id: LedgerOrder.ID) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            try delete(#Predicate<OrderRecord> { $0.id == id }, in: context)
        }
    }

    /// 放進多筆開團，取代同一個編號原本的內容
    ///
    /// - Parameter campaigns: 開團
    /// - Throws: 讀寫失敗時丟出 `PersistenceError`
    func putCampaigns(_ campaigns: [Campaign]) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            for campaign in campaigns {
                let id = campaign.id
                try delete(#Predicate<CampaignRecord> { $0.id == id }, in: context)
                context.insert(CampaignRecord(campaign: campaign))
            }
        }
    }

    /// 放進一筆開團的行事曆提醒，取代同一筆開團原本的提醒
    ///
    /// - Parameters:
    ///   - link: 行事曆提醒
    ///   - campaignID: 開團編號
    /// - Throws: 讀寫失敗時丟出 `PersistenceError`
    func putReminderLink(
        _ link: CampaignReminderLink,
        forCampaign campaignID: Campaign.ID
    ) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            try delete(
                #Predicate<CampaignReminderRecord> { $0.campaignID == campaignID },
                in: context
            )
            context.insert(
                CampaignReminderRecord(
                    campaignID: campaignID,
                    eventIdentifier: link.eventIdentifier,
                    reminderTimestamp: link.reminderTimestamp
                )
            )
        }
    }

    /// 新增目錄裡的全部主檔，不檢查名稱有沒有重複
    ///
    /// - Parameter catalog: 主檔，依傳入的順序新增
    /// - Throws: 寫入失敗時丟出 `PersistenceError`
    func addCatalog(_ catalog: LookupCatalog) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            for source in catalog.orderSourceInfos {
                let legacy = LegacyOrderSource(source)
                let record = OrderSourceRecord(name: legacy.name)
                record.fees = legacy.fees
                record.acceptedPaymentMethods = legacy.acceptedPaymentMethods
                context.insert(record)
            }
            for name in catalog.categories {
                context.insert(CategoryRecord(name: name))
            }
            for method in catalog.paymentMethods {
                context.insert(
                    PaymentMethodRecord(
                        name: method.name,
                        isCardless: method.isCardless,
                        isBankTransfer: method.isBankTransfer
                    )
                )
            }
            for name in catalog.reconciliationStatuses {
                context.insert(ReconciliationStatusRecord(name: name))
            }
            for item in catalog.feeItems {
                context.insert(
                    FeeItemRecord(
                        name: item.name,
                        calculation: item.calculation.rawValue,
                        rateBase: item.rateBase.rawValue,
                        rounding: item.rounding.rawValue,
                        defaultValue: item.defaultValue,
                        appliesToNewOrders: item.appliesToNewOrders
                    )
                )
            }
        }
    }
}

// MARK: - Private Method

private extension LegacyStoreTestAccess {

    /// 刪除符合條件的紀錄
    ///
    /// - Parameters:
    ///   - predicate: 要刪除的紀錄
    ///   - context: 這次寫入的 context
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func delete<Record: PersistentModel>(
        _ predicate: Predicate<Record>,
        in context: ModelContext
    ) throws(PersistenceError) {
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<Record>(predicate: predicate))
        }
        for record in records {
            context.delete(record)
        }
    }
}
