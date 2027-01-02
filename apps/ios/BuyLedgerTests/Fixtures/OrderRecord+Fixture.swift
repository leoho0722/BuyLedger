//
//  OrderRecord+Fixture.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/31.
//

import Foundation

@testable import BuyLedger

// MARK: - Internal Method

extension OrderRecord {

    /// 建立不引用任何主檔的訂單，匯入時不會記錄問題
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - customerName: 客戶姓名
    ///   - currency: 幣別
    ///   - notes: 備註
    ///   - photos: 照片
    /// - Returns: 還沒有加入資料庫的訂單
    static func fixture(
        id: String = "A0001",
        customerName: String = "Amy",
        currency: CurrencyCode = .twd,
        notes: String = "",
        photos: [Data] = []
    ) -> OrderRecord {
        OrderRecord(
            order: .fixture(
                id: id,
                customer: LedgerCustomer(name: customerName, initials: "AM", tier: .regular),
                currency: currency,
                orderSource: "",
                paymentMethod: "",
                notes: notes,
                photos: photos
            )
        )
    }
}
