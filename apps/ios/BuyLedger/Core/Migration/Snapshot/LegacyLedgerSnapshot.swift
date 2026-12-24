//
//  LegacyLedgerSnapshot.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SwiftData

/// 一次讀出的 SwiftData 帳本內容，可以跨 actor 傳遞
struct LegacyLedgerSnapshot: Equatable, Sendable {

    // MARK: - Properties

    /// 商品類別的名稱
    var categories: [String]

    /// 付款方式
    var paymentMethods: [LegacyPaymentMethod]

    /// 訂單來源
    var orderSources: [LegacyOrderSource]

    /// 對帳狀態的名稱
    var reconciliationStatuses: [String]

    /// 費用項目
    var feeItems: [LegacyFeeItem]

    /// 開團
    var campaigns: [LegacyCampaign]

    /// 開團的行事曆提醒
    var reminderLinks: [LegacyReminderLink]

    /// 訂單
    var orders: [LegacyOrder]
}

// MARK: - Init

extension LegacyLedgerSnapshot {

    /// 讀出全部紀錄，不排序也不讀訂單照片；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter context: 讀取用的 context
    /// - Throws: 任何一種紀錄讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    init(context: ModelContext) throws(PersistenceError) {
        // 紀錄要靠 context 讀值，全部轉換完之前不可釋放
        defer {
            withExtendedLifetime(context) {}
        }
        var orderDescriptor = FetchDescriptor<OrderRecord>()
        orderDescriptor.propertiesToFetch = OrderRecord.propertiesToFetchExcludingPhotos

        categories = try Self.fetch(FetchDescriptor<CategoryRecord>(), in: context).map(\.name)
        paymentMethods = try Self.fetch(FetchDescriptor<PaymentMethodRecord>(), in: context)
            .map { LegacyPaymentMethod($0) }
        orderSources = try Self.fetch(FetchDescriptor<OrderSourceRecord>(), in: context)
            .map { LegacyOrderSource($0) }
        reconciliationStatuses = try Self.fetch(
            FetchDescriptor<ReconciliationStatusRecord>(),
            in: context
        ).map(\.name)
        feeItems = try Self.fetch(FetchDescriptor<FeeItemRecord>(), in: context)
            .map { LegacyFeeItem($0) }
        campaigns = try Self.fetch(FetchDescriptor<CampaignRecord>(), in: context)
            .map { LegacyCampaign($0) }
        reminderLinks = try Self.fetch(FetchDescriptor<CampaignReminderRecord>(), in: context)
            .map { LegacyReminderLink($0) }
        orders = try Self.fetch(orderDescriptor, in: context).map { LegacyOrder($0) }
    }
}

// MARK: - Computed Properties

extension LegacyLedgerSnapshot {

    /// 每一種紀錄的筆數
    var recordCounts: [DatasetEntity: Int] {
        [
            .category: categories.count,
            .paymentMethod: paymentMethods.count,
            .orderSource: orderSources.count,
            .reconciliationStatus: reconciliationStatuses.count,
            .feeItem: feeItems.count,
            .campaign: campaigns.count,
            .campaignReminderLink: reminderLinks.count,
            .order: orders.count,
        ]
    }
}

// MARK: - Internal Method

extension LegacyLedgerSnapshot {

    /// 依編號或名稱的 UTF-8 位元組排序，和資料集與共用資料庫的順序相同
    ///
    /// - Returns: 每一種紀錄都排序過的內容
    func sortedByKey() -> Self {
        Self(
            categories: sorted(categories, by: \.self),
            paymentMethods: sorted(paymentMethods, by: \.name),
            orderSources: sorted(orderSources, by: \.name),
            reconciliationStatuses: sorted(reconciliationStatuses, by: \.self),
            feeItems: sorted(feeItems, by: \.name),
            campaigns: sorted(campaigns, by: \.id),
            reminderLinks: sortedReminderLinks(),
            orders: sorted(orders, by: \.id)
        )
    }
}

// MARK: - Private Method

private extension LegacyLedgerSnapshot {

    /// 依主鍵的 UTF-8 位元組排序
    ///
    /// - Parameters:
    ///   - records: 同一種紀錄
    ///   - key: 主鍵
    /// - Returns: 排序後的紀錄
    func sorted<Record>(_ records: [Record], by key: KeyPath<Record, String>) -> [Record] {
        records.sorted { lhs, rhs in
            lhs[keyPath: key].precedesInUTF8(rhs[keyPath: key])
        }
    }

    /// 排序行事曆提醒；同一個開團可以有識別碼相同的提醒，最後以時間決定先後
    ///
    /// - Returns: 排序後的行事曆提醒
    func sortedReminderLinks() -> [LegacyReminderLink] {
        reminderLinks.sorted { lhs, rhs in
            if !lhs.campaignID.utf8.elementsEqual(rhs.campaignID.utf8) {
                return lhs.campaignID.precedesInUTF8(rhs.campaignID)
            }
            if !lhs.eventIdentifier.utf8.elementsEqual(rhs.eventIdentifier.utf8) {
                return lhs.eventIdentifier.precedesInUTF8(rhs.eventIdentifier)
            }
            return lhs.reminderTimestamp < rhs.reminderTimestamp
        }
    }

    /// 讀出一種紀錄
    ///
    /// - Parameters:
    ///   - descriptor: 查詢描述
    ///   - context: 讀取用的 context
    /// - Returns: 符合的紀錄
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func fetch<Record: PersistentModel>(
        _ descriptor: FetchDescriptor<Record>,
        in context: ModelContext
    ) throws(PersistenceError) -> [Record] {
        try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
    }
}
