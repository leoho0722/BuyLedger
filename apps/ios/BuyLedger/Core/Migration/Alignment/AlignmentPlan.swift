//
//  AlignmentPlan.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import Foundation

/// 照片以外要寫回 SwiftData 的內容，寫入之前就全部轉換好
///
/// 每一種紀錄只列出有差異的鍵，底下是共用資料庫中同鍵的全部紀錄；共用資料庫沒有的鍵是空陣列
struct AlignmentPlan: Sendable {

    // MARK: - Properties

    /// 商品類別的名稱
    let categories: [LedgerDifference.Key: [String]]

    /// 付款方式
    let paymentMethods: [LedgerDifference.Key: [PaymentMethodInfo]]

    /// 訂單來源
    let orderSources: [LedgerDifference.Key: [OrderSourceInfo]]

    /// 對帳狀態的名稱
    let reconciliationStatuses: [LedgerDifference.Key: [String]]

    /// 費用項目
    let feeItems: [LedgerDifference.Key: [FeeItemInfo]]

    /// 開團
    let campaigns: [LedgerDifference.Key: [Campaign]]

    /// 開團的行事曆提醒
    let reminderLinks: [LedgerDifference.Key: [LegacyReminderLink]]

    /// 訂單，不含照片
    let orders: [LedgerDifference.Key: [LedgerOrder]]

    /// 應該新增的筆數
    let insertedCount: Int

    /// 應該刪除的筆數
    let removedCount: Int

    // MARK: - Init

    /// 依差異從共用資料庫取出要寫回的內容
    ///
    /// - Parameters:
    ///   - differences: 照片以外的差異
    ///   - snapshot: 找出差異時使用的共用資料庫快照
    /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
    init(
        differences: [LedgerDifference],
        snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) throws(SharedLedgerError) {
        let decoder = SharedRecordDecoder()
        let ledger = snapshot.object
        let keys = Dictionary(grouping: differences, by: \.entity).mapValues { differences in
            Set(differences.map(\.key))
        }

        categories = try Self.contents(
            of: ledger.categories,
            for: keys[.category] ?? [],
            key: \.self,
            decode: { $0 }
        )
        paymentMethods = try Self.contents(
            of: ledger.paymentMethods,
            for: keys[.paymentMethod] ?? [],
            key: \.name,
            decode: { decoder.decode($0) }
        )
        orderSources = try Self.contents(
            of: ledger.orderSources,
            for: keys[.orderSource] ?? [],
            key: \.name,
            decode: { source throws(SharedLedgerError) in try decoder.decode(source) }
        )
        reconciliationStatuses = try Self.contents(
            of: ledger.reconciliationStatuses,
            for: keys[.reconciliationStatus] ?? [],
            key: \.self,
            decode: { $0 }
        )
        feeItems = try Self.contents(
            of: ledger.feeItems,
            for: keys[.feeItem] ?? [],
            key: \.name,
            decode: { item throws(SharedLedgerError) in try decoder.decode(item) }
        )
        campaigns = try Self.contents(
            of: ledger.campaigns,
            for: keys[.campaign] ?? [],
            key: \.id,
            decode: { campaign throws(SharedLedgerError) in try decoder.decode(campaign) }
        )
        reminderLinks = try Self.contents(
            of: ledger.reminderLinks.map { Self.reminderLink($0) },
            for: keys[.campaignReminderLink] ?? [],
            key: { DatasetLine($0).key },
            decode: { $0 }
        )
        let orderIDs = keys[.order] ?? []
        orders = try Self.contents(
            of: ledger.orders(ids: orderIDs.map(\.text)),
            for: orderIDs,
            key: \.id,
            decode: { order throws(SharedLedgerError) in try decoder.decode(order) }
        )
        insertedCount = differences.filter { $0.kind == .onlyInShared }.count
        removedCount = differences.filter { $0.kind == .onlyInLegacy }.count
    }
}

// MARK: - Private Method

private extension AlignmentPlan {

    /// 取出有差異的鍵底下的紀錄並轉換
    ///
    /// - Parameters:
    ///   - records: 共用資料庫中同一種紀錄
    ///   - keys: 有差異的鍵
    ///   - key: 取得紀錄的鍵
    ///   - decode: 轉換一筆紀錄
    /// - Returns: 每個有差異的鍵的紀錄，順序不變
    /// - Throws: `decode` 丟出的錯誤
    static func contents<Record, Content>(
        of records: [Record],
        for keys: Set<LedgerDifference.Key>,
        key: (Record) -> String,
        decode: (Record) throws(SharedLedgerError) -> Content
    ) throws(SharedLedgerError) -> [LedgerDifference.Key: [Content]] {
        var contents = Dictionary(uniqueKeysWithValues: keys.map { ($0, [Content]()) })
        for record in records {
            let recordKey = LedgerDifference.Key(key(record))
            if keys.contains(recordKey) {
                let content = try decode(record)
                contents[recordKey]?.append(content)
            }
        }
        return contents
    }

    /// 轉換行事曆提醒
    ///
    /// - Parameter link: 共用模組交出的行事曆提醒
    /// - Returns: 行事曆提醒
    static func reminderLink(_ link: SharedData.RawReminderLink) -> LegacyReminderLink {
        LegacyReminderLink(
            campaignID: link.campaignId,
            eventIdentifier: link.eventIdentifier,
            reminderTimestamp: EpochMilliseconds(link.reminderEpochMillis).date
        )
    }
}
