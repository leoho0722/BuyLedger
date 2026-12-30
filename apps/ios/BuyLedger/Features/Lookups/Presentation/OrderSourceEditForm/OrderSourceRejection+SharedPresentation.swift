//
//  OrderSourceRejection+SharedPresentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

// MARK: - Init

extension OrderSourceRejection {

    /// 由共用模組擋下表單的原因建立
    ///
    /// - Parameter rejection: 共用模組擋下表單的原因
    init(_ rejection: any SharedPresentation.lookups.ordersources.OrderSourceFormRejection) {
        switch rejection.sealedType() {
        case .emptyName:
            self = .emptyName

        case .nameAlreadyUsed:
            self = .nameAlreadyUsed

        case .feeItemOnSourceAndPaymentMethod(let overlap):
            self = .invalidConfiguration(
                .init(kind: .feeItemOnSourceAndPaymentMethod, itemName: overlap.value.feeItemName)
            )

        case .duplicateFeeItem(let duplicate):
            self = .invalidConfiguration(
                .init(kind: .duplicateFeeItem, itemName: duplicate.value.feeItemName)
            )

        case .duplicateAcceptedPaymentMethod(let duplicate):
            self = .invalidConfiguration(
                .init(
                    kind: .duplicateAcceptedPaymentMethod,
                    itemName: duplicate.value.paymentMethodName
                )
            )

        case .unknownFeeItem(let unknown):
            self = .invalidConfiguration(
                .init(kind: .unknownFeeItem, itemName: unknown.value.feeItemName)
            )

        case .unknownPaymentMethod(let unknown):
            self = .invalidConfiguration(
                .init(kind: .unknownPaymentMethod, itemName: unknown.value.paymentMethodName)
            )

        case .invalidFeeValue(let invalid):
            self = .invalidConfiguration(
                .init(kind: .invalidValue, itemName: invalid.value.feeItemName)
            )
        }
    }
}
