//
//  OrderSourceConfigurationRules.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源設定的不變式：同一費用項目不同時在自身費用與組合、清單內不重複、只引用存在的費用項目與付款方式、
/// 數值合法；服務在寫入前、編輯表單在送出前都呼叫同一組，不重複實作
enum OrderSourceConfigurationRules {

}

// MARK: - Internal Method

extension OrderSourceConfigurationRules {

    /// 檢查訂單來源的設定是否符合不變式
    ///
    /// - Parameters:
    ///   - orderSource: 要檢查的訂單來源與其設定
    ///   - feeItems: 費用項目主檔，決定費用項目是否存在與數值的合法範圍
    ///   - paymentMethods: 付款方式主檔，決定接受的付款方式是否存在
    /// - Returns: 第一個違反的不變式；全部符合時為 `nil`
    /// - Note: 依序檢查自身費用、接受的付款方式與其費用，最後檢查自身與組合的費用是否重疊；
    ///   各清單內依項目順序檢查不存在、重複與數值是否合法
    static func violation(
        of orderSource: OrderSourceInfo,
        feeItems: [FeeItemInfo],
        paymentMethods: [PaymentMethodInfo]
    ) -> OrderSourceConfigurationViolation? {
        let feeItemsByName = Dictionary(feeItems.map { ($0.name, $0) }) { first, _ in first }

        /// 檢查單一費用清單：逐筆依序檢查費用項目不存在、清單內重複、數值不合法
        ///
        /// - Parameter fees: 自身費用清單或某個組合的費用清單
        /// - Returns: 第一個違反的不變式；全部符合時為 `nil`
        func feeListViolation(_ fees: [FeeItemValue]) -> OrderSourceConfigurationViolation? {
            var seenFeeItemNames: Set<String> = []
            for fee in fees {
                guard let feeItem = feeItemsByName[fee.feeItemName] else {
                    return .unknownFeeItem(feeItemName: fee.feeItemName)
                }
                guard seenFeeItemNames.insert(fee.feeItemName).inserted else {
                    return .duplicateFeeItem(feeItemName: fee.feeItemName)
                }
                guard FeeItemRules.isValid(value: fee.value, for: feeItem.calculation) else {
                    return .invalidValue(feeItemName: fee.feeItemName)
                }
            }
            return nil
        }

        if let violation = feeListViolation(orderSource.fees) {
            return violation
        }

        let knownPaymentMethodNames = Set(paymentMethods.map(\.name))
        var seenPaymentMethodNames: Set<String> = []
        for accepted in orderSource.acceptedPaymentMethods {
            guard knownPaymentMethodNames.contains(accepted.paymentMethodName) else {
                return .unknownPaymentMethod(paymentMethodName: accepted.paymentMethodName)
            }
            guard seenPaymentMethodNames.insert(accepted.paymentMethodName).inserted else {
                return .duplicateAcceptedPaymentMethod(
                    paymentMethodName: accepted.paymentMethodName
                )
            }
            if let violation = feeListViolation(accepted.fees) {
                return violation
            }
        }

        let combinationFeeNames = Set(
            orderSource.acceptedPaymentMethods.flatMap { $0.fees.map(\.feeItemName) }
        )
        let overlap = orderSource.fees.first { combinationFeeNames.contains($0.feeItemName) }
        if let overlap {
            return .feeItemOnSourceAndPaymentMethod(feeItemName: overlap.feeItemName)
        }
        return nil
    }
}
