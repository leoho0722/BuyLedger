//
//  OrderSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import Foundation

/// 訂單財務試算後的摘要
struct OrderSummary: Equatable {

    // MARK: - Properties

    /// 實際收款
    let revenue: Decimal

    /// 費用合計，為逐筆費用金額的合計
    let fees: Decimal

    /// 總成本，為商品成本、運費合計與費用合計的總和
    let totalCost: Decimal

    /// 扣除總成本後的獲利
    let profit: Decimal

    /// 獲利相對收款的比例，捨入到小數十位
    let margin: Decimal

    /// 商品成本
    let itemCost: Decimal

    /// 國內運費
    let domesticShipping: Decimal

    /// 國際運費
    let internationalShipping: Decimal

    /// 來源國當地運費
    let foreignDomesticShipping: Decimal

    /// 三種運費的合計，不論付款方式
    let shippingCost: Decimal

    /// 逐筆費用的名稱與金額，順序與費用清單相同
    let feeLines: [FeeLine]

    // MARK: - Init

    /// 以原始值與已算出的費用基準建立財務摘要，三種運費一律計入成本，費用金額依各筆費用的算法與基準計算
    ///
    /// - Parameters:
    ///   - itemCost: 商品成本
    ///   - domesticShipping: 國內運費
    ///   - internationalShipping: 國際運費
    ///   - foreignDomesticShipping: 來源國當地運費
    ///   - feeBases: 費用的計算基準，其中的收款金額同時是摘要的收款金額
    ///   - cardlessSupplementAmount: 無卡補款金額
    ///   - cardlessDeductionAmount: 無卡折抵金額
    ///   - feeEntries: 費用清單，逐筆費用沿用這個順序
    /// - Note: `revenue` 等於收款金額加上無卡補款再扣除無卡折抵
    /// - Note: `totalCost` 等於 `itemCost`、`shippingCost` 與 `fees` 的總和
    /// - Note: `profit` 等於 `revenue` 減去 `totalCost`
    /// - Note: `margin` 等於 `profit / revenue` 捨入到小數十位；`revenue == 0` 時為 `0`
    init(
        itemCost: Decimal,
        domesticShipping: Decimal,
        internationalShipping: Decimal,
        foreignDomesticShipping: Decimal,
        feeBases: FeeBaseAmounts,
        cardlessSupplementAmount: Decimal,
        cardlessDeductionAmount: Decimal,
        feeEntries: [OrderFeeEntry]
    ) {
        let feeLines = feeEntries.map { FeeLine(name: $0.name, amount: $0.amount(on: feeBases)) }
        let shippingCost = domesticShipping + internationalShipping + foreignDomesticShipping
        let fees = feeLines.map(\.amount).reduce(0, +)
        let revenue = feeBases.chargedAmount + cardlessSupplementAmount - cardlessDeductionAmount
        let totalCost = itemCost + shippingCost + fees
        let profit = revenue - totalCost

        self.revenue = revenue
        self.fees = fees
        self.totalCost = totalCost
        self.profit = profit
        self.margin = revenue == 0 ? 0 : (profit / revenue).roundedToTenDecimalPlaces()
        self.itemCost = itemCost
        self.domesticShipping = domesticShipping
        self.internationalShipping = internationalShipping
        self.foreignDomesticShipping = foreignDomesticShipping
        self.shippingCost = shippingCost
        self.feeLines = feeLines
    }

    /// 以原始值建立財務摘要，國外刷卡支付金額為商品成本加上來源國當地運費
    ///
    /// - Parameters:
    ///   - itemCost: 商品成本
    ///   - domesticShipping: 國內運費
    ///   - internationalShipping: 國際運費
    ///   - foreignDomesticShipping: 來源國當地運費
    ///   - chargedAmount: 收款金額，同時是收款基準費用的計算基準
    ///   - cardlessSupplementAmount: 無卡補款金額
    ///   - cardlessDeductionAmount: 無卡折抵金額
    ///   - feeEntries: 費用清單，逐筆費用沿用這個順序
    init(
        itemCost: Decimal,
        domesticShipping: Decimal,
        internationalShipping: Decimal,
        foreignDomesticShipping: Decimal,
        chargedAmount: Decimal,
        cardlessSupplementAmount: Decimal,
        cardlessDeductionAmount: Decimal,
        feeEntries: [OrderFeeEntry]
    ) {
        self.init(
            itemCost: itemCost,
            domesticShipping: domesticShipping,
            internationalShipping: internationalShipping,
            foreignDomesticShipping: foreignDomesticShipping,
            feeBases: FeeBaseAmounts(
                itemCost: itemCost,
                foreignDomesticShipping: foreignDomesticShipping,
                chargedAmount: chargedAmount
            ),
            cardlessSupplementAmount: cardlessSupplementAmount,
            cardlessDeductionAmount: cardlessDeductionAmount,
            feeEntries: feeEntries
        )
    }

    /// 依訂單資料建立財務摘要
    ///
    /// - Parameter order: 要計算的訂單
    /// - Note: 三種運費一律計入總成本，不論付款方式
    /// - Note: 費用只依訂單的費用清單計算
    /// - Note: 寫入層限制折抵不超過收款，但舊資料仍可能為負
    /// - Note: 呈現層對 `revenue <= 0` 的毛利率顯示空值
    init(order: LedgerOrder) {
        self.init(
            itemCost: order.itemCost,
            domesticShipping: order.domesticShipping,
            internationalShipping: order.internationalShipping,
            foreignDomesticShipping: order.foreignDomesticShipping,
            chargedAmount: order.chargedAmount,
            cardlessSupplementAmount: order.cardlessSupplementAmount,
            cardlessDeductionAmount: order.cardlessDeductionAmount,
            feeEntries: order.feeEntries
        )
    }
}

// MARK: - Nested Types

extension OrderSummary {

    /// 單筆費用的名稱與算出的金額
    struct FeeLine: Equatable {

        /// 費用名稱
        let name: String

        /// 依費用的算法、基準與尾數處理算出的金額
        let amount: Decimal
    }

    /// 成本明細的種類，固定區塊與費用項目分開，名稱相同時仍可區分
    enum CostKind: Hashable, Sendable {

        /// 商品成本
        case itemCost

        /// 國內運費
        case domesticShipping

        /// 國際運費
        case internationalShipping

        /// 來源國當地運費
        case foreignDomesticShipping

        /// 一個費用項目，名稱是使用者資料，不是 catalog key
        ///
        /// - Parameter name: 費用名稱
        case fee(name: String)

        /// 區塊的識別字串，固定區塊與費用項目不會相同，費用項目依名稱區分
        var identifier: String {
            switch self {
            case .itemCost:
                "itemCost"

            case .domesticShipping:
                "domesticShipping"

            case .internationalShipping:
                "internationalShipping"

            case .foreignDomesticShipping:
                "foreignDomesticShipping"

            case .fee(let name):
                "fee:\(name)"
            }
        }
    }

    /// 一個成本區塊的種類與金額
    struct CostLine: Equatable, Sendable {

        /// 區塊的種類
        let kind: CostKind

        /// 區塊的金額
        let amount: Decimal
    }
}

// MARK: - Computed Properties

extension OrderSummary {

    /// 成本明細，依商品成本、國內運費、國際運費、來源國當地運費排列，其後是依名稱排序的費用
    ///
    /// - Note: 金額為零的區塊照樣列出，各金額相加等於 `totalCost`；是否省略零值由呈現端決定
    /// - Note: 費用依 `LookupNameOrdering` 排序；同一張訂單的費用名稱不重複，所以費用以名稱區分
    var costLines: [CostLine] {
        let fixedLines = [
            CostLine(kind: .itemCost, amount: itemCost),
            CostLine(kind: .domesticShipping, amount: domesticShipping),
            CostLine(kind: .internationalShipping, amount: internationalShipping),
            CostLine(kind: .foreignDomesticShipping, amount: foreignDomesticShipping),
        ]
        let feeCostLines = feeLines
            .sorted { lhs, rhs in LookupNameOrdering().areInIncreasingOrder(lhs.name, rhs.name) }
            .map { CostLine(kind: .fee(name: $0.name), amount: $0.amount) }

        return fixedLines + feeCostLines
    }
}
