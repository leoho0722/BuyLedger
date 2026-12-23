//
//  LedgerDatasetChecksum.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SwiftData

@testable import BuyLedger

/// 計算 SwiftData 帳本的 checksum，和共用模組的 `DatasetChecksum` 對同一份資料算出相同的結果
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
                    sha256: Data($0.text.utf8).sha256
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
        let categories = try fetch(CategoryRecord.self).map { DatasetLine($0) }
        let paymentMethods = try fetch(PaymentMethodRecord.self).map { DatasetLine($0) }
        let orderSources = try fetch(OrderSourceRecord.self).map { DatasetLine($0) }
        let statuses = try fetch(ReconciliationStatusRecord.self).map { DatasetLine($0) }
        let feeItems = try fetch(FeeItemRecord.self).map { DatasetLine($0) }
        let campaigns = try fetch(CampaignRecord.self).map { DatasetLine($0) }
        let orders = try fetch(OrderRecord.self).map { DatasetLine($0) }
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
        Data(lines.map { "\($0.text)\n" }.joined().utf8).sha256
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
            .map { DatasetLine($0) }
    }
}
