//
//  FeeBackfillRecords.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData

/// 把 `FeeBackfill` 的結果只補空地寫回資料庫，供 V17 → V18 遷移與之後的補救重跑共用
///
/// - Note: 04 凍結 V18 時，`OrderRecord` 與 `PaymentMethodRecord` 要改引用 V18 的 shadow；
///   `PaymentMethodRecord` 的引用編譯器不會提醒
enum FeeBackfillRecords {

}

// MARK: - Internal Method

extension FeeBackfillRecords {

    /// 讀出訂單與主檔名稱，呼叫 `FeeBackfill.backfill` 後只補空地寫回，重複執行結果不變
    ///
    /// - Parameter context: 遷移 `didMigrate` 或補救流程使用的資料庫 `context`
    /// - Throws: 讀取資料失敗時丟出 SwiftData 的錯誤
    /// - Note: 只寫入沒有費用清單的訂單與沒有設定的訂單來源，主檔記錄只補缺的，已有的資料不覆寫
    /// - Note: 訂單只讀回計算需要的欄位，不載入照片；呼叫端負責在之後 `save()`
    static func fillMissing(in context: ModelContext) throws {
        var descriptor = FetchDescriptor<OrderRecord>()
        descriptor.propertiesToFetch = [
            \.id,
            \.date,
            \.orderSource,
            \.paymentMethod,
            \.cardFeeRate,
            \.platformFeeRate,
            \.paymentFeeRate,
            \.feeEntries,
        ]
        let orderRecords = try context.fetch(descriptor)
        let orderSourceRecords = try context.fetch(FetchDescriptor<OrderSourceRecord>())
        let paymentMethodRecords = try context.fetch(FetchDescriptor<PaymentMethodRecord>())
        let feeItemRecords = try context.fetch(FetchDescriptor<FeeItemRecord>())

        let output = FeeBackfill.backfill(
            orders: orderRecords.map { record in
                FeeBackfill.OrderRow(
                    id: record.id,
                    date: record.date,
                    orderSource: record.orderSource,
                    paymentMethod: record.paymentMethod,
                    cardFeeRate: record.cardFeeRate,
                    platformFeeRate: record.platformFeeRate,
                    paymentFeeRate: record.paymentFeeRate
                )
            },
            existingOrderSourceNames: orderSourceRecords.map(\.name),
            existingPaymentMethodNames: paymentMethodRecords.map(\.name)
        )

        let existingFeeItemNames = Set(feeItemRecords.map(\.name))
        for feeItem in output.feeItems where !existingFeeItemNames.contains(feeItem.name) {
            context.insert(
                FeeItemRecord(
                    name: feeItem.name,
                    calculation: feeItem.calculation,
                    rateBase: feeItem.rateBase,
                    rounding: feeItem.rounding,
                    defaultValue: feeItem.defaultValue,
                    appliesToNewOrders: feeItem.appliesToNewOrders
                )
            )
        }

        var insertedOrderSourceRecords: [OrderSourceRecord] = []
        for name in output.missingOrderSourceNames {
            let record = OrderSourceRecord(name: name)
            context.insert(record)
            insertedOrderSourceRecords.append(record)
        }

        for name in output.missingPaymentMethodNames {
            context.insert(PaymentMethodRecord(name: name))
        }

        let orderSourceRecordsByName = Dictionary(
            grouping: orderSourceRecords + insertedOrderSourceRecords,
            by: \.name
        )
        for configuration in output.orderSourceConfigurations {
            for record in orderSourceRecordsByName[configuration.orderSourceName] ?? [] {
                guard record.fees.isEmpty, record.acceptedPaymentMethods.isEmpty else {
                    continue
                }
                record.fees = configuration.fees
                record.acceptedPaymentMethods = configuration.acceptedPaymentMethods
            }
        }

        for record in orderRecords where record.feeEntries.isEmpty {
            let entries = output.feeEntriesByOrderID[record.id] ?? []
            if !entries.isEmpty {
                record.feeEntries = entries
            }
        }
    }
}
