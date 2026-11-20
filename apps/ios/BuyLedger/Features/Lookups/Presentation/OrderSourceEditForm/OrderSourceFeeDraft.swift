//
//  OrderSourceFeeDraft.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單來源表單中一列費用的草稿，數值依費用項目的算法以百分比或 TWD 輸入
struct OrderSourceFeeDraft: Equatable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱，同一清單內不重複，也作為列的識別
    let feeItemName: String

    /// 輸入的數值，比例為百分比 (5 代表 5%)，固定金額為 TWD
    let value: Decimal

    // MARK: - Init

    /// 以費用項目名稱與輸入的數值建立一列草稿
    ///
    /// - Parameters:
    ///   - feeItemName: 費用項目名稱
    ///   - value: 輸入的數值，比例為百分比
    init(feeItemName: String, value: Decimal) {
        self.feeItemName = feeItemName
        self.value = value
    }

    /// 建立新增一列費用時的草稿，數值為費用項目的預設值，比例以百分比顯示
    ///
    /// - Parameter item: 選定的費用項目
    init(defaultFor item: FeeItemInfo) {
        feeItemName = item.name
        value = item.calculation == .rate ? item.defaultValue * 100 : item.defaultValue
    }

    /// 將保存的費用換算為草稿的一列，比例以百分比顯示，固定金額原樣
    ///
    /// - Parameters:
    ///   - fee: 保存的費用，數值為小數或 TWD
    ///   - catalog: 目錄，決定費用項目的算法
    init(_ fee: FeeItemValue, in catalog: LookupCatalog) {
        let calculation = catalog.feeItems.first { $0.name == fee.feeItemName }?.calculation
        let isRate = calculation == .rate
        feeItemName = fee.feeItemName
        value = isRate ? fee.value * 100 : fee.value
    }
}
