//
//  LedgerDatasetChecksum.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import CryptoKit
import Foundation
import SwiftData

@testable import BuyLedger

/// 計算 SwiftData 帳本的 checksum，和共用模組的 `DatasetChecksum` 對同一份資料算出相同的結果
///
/// - Note: 欄位的名稱、順序與值的寫法由 `shared/fixtures/dataset/` 的對照檔鎖定，兩個平台要一起改
struct LedgerDatasetChecksum {

    // MARK: - Properties

    /// 要讀取的帳本；context 不保證留住它，所以一起保存
    private let container: ModelContainer

    /// 讀取用的 context
    private let context: ModelContext

    // MARK: - Init

    /// 以另外建立的 context 讀取，看到的是已儲存的內容
    ///
    /// - Parameter container: 要讀取的帳本
    init(container: ModelContainer) {
        self.container = container
        context = ModelContext(container)
    }
}

// MARK: - Internal Method

extension LedgerDatasetChecksum {

    /// 讀取全部紀錄並計算
    ///
    /// - Returns: checksum、逐筆雜湊與金額合計
    /// - Throws: 讀取失敗時拋出錯誤
    func report() throws -> LedgerDatasetReport {
        let lines = try lines()
        return LedgerDatasetReport(
            serialization: lines.map(\.text),
            checksum: checksum(of: lines),
            entities: DatasetEntity.allCases.map { entity in
                let entityLines = lines.filter { $0.entity == entity }
                return LedgerDatasetReport.Entity(
                    entity: entity,
                    recordCount: entityLines.count,
                    checksum: checksum(of: entityLines)
                )
            },
            records: lines.map {
                LedgerDatasetReport.Record(
                    entity: $0.entity,
                    key: $0.key,
                    sha256: sha256(of: Data($0.text.utf8))
                )
            },
            controlTotals: try controlTotals()
        )
    }

    /// 資料集的每一行，順序只由內容決定
    ///
    /// - Returns: 每一筆紀錄一行
    /// - Throws: 讀取失敗時拋出錯誤
    func lines() throws -> [DatasetLine] {
        let categories = try fetch(CategoryRecord.self).map(categoryLine)
        let paymentMethods = try fetch(PaymentMethodRecord.self).map(paymentMethodLine)
        let orderSources = try fetch(OrderSourceRecord.self).map(orderSourceLine)
        let statuses = try fetch(ReconciliationStatusRecord.self).map(reconciliationStatusLine)
        let feeItems = try fetch(FeeItemRecord.self).map(feeItemLine)
        let campaigns = try fetch(CampaignRecord.self).map(campaignLine)
        let orders = try fetch(OrderRecord.self).map(orderLine)
        return [
            sortedByKey(categories),
            sortedByKey(paymentMethods),
            sortedByKey(orderSources),
            sortedByKey(statuses),
            sortedByKey(feeItems),
            sortedByKey(campaigns),
            try reminderLines(),
            sortedByKey(orders),
        ].flatMap { $0 }
    }
}

// MARK: - Private Method

private extension LedgerDatasetChecksum {

    /// 計算多行的 checksum，每一行都以換行結尾；沒有任何一行時是空內容的雜湊
    ///
    /// - Parameter lines: 依序的每一行
    /// - Returns: SHA-256，小寫十六進位
    func checksum(of lines: [DatasetLine]) -> String {
        sha256(of: Data(lines.map { "\($0.text)\n" }.joined().utf8))
    }

    /// 計算 SHA-256
    ///
    /// - Parameter data: 內容
    /// - Returns: 小寫十六進位
    func sha256(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// 依幣別合計訂單
    ///
    /// - Returns: 依幣別代碼排序的合計
    /// - Throws: 讀取失敗時拋出錯誤
    func controlTotals() throws -> [LedgerDatasetReport.CurrencyTotal] {
        Dictionary(grouping: try fetch(OrderRecord.self), by: \.currency)
            .sorted { isOrderedBefore($0.key, $1.key) }
            .map { currency, orders in
                LedgerDatasetReport.CurrencyTotal(
                    currency: currency,
                    orderCount: orders.count,
                    chargedAmount: CanonicalDecimal(orders.reduce(0) { $0 + $1.chargedAmount }),
                    itemCost: CanonicalDecimal(orders.reduce(0) { $0 + $1.itemCost })
                )
            }
    }

    /// 讀取一種紀錄的全部內容
    ///
    /// - Parameter type: 紀錄型別
    /// - Returns: 全部紀錄，沒有固定順序
    /// - Throws: 讀取失敗時拋出錯誤
    func fetch<Record: PersistentModel>(_ type: Record.Type) throws -> [Record] {
        try context.fetch(FetchDescriptor<Record>())
    }

    /// 商品類別的一行
    ///
    /// - Parameter record: 商品類別
    /// - Returns: 資料集的一行
    func categoryLine(_ record: CategoryRecord) -> DatasetLine {
        DatasetLine(entity: .category, key: record.name, fields: [
            field("name", .string(record.name)),
        ])
    }

    /// 付款方式的一行
    ///
    /// - Parameter record: 付款方式
    /// - Returns: 資料集的一行
    func paymentMethodLine(_ record: PaymentMethodRecord) -> DatasetLine {
        DatasetLine(entity: .paymentMethod, key: record.name, fields: [
            field("name", .string(record.name)),
            field("isCardless", .bool(record.isCardless)),
            field("isBankTransfer", .bool(record.isBankTransfer)),
        ])
    }

    /// 訂單來源的一行
    ///
    /// - Parameter record: 訂單來源
    /// - Returns: 資料集的一行
    func orderSourceLine(_ record: OrderSourceRecord) -> DatasetLine {
        let acceptedPaymentMethods = record.acceptedPaymentMethods.map {
            DatasetValue.fields([
                field("paymentMethodName", .string($0.paymentMethodName)),
                field("fees", feeValues($0.fees)),
            ])
        }
        return DatasetLine(entity: .orderSource, key: record.name, fields: [
            field("name", .string(record.name)),
            field("fees", feeValues(record.fees)),
            field("acceptedPaymentMethods", .list(acceptedPaymentMethods)),
        ])
    }

    /// 訂單來源或付款方式組合的費用清單
    ///
    /// - Parameter fees: 費用
    /// - Returns: 清單值
    func feeValues(_ fees: [PersistedFeeItemValue]) -> DatasetValue {
        .list(fees.map {
            .fields([
                field("feeItemName", .string($0.feeItemName)),
                field("value", .decimal($0.value)),
            ])
        })
    }

    /// 對帳狀態的一行
    ///
    /// - Parameter record: 對帳狀態
    /// - Returns: 資料集的一行
    func reconciliationStatusLine(_ record: ReconciliationStatusRecord) -> DatasetLine {
        DatasetLine(entity: .reconciliationStatus, key: record.name, fields: [
            field("name", .string(record.name)),
        ])
    }

    /// 費用項目的一行
    ///
    /// - Parameter record: 費用項目
    /// - Returns: 資料集的一行
    func feeItemLine(_ record: FeeItemRecord) -> DatasetLine {
        DatasetLine(entity: .feeItem, key: record.name, fields: [
            field("name", .string(record.name)),
            field("calculation", .string(record.calculation)),
            field("rateBase", .string(record.rateBase)),
            field("rounding", .string(record.rounding)),
            field("defaultValue", .decimal(record.defaultValue)),
            field("appliesToNewOrders", .bool(record.appliesToNewOrders)),
        ])
    }

    /// 開團的一行
    ///
    /// - Parameter record: 開團
    /// - Returns: 資料集的一行
    func campaignLine(_ record: CampaignRecord) -> DatasetLine {
        DatasetLine(entity: .campaign, key: record.id, fields: [
            field("id", .string(record.id)),
            field("name", .string(record.name)),
            field("openDate", .instant(record.openDate)),
            field("closeDate", .instant(record.closeDate)),
            field("status", .string(record.statusRaw)),
            field("settledDate", .instant(record.settledDate)),
            field("notes", .string(record.notes)),
        ])
    }

    /// 訂單的一行
    ///
    /// - Parameter record: 訂單
    /// - Returns: 資料集的一行
    func orderLine(_ record: OrderRecord) -> DatasetLine {
        DatasetLine(entity: .order, key: record.id, fields: [
            field("id", .string(record.id)),
            field("customerName", .string(record.customer.name)),
            field("customerInitials", .string(record.customer.initials)),
            field("customerTier", .string(record.customer.tier.rawValue)),
            field("status", .string(record.status.rawValue)),
            field("currency", .string(record.currency)),
            field("date", .instant(record.date)),
            field("items", .list(record.items.map(orderItem))),
            field("itemCost", .decimal(record.itemCost)),
            field("domesticShipping", .decimal(record.domesticShipping)),
            field("internationalShipping", .decimal(record.internationalShipping)),
            field("foreignDomesticShipping", .decimal(record.foreignDomesticShipping)),
            field("chargedAmount", .decimal(record.chargedAmount)),
            field("cardlessDeductionAmount", .decimal(record.cardlessDeductionAmount)),
            field("cardlessSupplementAmount", .decimal(record.cardlessSupplementAmount)),
            field("orderSource", .string(record.orderSource)),
            field("categories", .strings(record.categories)),
            field("paymentMethod", .string(record.paymentMethod)),
            field("notes", .string(record.notes)),
            field("reconciliationStatus", .string(record.reconciliationStatus)),
            field("campaignNames", .strings(record.campaignNames)),
            field("paymentReceiptStatus", .string(record.paymentReceiptStatus)),
            field("photos", .strings(record.photos.map { sha256(of: $0) })),
            field("mergedSourceIds", .strings(record.mergedSourceIDs)),
            field("feeEntries", .list(record.feeEntries.map(feeEntry))),
        ])
    }

    /// 訂單的一個商品；不含識別碼，因為 SwiftData 沒有保存它，每次讀出都不同
    ///
    /// - Parameter item: 商品
    /// - Returns: 欄位值
    func orderItem(_ item: LedgerOrderItem) -> DatasetValue {
        .fields([
            field("name", .string(item.name)),
            field("quantity", .integer(Int64(item.quantity))),
            field("unitPrice", .decimal(item.unitPrice)),
        ])
    }

    /// 訂單的一筆費用
    ///
    /// - Parameter entry: 費用
    /// - Returns: 欄位值
    func feeEntry(_ entry: PersistedFeeEntry) -> DatasetValue {
        .fields([
            field("name", .string(entry.name)),
            field("calculation", .string(entry.calculation)),
            field("rateBase", .string(entry.rateBase)),
            field("rounding", .string(entry.rounding)),
            field("value", .decimal(entry.value)),
            field("origin", .string(entry.origin)),
        ])
    }

    /// 建立一個欄位
    ///
    /// - Parameters:
    ///   - name: 欄位名稱
    ///   - value: 欄位的值
    /// - Returns: 欄位
    func field(_ name: String, _ value: DatasetValue) -> DatasetValue.Field {
        DatasetValue.Field(name: name, value: value)
    }

    /// 依主鍵排序
    ///
    /// - Parameter lines: 同一種紀錄的每一行
    /// - Returns: 排序後的每一行
    func sortedByKey(_ lines: [DatasetLine]) -> [DatasetLine] {
        lines.sorted { isOrderedBefore($0.key, $1.key) }
    }

    /// 比較兩個字串的 UTF-8 位元組，結果不受語系影響
    ///
    /// - Parameters:
    ///   - lhs: 左側的字串
    ///   - rhs: 右側的字串
    /// - Returns: `lhs` 排在前面時為 `true`
    func isOrderedBefore(_ lhs: String, _ rhs: String) -> Bool {
        lhs.utf8.lexicographicallyPrecedes(rhs.utf8)
    }

    /// 行事曆提醒的每一行；同一個開團可以有識別碼相同的提醒，最後以時間決定先後
    ///
    /// - Returns: 排序後的每一行
    /// - Throws: 讀取失敗時拋出錯誤
    func reminderLines() throws -> [DatasetLine] {
        try fetch(CampaignReminderRecord.self)
            .sorted { lhs, rhs in
                if !lhs.campaignID.utf8.elementsEqual(rhs.campaignID.utf8) {
                    return isOrderedBefore(lhs.campaignID, rhs.campaignID)
                }
                if !lhs.eventIdentifier.utf8.elementsEqual(rhs.eventIdentifier.utf8) {
                    return isOrderedBefore(lhs.eventIdentifier, rhs.eventIdentifier)
                }
                return lhs.reminderTimestamp < rhs.reminderTimestamp
            }
            .map { record in
                DatasetLine(
                    entity: .campaignReminderLink,
                    key: "\(record.campaignID)/\(record.eventIdentifier)",
                    fields: [
                        field("campaignId", .string(record.campaignID)),
                        field("eventIdentifier", .string(record.eventIdentifier)),
                        field("reminderTimestamp", .instant(record.reminderTimestamp)),
                    ]
                )
            }
    }
}
