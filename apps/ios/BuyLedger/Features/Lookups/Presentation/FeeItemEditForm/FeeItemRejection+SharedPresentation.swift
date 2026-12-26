//
//  FeeItemRejection+SharedPresentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

// MARK: - Init

extension FeeItemRejection {

    /// 由共用模組擋下表單的原因建立
    ///
    /// - Parameter rejection: 共用模組擋下表單的原因
    init(_ rejection: any SharedPresentation.lookups.feeitems.FeeItemFormRejection) {
        switch rejection.sealedType() {
        case .emptyName:
            self = .invalidValue(.emptyName)

        case .rateOutOfRange:
            self = .invalidValue(.rateOutOfRange)

        case .negativeFixedAmount:
            self = .invalidValue(.negativeFixedAmount)

        case .nameAlreadyUsed:
            self = .nameAlreadyUsed

        case .calculationLocked(let locked):
            self = .calculationLocked(
                referencingOrderSources: locked.value.referencingOrderSources
            )
        }
    }
}
