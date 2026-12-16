//
//  OrderFeeEntry.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單上的一筆費用快照，帶入當下的完整設定，計算時不回頭讀取主檔
struct OrderFeeEntry: Codable, Equatable, Sendable {

    // MARK: - Properties

    /// 費用名稱
    let name: String

    /// 計算方式
    let calculation: FeeCalculation

    /// 比例基準；固定金額時不使用
    let rateBase: FeeRateBase

    /// 尾數處理方式
    let rounding: FeeRounding

    /// 數值；比例存小數，固定金額存 TWD
    let value: Decimal

    /// 費用來源
    let origin: FeeEntryOrigin

    // MARK: - Init

    /// 以完整設定建立一筆費用
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - calculation: 計算方式
    ///   - rateBase: 比例基準；固定金額時不使用
    ///   - rounding: 尾數處理方式
    ///   - value: 數值；比例存小數，固定金額存 TWD
    ///   - origin: 費用來源
    init(
        name: String,
        calculation: FeeCalculation,
        rateBase: FeeRateBase,
        rounding: FeeRounding,
        value: Decimal,
        origin: FeeEntryOrigin
    ) {
        self.name = name
        self.calculation = calculation
        self.rateBase = rateBase
        self.rounding = rounding
        self.value = value
        self.origin = origin
    }

    /// 以費用項目建立一筆費用，名稱、算法、基準與尾數處理取自費用項目，數值與來源由呼叫端指定
    ///
    /// - Parameters:
    ///   - feeItem: 費用項目主檔的一筆項目
    ///   - value: 數值；新訂單帶入時傳費用項目的預設值，訂單來源或付款方式帶入時傳設定值
    ///   - origin: 費用來源
    init(feeItem: FeeItemInfo, value: Decimal, origin: FeeEntryOrigin) {
        self.init(
            name: feeItem.name,
            calculation: feeItem.calculation,
            rateBase: feeItem.rateBase,
            rounding: feeItem.rounding,
            value: value,
            origin: origin
        )
    }
}

// MARK: - Computed Properties

extension OrderFeeEntry {

    /// 比例費用的數值換成百分比，比例 0.05 為 5；只給比例費用使用，固定金額不適用
    var ratePercentage: Decimal {
        value * 100
    }

    /// 數值欄顯示與輸入使用的數值：比例費用是百分比，固定金額是新台幣金額
    var inputValue: Decimal {
        switch calculation {
        case .fixedAmount:
            value

        case .rate:
            ratePercentage
        }
    }
}

// MARK: - Internal Method

extension OrderFeeEntry {

    /// 依算法計算這筆費用的金額：固定金額取數值，比例取對應基準乘以數值，最後套用尾數處理
    ///
    /// - Parameter bases: 訂單的國外刷卡支付金額與收款金額
    /// - Returns: 套用尾數處理後的費用金額
    func amount(on bases: FeeBaseAmounts) -> Decimal {
        let unroundedAmount: Decimal
        switch calculation {
        case .fixedAmount:
            unroundedAmount = value

        case .rate:
            unroundedAmount = bases.amount(for: rateBase) * value
        }
        return rounding.rounded(unroundedAmount)
    }

    /// 與同一張訂單上的另一筆同名費用合併，算法、基準與尾數處理都相同且不處理尾數時直接相加數值
    ///
    /// - Parameters:
    ///   - merged: 被合併的費用
    ///   - bases: 訂單的計算基準金額
    /// - Returns: 合併後的費用，名稱、來源與位置沿用這筆保留的費用
    func combined(with merged: OrderFeeEntry, on bases: FeeBaseAmounts) -> OrderFeeEntry {
        // 固定金額不比較基準
        let canAddValues = calculation == merged.calculation
            && rounding == .unrounded
            && merged.rounding == .unrounded
            && (calculation == .fixedAmount || rateBase == merged.rateBase)
        guard canAddValues else {
            return combinedAsFixedAmount(
                keptAmount: amount(on: bases),
                mergedAmount: merged.amount(on: bases)
            )
        }
        return OrderFeeEntry(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            value: value + merged.value,
            origin: origin
        )
    }

    /// 組成不處理尾數的固定金額費用，數值為兩筆已算出的金額相加，名稱、基準與來源沿用這筆保留的費用
    ///
    /// - Parameters:
    ///   - keptAmount: 這筆保留費用的金額
    ///   - mergedAmount: 被合併費用的金額
    /// - Returns: 數值為兩個金額相加的固定金額費用
    func combinedAsFixedAmount(keptAmount: Decimal, mergedAmount: Decimal) -> OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: .fixedAmount,
            rateBase: rateBase,
            rounding: .unrounded,
            value: keptAmount + mergedAmount,
            origin: origin
        )
    }

    /// 以數值欄輸入的值換掉數值，比例費用輸入百分比並捨入到兩位小數，固定金額輸入新台幣金額，兩者都不夾限
    ///
    /// - Parameter value: 數值欄輸入的值；比例費用傳百分比 (4.56 代表 4.56%)，固定金額傳新台幣金額
    /// - Returns: 數值已換成輸入值的新費用，其餘設定與來源不變
    func replacingInputValue(_ value: Decimal) -> OrderFeeEntry {
        switch calculation {
        case .fixedAmount:
            replacingValue(with: value)

        case .rate:
            replacingValue(withPercentage: value)
        }
    }

    /// 以輸入的百分比換掉比例費用的數值，百分比先捨入到小數兩位 (中點遠離零) 再除以 100；只給比例費用使用
    ///
    /// - Parameter percentage: 使用者輸入的百分比，例如 4.56 代表 4.56%
    /// - Returns: 數值為捨入後百分比除以 100 的新費用，其餘設定與來源不變
    func replacingValue(withPercentage percentage: Decimal) -> OrderFeeEntry {
        var unrounded = percentage
        var rounded = Decimal()
        NSDecimalRound(
            &rounded,
            &unrounded,
            2,
            .plain
        )
        return replacingValue(with: rounded / 100)
    }

    /// 限制費用的數值在有效範圍內，避免輸入超出範圍：比例費用夾在 0 至 1，固定金額不小於 0
    ///
    /// - Returns: 數值已夾在有效範圍內的新費用，固定金額沒有上限
    func clampedToValidRange() -> OrderFeeEntry {
        switch calculation {
        case .fixedAmount:
            replacingValue(with: max(0, value))

        case .rate:
            replacingValue(with: max(0, min(1, value)))
        }
    }

    /// 換掉數值並保留其餘設定與來源
    ///
    /// - Parameter value: 新的數值；比例存小數，固定金額存 TWD
    /// - Returns: 只有數值不同的新費用
    func replacingValue(with value: Decimal) -> OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            value: value,
            origin: origin
        )
    }
}
