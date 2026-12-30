//
//  OrderTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation

@testable import BuyLedger

/// 提供訂單測試共用的資料
enum OrderTestSupport {

}

// MARK: - Internal Method

extension OrderTestSupport {

    /// 建立固定欄位的測試訂單
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - date: 訂單日期
    ///   - photos: 訂單照片
    ///   - categories: 商品類別
    ///   - paymentMethod: 付款方式
    ///   - campaignNames: 所屬開團名稱
    /// - Returns: 套用參數後的訂單，其餘欄位為固定值
    static func makeOrder(
        id: String,
        date: Date = Date(timeIntervalSince1970: 0),
        photos: [Data] = [],
        categories: [String] = [],
        paymentMethod: String = "測試付款",
        campaignNames: [String] = []
    ) -> LedgerOrder {
        LedgerOrder.fixture(
            id: id,
            date: date,
            categories: categories,
            paymentMethod: paymentMethod,
            campaignNames: campaignNames,
            photos: photos
        )
    }
}
