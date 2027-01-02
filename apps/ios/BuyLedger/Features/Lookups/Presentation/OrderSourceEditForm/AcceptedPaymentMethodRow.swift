//
//  AcceptedPaymentMethodRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import BuyLedgerSharedPresentation

/// 訂單來源編輯表單中一個接受的付款方式與它底下的費用
struct AcceptedPaymentMethodRow: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這個區段在接受的付款方式中的位置，從 0 起算，用來掛上無障礙識別碼
    let index: Int

    /// 付款方式名稱，接受清單內不重複
    let paymentMethodName: String

    /// 這個區段可以改選的付款方式名稱，依名稱排序
    let options: [String]

    /// 底下的費用列，依加入的順序
    let fees: [OrderSourceFeeRow]

    /// 是否還有可以加在這個付款方式底下的費用項目
    let canAddFee: Bool

    // MARK: - Computed Properties

    /// 付款方式名稱，作為區段的識別值
    var id: String {
        paymentMethodName
    }
}

// MARK: - Init

extension AcceptedPaymentMethodRow {

    /// 由共用模組的付款方式列建立
    ///
    /// - Parameters:
    ///   - row: 共用模組的付款方式列
    ///   - index: 這個區段的位置
    ///   - firstFeeIndex: 底下第一列費用的序位，等於前面所有付款方式的費用列數
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ row: SharedPresentation.lookups.ordersources.OrderSourcePaymentRow,
        index: Int,
        firstFeeIndex: Int,
        reader: SharedFieldReader
    ) {
        self.init(
            index: index,
            paymentMethodName: row.paymentMethodName,
            options: row.options,
            fees: row.fees.enumerated().map { offset, fee in
                OrderSourceFeeRow(fee, index: firstFeeIndex + offset, reader: reader)
            },
            canAddFee: row.canAddFee
        )
    }
}
