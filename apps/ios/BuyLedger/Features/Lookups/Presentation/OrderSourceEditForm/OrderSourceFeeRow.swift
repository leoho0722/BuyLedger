//
//  OrderSourceFeeRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單來源編輯表單的一列費用，訂單來源自身與接受的付款方式底下的費用共用
struct OrderSourceFeeRow: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這一列的序位，從 0 起算，用來掛上無障礙識別碼；付款方式底下的費用在所有付款方式之間連續編號
    let index: Int

    /// 費用項目名稱，同一清單內不重複
    let feeItemName: String

    /// 數值欄的內容：比例是百分比 (5 代表 5%)，固定金額是新台幣金額；讀不懂時為 `nil`
    let value: Decimal?

    /// 這一列可以改選的費用項目名稱，依名稱排序
    let options: [String]

    // MARK: - Computed Properties

    /// 費用項目名稱，作為列的識別值
    var id: String {
        feeItemName
    }
}

// MARK: - Init

extension OrderSourceFeeRow {

    /// 由共用模組的費用列建立
    ///
    /// - Parameters:
    ///   - row: 共用模組的費用列
    ///   - index: 這一列的序位
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ row: SharedPresentation.lookups.ordersources.OrderSourceFeeRow,
        index: Int,
        reader: SharedFieldReader
    ) {
        self.init(
            index: index,
            feeItemName: row.feeItemName,
            value: reader.decimal(row.value, field: "form.fees.value"),
            options: row.options
        )
    }
}
