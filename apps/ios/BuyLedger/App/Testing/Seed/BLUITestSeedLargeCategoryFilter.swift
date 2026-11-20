//
//  BLUITestSeedLargeCategoryFilter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/19.
//

import Foundation

#if DEBUG

/// 提供大量分類情境的主檔選項、開團與訂單
struct BLUITestSeedLargeCategoryFilter {

    // MARK: - Properties

    /// 大量分類情境的進行中開團名稱
    private let campaignName = "分類驗收大量進行中團"

    /// 組裝種子訂單共用的欄位與日期
    private let orderValues = BLUITestSeedOrderValues()
}

// MARK: - Computed Properties

extension BLUITestSeedLargeCategoryFilter {

    /// 提供 `categoryFilterLarge` 的商品類別主檔「類別 001」至「類別 300」
    ///
    /// - Note: 以 2026-04-30 UTC 為參考時間，「類別 001」至「類別 005」屬開團中，其餘 295 個屬已收單
    var categoryNames: [String] {
        (1...300).map { String(format: "類別 %03d", $0) }
    }

    /// `categoryFilterLarge` 的付款方式主檔，「付款方式 01」至「付款方式 30」，皆非無卡、非銀行轉帳、非貨到付款
    var paymentMethods: [PaymentMethodInfo] {
        (1...30).map {
            PaymentMethodInfo(name: String(format: "付款方式 %02d", $0), flags: .none)
        }
    }
}

// MARK: - Internal Method

extension BLUITestSeedLargeCategoryFilter {

    /// 產生 `categoryFilterLarge` 的進行中開團，只有前五筆訂單歸屬於它
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 大量分類情境的進行中開團
    func makeCampaigns(referenceDate: Date) -> [Campaign] {
        [
            Campaign(
                id: "UITEST-CFL-CMP",
                name: campaignName,
                openDate: orderValues.date(daysBefore: 20, from: referenceDate),
                closeDate: orderValues.date(daysBefore: -15, from: referenceDate),
                status: .ongoing,
                settledDate: nil,
                notes: ""
            ),
        ]
    }

    /// 產生 `categoryFilterLarge` 的 300 筆訂單，每個類別各一筆
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 大量分類情境的訂單種子
    /// - Note: 前五筆歸屬大量進行中團，其餘未歸團
    /// - Note: 依序輪流使用 30 種付款方式
    /// - Note: 訂單日期介於參考日前 1 至 28 天
    func makeOrders(referenceDate: Date) -> [LedgerOrder] {
        let methods = paymentMethods

        return categoryNames.enumerated().map { index, category in
            let number = index + 1
            return makeOrder(
                number: number,
                category: category,
                paymentMethod: methods[index % methods.count].name,
                daysBefore: index % 28 + 1,
                campaignName: number <= 5 ? campaignName : nil,
                referenceDate: referenceDate
            )
        }
    }
}

// MARK: - Private Method

private extension BLUITestSeedLargeCategoryFilter {

    /// 組出大量分類情境的單筆訂單
    ///
    /// - Parameters:
    ///   - number: 訂單序號，從 1 起算
    ///   - category: 訂單的商品類別
    ///   - paymentMethod: 付款方式名稱
    ///   - daysBefore: 訂單日期距參考日的天數
    ///   - campaignName: 歸屬的開團名稱，`nil` 代表未歸團
    ///   - referenceDate: 推導日期的基準時間點
    /// - Returns: 組出的訂單
    func makeOrder(
        number: Int,
        category: String,
        paymentMethod: String,
        daysBefore: Int,
        campaignName: String?,
        referenceDate: Date
    ) -> LedgerOrder {
        orderValues.makeOrder(
            id: String(format: "UITEST-CFL-%03d", number),
            customer: orderValues.makeCustomer("大量驗收客", "CL"),
            status: .confirmed,
            date: orderValues.date(daysBefore: daysBefore, from: referenceDate),
            items: [
                orderValues.makeItem(
                    seed: 10_000 + number,
                    name: category,
                    quantity: 1,
                    unitPrice: 1_000
                ),
            ],
            itemCost: 1_000,
            categories: [category],
            paymentMethod: paymentMethod,
            chargedAmount: 1_500,
            campaignNames: campaignName.map { [$0] } ?? [],
            paymentReceiptStatus: .pending
        )
    }
}

#endif
