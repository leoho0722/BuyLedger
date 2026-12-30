//
//  FeeBackfillRecords.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData

/// 把 V17 訂單的三個費率回填成費用項目、訂單來源設定與每張訂單的費用清單，只補空地寫回資料庫
///
/// - Note: 供 V17 → V18 遷移與 V18 → V19 的補救重跑共用，兩個階段的 `context` 都是 V18 的形狀
/// - Note: 計算只依原始值，名稱與列舉原始值用字面值，不引用會演進的 domain 型別
/// - Note: 訂單與付款方式引用 V18 凍結的 shadow，讓 V19 移除欄位後仍能編譯；`OrderSourceRecord`、
///   `FeeItemRecord` 目前仍引用 top-level，之後的版本改動這兩個型別時要改引用凍結的 shadow，
///   編譯器不會提醒；V18 → V19 `willMigrate` 的 `FetchDescriptor<FeeItemRecord>` 同理
struct FeeBackfillRecords {

    // MARK: - Properties

    /// 平台手續費的費用項目名稱，費用項目、訂單來源設定與訂單費用清單共用
    private let platformFeeName = "平台手續費"

    /// 金流手續費的費用項目名稱，費用項目、付款方式設定與訂單費用清單共用
    private let paymentFeeName = "金流手續費"

    /// V18 形狀的資料庫 `context`，由遷移的 `didMigrate` 或 `willMigrate` 傳入
    private let context: ModelContext

    // MARK: - Init

    /// 建立只在當次遷移階段內使用的實例
    ///
    /// - Parameter context: V18 形狀的資料庫 `context`
    init(context: ModelContext) {
        self.context = context
    }
}

// MARK: - Nested Types

private extension FeeBackfillRecords {

    /// 回填輸入的一張訂單，欄位沿用 V17 的名稱與型別
    struct OrderRow: Equatable, Sendable {

        /// 訂單識別碼
        let id: String

        /// 訂單日期
        let date: Date

        /// 訂單來源名稱，可能是空字串
        let orderSource: String

        /// 付款方式名稱，可能是空字串
        let paymentMethod: String

        /// 刷卡手續費率
        let cardFeeRate: Decimal

        /// 平台手續費率
        let platformFeeRate: Decimal

        /// 金流手續費率
        let paymentFeeRate: Decimal
    }

    /// 要建立的一個費用項目
    struct FeeItemRow: Equatable, Sendable {

        /// 費用項目名稱
        let name: String

        /// 計算方式的原始字串
        let calculation: String

        /// 計算基準的原始字串
        let rateBase: String

        /// 尾數處理的原始字串
        let rounding: String

        /// 新訂單帶入的預設值
        let defaultValue: Decimal

        /// 是否自動帶入新訂單
        let appliesToNewOrders: Bool
    }

    /// 要寫入的一筆訂單來源設定
    struct OrderSourceConfiguration: Equatable, Sendable {

        /// 訂單來源名稱
        let orderSourceName: String

        /// 該訂單來源的費用項目值
        let fees: [PersistedFeeItemValue]

        /// 該訂單來源接受的付款方式與各自的費用
        let acceptedPaymentMethods: [PersistedAcceptedPaymentMethod]
    }

    /// 回填的完整輸出
    struct Output: Equatable, Sendable {

        /// 要建立的費用項目，固定依刷卡、平台、金流的順序
        let feeItems: [FeeItemRow]

        /// 訂單用到但主檔沒有的訂單來源名稱，去重並排序
        let missingOrderSourceNames: [String]

        /// 訂單用到但主檔沒有的付款方式名稱，去重並排序
        let missingPaymentMethodNames: [String]

        /// 每個出現在訂單上的訂單來源設定，依名稱排序
        let orderSourceConfigurations: [OrderSourceConfiguration]

        /// 以訂單識別碼為鍵的費用清單，每張訂單一筆
        let feeEntriesByOrderID: [String: [PersistedFeeEntry]]
    }
}

// MARK: - Internal Method

extension FeeBackfillRecords {

    /// 讀出訂單與主檔名稱，算出要回填的內容後只補空地寫回，重複執行結果不變
    ///
    /// - Throws: 讀取資料失敗時丟出 SwiftData 的錯誤
    /// - Note: 只寫入沒有費用清單的訂單與沒有設定的訂單來源，主檔記錄只補缺的，已有的資料不覆寫
    /// - Note: 訂單只讀回計算需要的欄位，不載入照片；呼叫端負責在之後 `save()`
    func fillMissing() throws {
        var descriptor = FetchDescriptor<BuyLedgerSchemaV18.OrderRecord>()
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
        let paymentMethodRecords = try context.fetch(
            FetchDescriptor<BuyLedgerSchemaV18.PaymentMethodRecord>()
        )
        let feeItemRecords = try context.fetch(FetchDescriptor<FeeItemRecord>())

        let output = backfill(
            orders: orderRecords.map {
                OrderRow(
                    id: $0.id,
                    date: $0.date,
                    orderSource: $0.orderSource,
                    paymentMethod: $0.paymentMethod,
                    cardFeeRate: $0.cardFeeRate,
                    platformFeeRate: $0.platformFeeRate,
                    paymentFeeRate: $0.paymentFeeRate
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
            context.insert(BuyLedgerSchemaV18.PaymentMethodRecord(name: name))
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

// MARK: - Private Method

private extension FeeBackfillRecords {

    /// 由訂單與既有主檔名稱算出要回填的費用項目、主檔記錄、訂單來源設定與訂單費用清單
    ///
    /// - Parameters:
    ///   - orders: V17 的全部訂單
    ///   - existingOrderSourceNames: 主檔目前已有的訂單來源名稱
    ///   - existingPaymentMethodNames: 主檔目前已有的付款方式名稱
    /// - Returns: 費用項目、缺少的主檔名稱、訂單來源設定與每張訂單的費用清單
    func backfill(
        orders: [OrderRow],
        existingOrderSourceNames: [String],
        existingPaymentMethodNames: [String]
    ) -> Output {
        let cardFeeName = "刷卡手續費"
        let rateCalculation = "rate"
        let foreignCardPaymentRateBase = "foreignCardPayment"
        let chargedAmountRateBase = "chargedAmount"
        let unroundedRounding = "unrounded"
        let roundUpRounding = "roundUp"

        let cardDefaultValue = latestOrder(in: orders)?.cardFeeRate ?? 0
        return Output(
            feeItems: [
                FeeItemRow(
                    name: cardFeeName,
                    calculation: rateCalculation,
                    rateBase: foreignCardPaymentRateBase,
                    rounding: unroundedRounding,
                    defaultValue: cardDefaultValue,
                    appliesToNewOrders: true
                ),
                FeeItemRow(
                    name: platformFeeName,
                    calculation: rateCalculation,
                    rateBase: chargedAmountRateBase,
                    rounding: roundUpRounding,
                    defaultValue: 0,
                    appliesToNewOrders: false
                ),
                FeeItemRow(
                    name: paymentFeeName,
                    calculation: rateCalculation,
                    rateBase: chargedAmountRateBase,
                    rounding: unroundedRounding,
                    defaultValue: 0,
                    appliesToNewOrders: false
                ),
            ],
            missingOrderSourceNames: Set(orders.map(\.orderSource))
                .subtracting(existingOrderSourceNames)
                .subtracting([""])
                .sorted(),
            missingPaymentMethodNames: Set(orders.map(\.paymentMethod))
                .subtracting(existingPaymentMethodNames)
                .subtracting([""])
                .sorted(),
            orderSourceConfigurations: orderSourceConfigurations(of: orders),
            feeEntriesByOrderID: Dictionary(
                orders.map { order in
                    let entries = [
                        PersistedFeeEntry(
                            name: cardFeeName,
                            calculation: rateCalculation,
                            rateBase: foreignCardPaymentRateBase,
                            rounding: unroundedRounding,
                            value: order.cardFeeRate,
                            origin: "other"
                        ),
                        PersistedFeeEntry(
                            name: platformFeeName,
                            calculation: rateCalculation,
                            rateBase: chargedAmountRateBase,
                            rounding: roundUpRounding,
                            value: order.platformFeeRate,
                            origin: "orderSource"
                        ),
                        PersistedFeeEntry(
                            name: paymentFeeName,
                            calculation: rateCalculation,
                            rateBase: chargedAmountRateBase,
                            rounding: unroundedRounding,
                            value: order.paymentFeeRate,
                            origin: "paymentMethod"
                        ),
                    ].filter {
                        $0.value != 0
                    }
                    return (order.id, entries)
                }
            ) { first, _ in first }
        )
    }

    /// 找出最近的一張訂單：日期最晚者，同日期時識別碼以 `String` 的 `>` 較大者
    ///
    /// - Parameter orders: 要比較的訂單
    /// - Returns: 最近的一張訂單；沒有訂單時為 `nil`
    func latestOrder(in orders: [OrderRow]) -> OrderRow? {
        orders.max { lhs, rhs in
            (lhs.date, lhs.id) < (rhs.date, rhs.id)
        }
    }

    /// 為每個出現在訂單上的非空訂單來源各建一筆設定，依名稱排序
    ///
    /// - Parameter orders: V17 的全部訂單
    /// - Returns: 各訂單來源的平台手續費與接受的付款方式
    func orderSourceConfigurations(of orders: [OrderRow]) -> [OrderSourceConfiguration] {
        let ordersWithSource = orders.filter { !$0.orderSource.isEmpty }
        return Dictionary(grouping: ordersWithSource, by: \.orderSource)
            .sorted { lhs, rhs in lhs.key < rhs.key }
            .map { sourceName, sourceOrders in
                let paymentOrders = sourceOrders.filter {
                    !$0.paymentMethod.isEmpty
                }
                let acceptedMethods = Dictionary(grouping: paymentOrders, by: \.paymentMethod)
                    .sorted { lhs, rhs in
                        lhs.key < rhs.key
                    }
                    .map {
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: $0.key,
                            fees: feeValues(
                                named: paymentFeeName,
                                rate: latestOrder(in: $0.value)?.paymentFeeRate
                            )
                        )
                    }
                return OrderSourceConfiguration(
                    orderSourceName: sourceName,
                    fees: feeValues(
                        named: platformFeeName,
                        rate: latestOrder(in: sourceOrders)?.platformFeeRate
                    ),
                    acceptedPaymentMethods: acceptedMethods
                )
            }
    }

    /// 建立費用項目值，費率為 0 或沒有訂單時不建立
    ///
    /// - Parameters:
    ///   - name: 費用項目名稱
    ///   - rate: 最近一張訂單的費率；沒有訂單時為 `nil`
    /// - Returns: 只含該費用項目值的陣列；費率為 0 或沒有訂單時為空陣列
    func feeValues(named name: String, rate: Decimal?) -> [PersistedFeeItemValue] {
        guard let rate, rate != 0 else {
            return []
        }
        return [PersistedFeeItemValue(feeItemName: name, value: rate)]
    }
}
