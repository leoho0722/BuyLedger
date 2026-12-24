//
//  SharedLookupRejection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 主檔的寫入被業務規則拒絕的原因，以代碼與名稱表示，和共用模組交出的寫法相同
struct SharedLookupRejection: Equatable, Sendable {

    // MARK: - Properties

    /// 原因的代碼，可以寫進問題紀錄
    let reason: String

    /// 造成違反的名稱，原因沒有帶名稱時是空的；使用者取的名稱不可以寫進問題紀錄
    let names: [String]
}

// MARK: - Init

extension SharedLookupRejection {

    /// 由費用項目被拒絕的原因轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter rejection: 費用項目被拒絕的原因
    init(_ rejection: FeeItemRejection) {
        switch rejection {
        case .invalidValue(.emptyName):
            self.init(reason: "emptyName", names: [])

        case .invalidValue(.rateOutOfRange):
            self.init(reason: "rateOutOfRange", names: [])

        case .invalidValue(.negativeFixedAmount):
            self.init(reason: "negativeFixedAmount", names: [])

        case .nameAlreadyUsed:
            self.init(reason: "nameAlreadyUsed", names: [])

        case .calculationLocked(let referencingOrderSources):
            self.init(reason: "calculationLocked", names: referencingOrderSources)
        }
    }

    /// 由訂單來源被拒絕的原因轉換
    ///
    /// - Parameter rejection: 訂單來源被拒絕的原因
    init(_ rejection: OrderSourceRejection) {
        switch rejection {
        case .emptyName:
            self.init(reason: "emptyName", names: [])

        case .nameAlreadyUsed:
            self.init(reason: "nameAlreadyUsed", names: [])

        case .invalidConfiguration(.feeItemOnSourceAndPaymentMethod(let name)):
            self.init(reason: "feeItemOnSourceAndPaymentMethod", names: [name])

        case .invalidConfiguration(.duplicateFeeItem(let name)):
            self.init(reason: "duplicateFeeItem", names: [name])

        case .invalidConfiguration(.duplicateAcceptedPaymentMethod(let name)):
            self.init(reason: "duplicateAcceptedPaymentMethod", names: [name])

        case .invalidConfiguration(.unknownFeeItem(let name)):
            self.init(reason: "unknownFeeItem", names: [name])

        case .invalidConfiguration(.unknownPaymentMethod(let name)):
            self.init(reason: "unknownPaymentMethod", names: [name])

        case .invalidConfiguration(.invalidValue(let name)):
            self.init(reason: "invalidValue", names: [name])
        }
    }
}

// MARK: - Computed Properties

extension SharedLookupRejection {

    /// 費用項目被拒絕的原因，不認得代碼時為 `nil`
    var feeItemRejection: FeeItemRejection? {
        switch reason {
        case "emptyName":
            return .invalidValue(.emptyName)

        case "rateOutOfRange":
            return .invalidValue(.rateOutOfRange)

        case "negativeFixedAmount":
            return .invalidValue(.negativeFixedAmount)

        case "nameAlreadyUsed":
            return .nameAlreadyUsed

        case "calculationLocked":
            return .calculationLocked(referencingOrderSources: names)

        default:
            return nil
        }
    }

    /// 訂單來源被拒絕的原因，不認得代碼或缺少名稱時為 `nil`
    var orderSourceRejection: OrderSourceRejection? {
        switch reason {
        case "emptyName":
            return .emptyName

        case "nameAlreadyUsed":
            return .nameAlreadyUsed

        default:
            return names.first.flatMap { violation(named: $0) }.map { .invalidConfiguration($0) }
        }
    }
}

// MARK: - Private Method

private extension SharedLookupRejection {

    /// 訂單來源設定違反的規則
    ///
    /// - Parameter name: 造成違反的費用項目或付款方式名稱
    /// - Returns: 違反的規則，不認得代碼時為 `nil`
    func violation(named name: String) -> OrderSourceConfigurationViolation? {
        switch reason {
        case "feeItemOnSourceAndPaymentMethod":
            return .feeItemOnSourceAndPaymentMethod(feeItemName: name)

        case "duplicateFeeItem":
            return .duplicateFeeItem(feeItemName: name)

        case "duplicateAcceptedPaymentMethod":
            return .duplicateAcceptedPaymentMethod(paymentMethodName: name)

        case "unknownFeeItem":
            return .unknownFeeItem(feeItemName: name)

        case "unknownPaymentMethod":
            return .unknownPaymentMethod(paymentMethodName: name)

        case "invalidValue":
            return .invalidValue(feeItemName: name)

        default:
            return nil
        }
    }
}
