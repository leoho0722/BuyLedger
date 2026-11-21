//
//  FeeBackfill.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 把 V17 訂單的三個費率回填成費用項目、訂單來源設定與每張訂單的費用清單；只依原始值計算，名稱與列舉原始值用字面值，不引用會演進的 domain 型別
enum FeeBackfill {

    // MARK: - Properties

    /// 平台手續費的費用項目名稱，費用項目、訂單來源設定與訂單費用清單共用
    private static let platformFeeName = "平台手續費"

    /// 金流手續費的費用項目名稱，費用項目、付款方式設定與訂單費用清單共用
    private static let paymentFeeName = "金流手續費"
}

// MARK: - Nested Types

extension FeeBackfill {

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

extension FeeBackfill {

    /// 由訂單與既有主檔名稱算出要回填的費用項目、主檔記錄、訂單來源設定與訂單費用清單
    ///
    /// - Parameters:
    ///   - orders: V17 的全部訂單
    ///   - existingOrderSourceNames: 主檔目前已有的訂單來源名稱
    ///   - existingPaymentMethodNames: 主檔目前已有的付款方式名稱
    /// - Returns: 費用項目、缺少的主檔名稱、訂單來源設定與每張訂單的費用清單
    static func backfill(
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
}

// MARK: - Private Method

private extension FeeBackfill {

    /// 找出最近的一張訂單：日期最晚者，同日期時識別碼以 `String` 的 `>` 較大者
    ///
    /// - Parameter orders: 要比較的訂單
    /// - Returns: 最近的一張訂單；沒有訂單時為 `nil`
    static func latestOrder(in orders: [OrderRow]) -> OrderRow? {
        orders.max { lhs, rhs in
            (lhs.date, lhs.id) < (rhs.date, rhs.id)
        }
    }

    /// 為每個出現在訂單上的非空訂單來源各建一筆設定，依名稱排序
    ///
    /// - Parameter orders: V17 的全部訂單
    /// - Returns: 各訂單來源的平台手續費與接受的付款方式
    static func orderSourceConfigurations(of orders: [OrderRow]) -> [OrderSourceConfiguration] {
        let ordersWithSource = orders.filter { !$0.orderSource.isEmpty }
        return sortedByKey(Dictionary(grouping: ordersWithSource, by: \.orderSource))
            .map { sourceName, sourceOrders in
                let paymentOrders = sourceOrders.filter {
                    !$0.paymentMethod.isEmpty
                }
                let paymentGroups = Dictionary(grouping: paymentOrders, by: \.paymentMethod)
                let acceptedMethods = sortedByKey(paymentGroups)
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

    /// 依名稱由小到大排序分組後的訂單
    ///
    /// - Parameter groups: 以名稱分組的訂單
    /// - Returns: 依名稱排序的分組，每組為名稱與屬於該名稱的訂單
    static func sortedByKey(_ groups: [String: [OrderRow]]) -> [(key: String, value: [OrderRow])] {
        groups.sorted { lhs, rhs in
            lhs.key < rhs.key
        }
    }

    /// 建立費用項目值，費率為 0 或沒有訂單時不建立
    ///
    /// - Parameters:
    ///   - name: 費用項目名稱
    ///   - rate: 最近一張訂單的費率；沒有訂單時為 `nil`
    /// - Returns: 只含該費用項目值的陣列；費率為 0 或沒有訂單時為空陣列
    static func feeValues(named name: String, rate: Decimal?) -> [PersistedFeeItemValue] {
        guard let rate, rate != 0 else {
            return []
        }
        return [PersistedFeeItemValue(feeItemName: name, value: rate)]
    }
}
