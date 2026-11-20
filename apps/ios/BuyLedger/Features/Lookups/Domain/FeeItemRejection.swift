//
//  FeeItemRejection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 費用項目寫入被業務規則拒絕的原因，不是持久化錯誤，被拒時不寫入任何資料
enum FeeItemRejection: Equatable, Sendable {

    /// 費用項目的值不合法
    ///
    /// - Parameter violation: 不合法的原因
    case invalidValue(FeeItemViolation)

    /// 新增或改名時名稱已被其他費用項目使用，且撞名處理方式為拒絕
    case nameAlreadyUsed

    /// 修改或合併會改變被訂單來源設定引用的費用項目的計算方式，拒絕並列出引用它的訂單來源
    ///
    /// - Parameter referencingOrderSources: 引用相關費用項目的訂單來源名稱，依名稱排序
    case calculationLocked(referencingOrderSources: [String])
}

// MARK: - Computed Properties

extension FeeItemRejection {

    /// 拒絕原因的說明文字，通知與表單共用；比例超出範圍回不含數字的文字，表單上帶範圍的文字見 `localizedMessage(locale:)`
    var message: LocalizedStringResource {
        switch self {
        case .invalidValue(.emptyName):
            "orders.lookup.message.feeItemNameRequired"

        case .invalidValue(.rateOutOfRange):
            "orders.lookup.message.feeItemRateInvalid"

        case .invalidValue(.negativeFixedAmount):
            "orders.lookup.message.feeItemAmountNegative"

        case .nameAlreadyUsed:
            "orders.lookup.message.feeItemNameExists"

        case .calculationLocked(let referencingOrderSources):
            LocalizedStringResource(
                "orders.lookup.message.feeItemCalculationLocked",
                defaultValue: "\(referencingOrderSources.joined(separator: "\n"))"
            )
        }
    }
}

// MARK: - Internal Method

extension FeeItemRejection {

    /// 組出表單上顯示的說明文字，比例範圍的百分比依語系格式化
    ///
    /// - Parameter locale: 畫面語系，比例範圍的百分比以它格式化
    /// - Returns: 說明文字，比例範圍的 0% 與 100% 已依語系帶入位置參數
    func localizedMessage(locale: Locale) -> LocalizedStringResource {
        switch self {
        case .invalidValue(.rateOutOfRange):
            let minimum = Decimal(0).formatted(
                .percent.precision(.fractionLength(0)).locale(locale)
            )
            let maximum = Decimal(1).formatted(
                .percent.precision(.fractionLength(0)).locale(locale)
            )
            return LocalizedStringResource(
                "orders.lookup.message.feeItemRateRange",
                defaultValue: "\(minimum)\(maximum)"
            )

        case .invalidValue, .nameAlreadyUsed, .calculationLocked:
            return message
        }
    }
}
