//
//  FeeItemRules.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 費用項目的業務規則：值是否合法，以及修改計算方式是否被訂單來源設定擋下；
/// 服務在寫入前、編輯表單在送出前都呼叫同一組，不重複實作
enum FeeItemRules {

}

// MARK: - Internal Method

extension FeeItemRules {

    /// 檢查費用項目的名稱與預設值是否合法
    ///
    /// - Parameter item: 要檢查的費用項目
    /// - Returns: 第一個違反的規則，依序檢查名稱再檢查預設值；全部合法時為 `nil`
    static func violation(of item: FeeItemInfo) -> FeeItemViolation? {
        guard !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .emptyName
        }
        if !isValid(value: item.defaultValue, for: item.calculation) {
            switch item.calculation {
            case .rate:
                return .rateOutOfRange

            case .fixedAmount:
                return .negativeFixedAmount
            }
        }
        return nil
    }

    /// 判斷數值是否落在計算方式允許的範圍：比例限 0 至 1 (含)，固定金額不得為負
    ///
    /// - Parameters:
    ///   - value: 要判斷的數值，費用項目的預設值或訂單來源設定上的費用數值
    ///   - calculation: 費用項目的計算方式
    /// - Returns: 數值合法時為 `true`
    static func isValid(value: Decimal, for calculation: FeeCalculation) -> Bool {
        switch calculation {
        case .rate:
            value >= 0 && value <= 1

        case .fixedAmount:
            value >= 0
        }
    }

    /// 去除費用項目名稱前後的空白，其餘欄位不變
    ///
    /// - Parameter item: 尚未正規化名稱的費用項目
    /// - Returns: 名稱已去除前後空白的費用項目
    static func normalized(_ item: FeeItemInfo) -> FeeItemInfo {
        FeeItemInfo(
            name: item.name.trimmingCharacters(in: .whitespacesAndNewlines),
            calculation: item.calculation,
            rateBase: item.rateBase,
            rounding: item.rounding,
            defaultValue: item.defaultValue,
            appliesToNewOrders: item.appliesToNewOrders
        )
    }

    /// 找出擋住合併的訂單來源，改名時可以同時修改未被引用的計算方式
    ///
    /// - Parameters:
    ///   - original: 被改名的費用項目，編輯前已存的設定
    ///   - edited: 表單送出的費用項目，名稱是既有名稱
    ///   - existing: 主檔中已使用該名稱的費用項目
    ///   - orderSources: 全部訂單來源與其設定
    /// - Returns: 需要列出的引用訂單來源名稱，依名稱排序且不重複；空陣列代表可以合併
    /// - Note: 先檢查被改名那筆的計算方式是否被引用鎖住，再檢查送出的計算方式是否與
    ///   既有名稱那筆不同，且任一邊被引用
    static func mergeBlockers(
        renamed original: FeeItemInfo,
        edited: FeeItemInfo,
        existing: FeeItemInfo,
        in orderSources: [OrderSourceInfo]
    ) -> [String] {
        let lockedByRenamed = orderSourcesBlockingCalculationChange(
            from: original,
            to: edited,
            in: orderSources
        )
        guard lockedByRenamed.isEmpty else {
            return lockedByRenamed
        }
        guard edited.calculation != existing.calculation else {
            return []
        }
        let referencing = orderSources.filter {
            references($0, feeItemName: original.name) || references($0, feeItemName: existing.name)
        }
        return Set(referencing.map(\.name)).sorted(by: LookupNameOrdering.areInIncreasingOrder)
    }

    /// 找出擋住計算方式修改的訂單來源：計算方式有改變時，列出引用該費用項目的訂單來源
    ///
    /// - Parameters:
    ///   - original: 修改前的費用項目
    ///   - edited: 修改後的費用項目
    ///   - orderSources: 全部訂單來源與其設定
    /// - Returns: 引用 `original` 的訂單來源名稱，依名稱排序；計算方式沒有改變或沒有被引用時為空陣列
    static func orderSourcesBlockingCalculationChange(
        from original: FeeItemInfo,
        to edited: FeeItemInfo,
        in orderSources: [OrderSourceInfo]
    ) -> [String] {
        guard original.calculation != edited.calculation else {
            return []
        }
        return orderSources
            .filter { references($0, feeItemName: original.name) }
            .map(\.name)
            .sorted(by: LookupNameOrdering.areInIncreasingOrder)
    }
}

// MARK: - Private Method

private extension FeeItemRules {

    /// 判斷訂單來源的自身費用或任一接受的付款方式的費用是否引用指定費用項目
    ///
    /// - Parameters:
    ///   - orderSource: 要檢查的訂單來源與其設定
    ///   - feeItemName: 費用項目名稱
    /// - Returns: 有引用時為 `true`
    static func references(_ orderSource: OrderSourceInfo, feeItemName: String) -> Bool {
        orderSource.fees.contains { $0.feeItemName == feeItemName }
            || orderSource.acceptedPaymentMethods.contains {
                $0.fees.contains {
                    $0.feeItemName == feeItemName
                }
            }
    }
}
