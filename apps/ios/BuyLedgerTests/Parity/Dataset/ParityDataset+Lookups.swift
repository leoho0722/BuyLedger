//
//  ParityDataset+Lookups.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

// MARK: - Init

extension ParityDataset.PaymentMethod {

    /// 由 App 的付款方式轉換
    ///
    /// - Parameter info: 付款方式
    init(_ info: PaymentMethodInfo) {
        self.init(
            name: info.name,
            isCardless: info.isCardless,
            isBankTransfer: info.isBankTransfer
        )
    }
}

extension ParityDataset.FeeValue {

    /// 由 App 的費用項目值轉換
    ///
    /// - Parameter fee: 費用項目值
    init(_ fee: FeeItemValue) {
        self.init(feeItemName: fee.feeItemName, value: CanonicalDecimal(fee.value))
    }
}

extension ParityDataset.OrderSource {

    /// 由 App 的訂單來源轉換
    ///
    /// - Parameter info: 訂單來源
    init(_ info: OrderSourceInfo) {
        self.init(
            name: info.name,
            fees: info.fees.map { ParityDataset.FeeValue($0) },
            acceptedPaymentMethods: info.acceptedPaymentMethods.map {
                ParityDataset.AcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: $0.fees.map { ParityDataset.FeeValue($0) }
                )
            }
        )
    }
}

extension ParityDataset.FeeItem {

    /// 由 App 的費用項目轉換
    ///
    /// - Parameter info: 費用項目
    init(_ info: FeeItemInfo) {
        self.init(
            name: info.name,
            calculation: info.calculation,
            rateBase: info.rateBase,
            rounding: info.rounding,
            defaultValue: CanonicalDecimal(info.defaultValue),
            appliesToNewOrders: info.appliesToNewOrders
        )
    }
}

// MARK: - Computed Properties

extension ParityDataset.PaymentMethod {

    /// 資料庫內的紀錄
    var record: PaymentMethodRecord {
        PaymentMethodRecord(name: name, isCardless: isCardless, isBankTransfer: isBankTransfer)
    }
}

extension ParityDataset.FeeValue {

    /// App 使用的費用項目值
    var feeItemValue: FeeItemValue {
        FeeItemValue(feeItemName: feeItemName, value: value.value)
    }

    /// 資料庫內的費用
    var persisted: PersistedFeeItemValue {
        PersistedFeeItemValue(feeItemName: feeItemName, value: value.value)
    }
}

extension ParityDataset.OrderSource {

    /// App 使用的訂單來源
    var orderSourceInfo: OrderSourceInfo {
        OrderSourceInfo(
            name: name,
            fees: fees.map(\.feeItemValue),
            acceptedPaymentMethods: acceptedPaymentMethods.map {
                AcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: $0.fees.map(\.feeItemValue)
                )
            }
        )
    }

    /// 資料庫內的紀錄
    var record: OrderSourceRecord {
        let record = OrderSourceRecord(name: name)
        record.fees = fees.map(\.persisted)
        record.acceptedPaymentMethods = acceptedPaymentMethods.map {
            PersistedAcceptedPaymentMethod(
                paymentMethodName: $0.paymentMethodName,
                fees: $0.fees.map(\.persisted)
            )
        }
        return record
    }
}

extension ParityDataset.FeeItem {

    /// App 使用的費用項目
    var feeItemInfo: FeeItemInfo {
        FeeItemInfo(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            defaultValue: defaultValue.value,
            appliesToNewOrders: appliesToNewOrders
        )
    }

    /// 資料庫內的紀錄
    var record: FeeItemRecord {
        FeeItemRecord(
            name: name,
            calculation: calculation.rawValue,
            rateBase: rateBase.rawValue,
            rounding: rounding.rawValue,
            defaultValue: defaultValue.value,
            appliesToNewOrders: appliesToNewOrders
        )
    }
}
