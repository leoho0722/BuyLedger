//
//  OrderSourceInfo.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源主檔，記錄來源的費用數值與可接受的付款方式
struct OrderSourceInfo: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單來源名稱
    let name: String

    /// 此來源套用的費用數值
    let fees: [FeeItemValue]

    /// 此來源可接受的付款方式與各自的費用數值
    let acceptedPaymentMethods: [AcceptedPaymentMethod]
}

// MARK: - Internal Method

extension OrderSourceInfo {

    /// 把訂單來源設定裡引用的費用項目名稱改成新名稱，數值與位置不動；
    /// 新名稱已有引用時 (改名合併) 保留既有名稱那邊的位置與數值，捨棄被改名那邊
    ///
    /// - Parameters:
    ///   - oldName: 被改名的費用項目舊名稱
    ///   - newName: 費用項目的新名稱，可能已有引用
    /// - Returns: 改寫後的訂單來源；沒有引用舊名稱時原樣回傳
    func renamingFeeItem(from oldName: String, to newName: String) -> OrderSourceInfo {
        /// 改寫單一費用清單：清單已有新名稱，或另一個位置已有新名稱 (`shouldDropOldName`) 時移除舊名稱，
        /// 否則把舊名稱就地改成新名稱
        ///
        /// - Parameters:
        ///   - fees: 自身費用清單或某個組合的費用清單
        ///   - shouldDropOldName: 自身費用與組合之間，既有名稱在另一邊時為 `true`，這份清單的舊名稱要移除
        /// - Returns: 改寫後的費用清單
        func rewrittenList(_ fees: [FeeItemValue], shouldDropOldName: Bool) -> [FeeItemValue] {
            let hasNewName = fees.contains { $0.feeItemName == newName }
            if shouldDropOldName || hasNewName {
                return fees.filter { $0.feeItemName != oldName }
            }
            return fees.map {
                $0.feeItemName == oldName ? FeeItemValue(feeItemName: newName, value: $0.value) : $0
            }
        }

        let hasNewNameInOwnFees = self.fees.contains { $0.feeItemName == newName }
        let hasNewNameInCombinations = self.acceptedPaymentMethods.contains {
            $0.fees.contains {
                $0.feeItemName == newName
            }
        }
        let fees = rewrittenList(
            self.fees,
            shouldDropOldName: !hasNewNameInOwnFees && hasNewNameInCombinations
        )
        let acceptedPaymentMethods = self.acceptedPaymentMethods.map {
            AcceptedPaymentMethod(
                paymentMethodName: $0.paymentMethodName,
                fees: rewrittenList($0.fees, shouldDropOldName: hasNewNameInOwnFees)
            )
        }
        return OrderSourceInfo(
            name: name,
            fees: fees,
            acceptedPaymentMethods: acceptedPaymentMethods
        )
    }

    /// 從訂單來源設定移除對費用項目的引用：自身費用與每個接受的付款方式的費用都拿掉該名稱，
    /// 接受的付款方式本身保留
    ///
    /// - Parameter feeItemName: 被刪除的費用項目名稱
    /// - Returns: 移除引用後的訂單來源；沒有引用時原樣回傳
    func removingFeeItem(named feeItemName: String) -> OrderSourceInfo {
        OrderSourceInfo(
            name: name,
            fees: fees.filter { $0.feeItemName != feeItemName },
            acceptedPaymentMethods: acceptedPaymentMethods.map {
                AcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: $0.fees.filter {
                        $0.feeItemName != feeItemName
                    }
                )
            }
        )
    }

    /// 把訂單來源接受清單裡的付款方式名稱改成新名稱，費用與位置不動；
    /// 接受清單已有新名稱時 (出現兩筆同名) 保留既有名稱那筆與它的費用，移除舊名稱那筆
    ///
    /// - Parameters:
    ///   - oldName: 被改名的付款方式舊名稱
    ///   - newName: 付款方式的新名稱，接受清單可能已有
    /// - Returns: 改寫後的訂單來源；沒有接受舊名稱時原樣回傳
    func renamingPaymentMethod(from oldName: String, to newName: String) -> OrderSourceInfo {
        let hasNewName = acceptedPaymentMethods.contains {
            $0.paymentMethodName == newName
        }
        let rewrittenMethods: [AcceptedPaymentMethod]
        if hasNewName {
            rewrittenMethods = acceptedPaymentMethods
                .filter { $0.paymentMethodName != oldName }
        } else {
            rewrittenMethods = acceptedPaymentMethods.map { method in
                guard method.paymentMethodName == oldName else {
                    return method
                }
                return AcceptedPaymentMethod(paymentMethodName: newName, fees: method.fees)
            }
        }
        return OrderSourceInfo(
            name: name,
            fees: fees,
            acceptedPaymentMethods: rewrittenMethods
        )
    }

    /// 從訂單來源的接受清單移除付款方式，連同它底下的費用一併移除
    ///
    /// - Parameter paymentMethodName: 被刪除的付款方式名稱
    /// - Returns: 移除後的訂單來源；沒有接受該付款方式時原樣回傳
    func removingPaymentMethod(named paymentMethodName: String) -> OrderSourceInfo {
        OrderSourceInfo(
            name: name,
            fees: fees,
            acceptedPaymentMethods: acceptedPaymentMethods
                .filter { $0.paymentMethodName != paymentMethodName }
        )
    }

    /// 合併兩份訂單來源設定，衝突時保留既有名稱那邊的位置與數值
    ///
    /// - Parameter renamed: 被改名的訂單來源，設定取表單送出的值
    /// - Returns: 合併後的訂單來源，名稱為既有名稱
    /// - Note: 費用與付款方式取聯集，既有項目維持順序，再補上被改名那筆的新增項目；
    ///   同一費用跨自身與組合時，捨棄被改名那邊的引用。服務在同一筆交易內套用結果
    func merging(_ renamed: OrderSourceInfo) -> OrderSourceInfo {
        let existingOwnNames = Set(fees.map(\.feeItemName))

        /// 取出被併入那邊的組合費用中要補上的項目：既有組合已有的費用項目不補 (保留既有數值)，
        /// 既有名稱自身費用已有的費用項目不補 (跨位置衝突以既有名稱為準)
        ///
        /// - Parameters:
        ///   - method: 被併入那邊的同一個付款方式；沒有時為 `nil`
        ///   - existingFees: 既有那邊該付款方式已有的費用
        /// - Returns: 依被併入那邊的順序要補上的費用
        func addedCombinationFees(
            of method: AcceptedPaymentMethod?,
            keeping existingFees: [FeeItemValue]
        ) -> [FeeItemValue] {
            let keptNames = Set(existingFees.map(\.feeItemName))
            return (method?.fees ?? []).filter {
                !keptNames.contains($0.feeItemName) && !existingOwnNames.contains($0.feeItemName)
            }
        }

        let existingCombinationNames = Set(
            acceptedPaymentMethods.flatMap { $0.fees.map(\.feeItemName) }
        )
        let addedFees = renamed.fees.filter {
            !existingOwnNames.contains($0.feeItemName)
                && !existingCombinationNames.contains($0.feeItemName)
        }

        let existingMethodNames = Set(acceptedPaymentMethods.map(\.paymentMethodName))
        let unitedMethods = acceptedPaymentMethods.map { method in
            let renamedMethod = renamed.acceptedPaymentMethods.first {
                $0.paymentMethodName == method.paymentMethodName
            }
            return AcceptedPaymentMethod(
                paymentMethodName: method.paymentMethodName,
                fees: method.fees + addedCombinationFees(
                    of: renamedMethod,
                    keeping: method.fees
                )
            )
        }
        let addedMethods = renamed.acceptedPaymentMethods
            .filter { !existingMethodNames.contains($0.paymentMethodName) }
            .map {
                AcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: addedCombinationFees(of: $0, keeping: [])
                )
            }
        return OrderSourceInfo(
            name: name,
            fees: fees + addedFees,
            acceptedPaymentMethods: unitedMethods + addedMethods
        )
    }
}
