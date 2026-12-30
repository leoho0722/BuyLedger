//
//  OrderEditStoreTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation

@testable import BuyLedger

/// 使用訂單表單共用 Store 的測試共用的訂單內容與欄位填寫
enum OrderEditStoreTestSupport {

}

// MARK: - Internal Method

extension OrderEditStoreTestSupport {

    /// 填好新訂單的必填欄位：客戶、訂單來源與類別
    ///
    /// - Parameter host: 可以編輯的表單
    @MainActor
    static func fillRequiredFields(of host: OrderEditStoreFactory.Host) {
        host.send(SharedPresentation.orderedit.OrderEditIntent.CustomerNameChanged(name: "陳美惠"))
        host.send(SharedPresentation.orderedit.OrderEditIntent.OrderSourceSelected(name: "IG"))
        host.send(SharedPresentation.orderedit.OrderEditIntent.CategorySelected(name: "美妝"))
    }

    /// 建立已填好必填欄位、備註空白的訂單 `A0001`
    ///
    /// - Parameters:
    ///   - customerName: 客戶名稱
    ///   - categories: 商品類別
    ///   - chargedAmount: 客戶實付
    ///   - notes: 備註
    ///   - photos: 照片的內容
    /// - Returns: 寫入資料庫的訂單
    static func makeOrder(
        customerName: String = "陳美惠",
        categories: [String] = ["美妝"],
        chargedAmount: Decimal = 1_000,
        notes: String = "",
        photos: [Data] = []
    ) -> LedgerOrder {
        .fixture(
            id: "A0001",
            customer: LedgerCustomer(name: customerName, initials: "MH", tier: .regular),
            chargedAmount: chargedAmount,
            orderSource: "IG",
            categories: categories,
            paymentMethod: "轉帳",
            notes: notes,
            photos: photos
        )
    }
}
