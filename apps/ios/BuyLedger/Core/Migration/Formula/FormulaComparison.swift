//
//  FormulaComparison.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration
import Foundation

/// 以 App 與共用模組的公式各計算一次每筆訂單的財務結果，列出不同的項目；純計算，不寫任何紀錄
struct FormulaComparison: Sendable {

    // MARK: - Properties

    /// 共用模組的公式
    let reconciliation: KotlinReference<SharedMigration.FormulaReconciliation>
}

// MARK: - Nested Types

extension FormulaComparison {

    /// 一項公式結果，兩邊的名稱與寫法相同
    struct ResultItem: Equatable, Sendable {

        /// 項目名稱，不含費用名稱
        let name: String

        /// 正規化十進位字串
        let text: String

        /// 以 App 公式算出的數值建立
        ///
        /// - Parameters:
        ///   - name: 項目名稱，要和共用模組的名稱相同
        ///   - amount: 算出的數值
        init(name: String, amount: Decimal) {
            self.name = name
            text = CanonicalDecimal(amount).text
        }

        /// 以共用模組算出的結果建立
        ///
        /// - Parameter value: 共用模組算出的一項結果
        init(_ value: SharedMigration.FormulaValue) {
            name = value.name
            text = value.value
        }
    }

    /// 把快照的訂單轉成 App 公式使用的型別
    ///
    /// - Note: 直接取快照的數值，不經過交給共用模組的字串，字串轉換有誤時兩邊的結果才會不同
    struct OrderDecoder {

        /// 轉換訂單，不含照片
        ///
        /// - Parameter order: 快照的訂單
        /// - Returns: 訂單，照片是空的
        /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
        func decode(_ order: LegacyOrder) throws(SharedLedgerError) -> LedgerOrder {
            LedgerOrder(
                id: order.id,
                customer: order.customer,
                status: order.status,
                currency: CurrencyCode(rawValue: order.currency),
                date: order.date,
                items: order.items,
                itemCost: order.itemCost,
                domesticShipping: order.domesticShipping,
                internationalShipping: order.internationalShipping,
                foreignDomesticShipping: order.foreignDomesticShipping,
                chargedAmount: order.chargedAmount,
                cardlessDeductionAmount: order.cardlessDeductionAmount,
                cardlessSupplementAmount: order.cardlessSupplementAmount,
                orderSource: order.orderSource,
                categories: order.categories,
                paymentMethod: order.paymentMethod,
                notes: order.notes,
                reconciliationStatus: order.reconciliationStatus,
                campaignNames: order.campaignNames,
                paymentReceiptStatus: try value(
                    PaymentReceiptStatus(rawValue: order.paymentReceiptStatus),
                    field: "paymentReceiptStatus"
                ),
                photos: [],
                mergedSourceIDs: order.mergedSourceIDs,
                feeEntries: try order.feeEntries.map { entry throws(SharedLedgerError) in
                    try decode(entry)
                }
            )
        }

        /// 轉換訂單的一筆費用
        ///
        /// - Parameter entry: 快照的費用
        /// - Returns: 費用
        /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
        private func decode(_ entry: PersistedFeeEntry) throws(SharedLedgerError) -> OrderFeeEntry {
            OrderFeeEntry(
                name: entry.name,
                calculation: try value(
                    FeeCalculation(rawValue: entry.calculation),
                    field: "feeEntries.calculation"
                ),
                rateBase: try value(
                    FeeRateBase(rawValue: entry.rateBase),
                    field: "feeEntries.rateBase"
                ),
                rounding: try value(
                    FeeRounding(rawValue: entry.rounding),
                    field: "feeEntries.rounding"
                ),
                value: entry.value,
                origin: try value(
                    FeeEntryOrigin(rawValue: entry.origin),
                    field: "feeEntries.origin"
                )
            )
        }

        /// 取出解析後的值
        ///
        /// - Parameters:
        ///   - value: 解析的結果，讀不懂時為 `nil`
        ///   - field: 欄位名稱
        /// - Returns: 解析後的值
        /// - Throws: `value` 為 `nil` 時丟出 `.failed(diagnosticCode:)`
        private func value<Value>(
            _ value: Value?,
            field: String
        ) throws(SharedLedgerError) -> Value {
            guard let value else {
                throw .failed(diagnosticCode: "unreadableValue.\(field)")
            }
            return value
        }
    }
}

// MARK: - Internal Method

extension FormulaComparison {

    /// 逐筆比較兩邊的財務結果
    ///
    /// - Parameter orders: 同一份快照的訂單
    /// - Returns: 每一筆不同的訂單各一項，順序和 `orders` 相同；全部相同或沒有訂單時是空的
    /// - Note: 每一筆用到的共用模組物件在下一筆開始前釋放
    func mismatches(in orders: [LegacyOrder]) -> [FormulaMismatch] {
        orders.compactMap { order in
            autoreleasepool {
                mismatch(in: order)
            }
        }
    }
}

// MARK: - Private Method

private extension FormulaComparison {

    /// 比較一筆訂單的財務結果
    ///
    /// - Parameter order: 快照的訂單
    /// - Returns: 不同的項目；全部相同時為 `nil`
    func mismatch(in order: LegacyOrder) -> FormulaMismatch? {
        let subject = FormulaMismatch.Subject.order(id: order.id)
        do throws(SharedLedgerError) {
            let ledgerOrder = try OrderDecoder().decode(order)
            let rawOrder = try LegacyRecordConverter().convert(order)
            switch reconciliation.object.evaluateOrder(order: rawOrder).sealedType() {
            case .evaluated(let result):
                return FormulaMismatch(
                    subject: subject,
                    appItems: items(of: ledgerOrder.summary),
                    sharedItems: result.value.values.map { ResultItem($0) }
                )

            case .failed(let result):
                return FormulaMismatch(subject: subject, sharedFailure: result.value.failure)
            }
        } catch {
            return FormulaMismatch(subject: subject, conversionError: error)
        }
    }

    /// 把 App 算出的財務摘要寫成和共用模組相同的項目
    ///
    /// - Parameter summary: 訂單畫面使用的財務摘要
    /// - Returns: 每一項結果；各筆費用以位置命名，從 1 開始
    func items(of summary: OrderSummary) -> [ResultItem] {
        let amounts = [
            ResultItem(name: "revenue", amount: summary.revenue),
            ResultItem(name: "itemCost", amount: summary.itemCost),
            ResultItem(name: "domesticShipping", amount: summary.domesticShipping),
            ResultItem(name: "internationalShipping", amount: summary.internationalShipping),
            ResultItem(name: "foreignDomesticShipping", amount: summary.foreignDomesticShipping),
            ResultItem(name: "shippingCost", amount: summary.shippingCost),
            ResultItem(name: "fees", amount: summary.fees),
            ResultItem(name: "totalCost", amount: summary.totalCost),
            ResultItem(name: "profit", amount: summary.profit),
            ResultItem(name: "margin", amount: summary.margin),
        ]
        let feeAmounts = summary.feeLines.enumerated().map { index, line in
            ResultItem(name: "feeLines#\(index + 1)", amount: line.amount)
        }
        return amounts + feeAmounts
    }
}
