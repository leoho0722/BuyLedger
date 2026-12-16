//
//  BLUITestSeedCategoryFilter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/19.
//

import Foundation

#if DEBUG

/// 提供一般分類篩選情境的商品類別、開團與訂單
struct BLUITestSeedCategoryFilter {

    // MARK: - Properties

    /// 分類篩選情境的進行中開團甲
    private let campaignA = "分類驗收進行中甲"

    /// 分類篩選情境的進行中開團乙
    private let campaignB = "分類驗收進行中乙"

    /// 分類篩選情境的已收單開團丙
    private let campaignC = "分類驗收已收團丙"

    /// 一般分類情境在基本四類之外增加的商品類別
    ///
    /// - Note: 以 2026-04-30 UTC 為參考時間，新增類別的「3C」與「零食」屬開團中
    ///   「書籍」與「aespa Lemonade QQ 音樂限定禮包」屬已收單
    let additionalCategoryNames = [
        "3C",
        "零食",
        "書籍",
        "aespa Lemonade QQ 音樂限定禮包",
    ]

    /// 組裝種子訂單共用的欄位與日期
    private let orderValues = BLUITestSeedOrderValues()
}

// MARK: - Internal Method

extension BLUITestSeedCategoryFilter {

    /// 產生 `categoryFilter` 的開團：兩個進行中 (甲、乙) 與一個已收單 (丙)
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 分類篩選一般情境的開團種子
    func makeCampaigns(referenceDate: Date) -> [Campaign] {
        [
            Campaign(
                id: "UITEST-CF-CMP-A",
                name: campaignA,
                openDate: orderValues.date(daysBefore: 20, from: referenceDate),
                closeDate: orderValues.date(daysBefore: -15, from: referenceDate),
                status: .ongoing,
                settledDate: nil,
                notes: ""
            ),
            Campaign(
                id: "UITEST-CF-CMP-B",
                name: campaignB,
                openDate: orderValues.date(daysBefore: 12, from: referenceDate),
                closeDate: orderValues.date(daysBefore: -5, from: referenceDate),
                status: .ongoing,
                settledDate: nil,
                notes: ""
            ),
            Campaign(
                id: "UITEST-CF-CMP-C",
                name: campaignC,
                openDate: orderValues.date(daysBefore: 30, from: referenceDate),
                closeDate: orderValues.date(daysBefore: 20, from: referenceDate),
                status: .closed,
                settledDate: orderValues.date(daysBefore: 5, from: referenceDate),
                notes: ""
            ),
        ]
    }

    /// 產生 `categoryFilter` 的 10 筆訂單
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 分類篩選一般情境的訂單種子
    /// - Note: 以 2026-04-30 UTC 為參考時間，預期篩選結果如下
    ///   - 不限條件：10 筆
    ///   - 本月、信用卡、類別 {美妝, 書籍}：4 筆，依序為
    ///     「UITEST-CF-001」、「UITEST-CF-004」、「UITEST-CF-007」、「UITEST-CF-010」
    func makeOrders(referenceDate: Date) -> [LedgerOrder] {
        [
            makeOrder(
                number: 1,
                categories: ["美妝"],
                paymentMethod: "信用卡",
                daysBefore: 2,
                campaignName: campaignA,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 2,
                categories: ["3C"],
                paymentMethod: "信用卡",
                daysBefore: 3,
                campaignName: campaignA,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 3,
                categories: ["美妝"],
                paymentMethod: "銀行轉帳",
                daysBefore: 4,
                campaignName: campaignB,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 4,
                categories: ["書籍"],
                paymentMethod: "信用卡",
                daysBefore: 5,
                campaignName: campaignC,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 5,
                categories: ["aespa Lemonade QQ 音樂限定禮包"],
                paymentMethod: "信用卡",
                daysBefore: 6,
                campaignName: campaignC,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 6,
                categories: ["美妝"],
                paymentMethod: "信用卡",
                daysBefore: 40,
                campaignName: campaignA,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 7,
                categories: ["美妝"],
                paymentMethod: "信用卡",
                daysBefore: 10,
                campaignName: nil,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 8,
                categories: ["零食"],
                paymentMethod: "信用卡",
                daysBefore: 8,
                campaignName: campaignB,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 9,
                categories: ["書籍"],
                paymentMethod: "無卡",
                daysBefore: 9,
                campaignName: campaignC,
                referenceDate: referenceDate
            ),
            makeOrder(
                number: 10,
                categories: ["美妝"],
                paymentMethod: "信用卡",
                daysBefore: 12,
                campaignName: campaignB,
                referenceDate: referenceDate
            ),
        ]
    }
}

// MARK: - Private Method

private extension BLUITestSeedCategoryFilter {

    /// 組出分類篩選情境的單筆訂單，編號即訂單識別值後三碼
    ///
    /// - Parameters:
    ///   - number: 訂單序號，從 1 起算
    ///   - categories: 訂單的商品類別
    ///   - paymentMethod: 付款方式名稱
    ///   - daysBefore: 訂單日期距參考日的天數
    ///   - campaignName: 歸屬的開團名稱，nil 代表未歸團
    ///   - referenceDate: 推導日期的基準時間點
    /// - Returns: 組出的訂單
    func makeOrder(
        number: Int,
        categories: [String],
        paymentMethod: String,
        daysBefore: Int,
        campaignName: String?,
        referenceDate: Date
    ) -> LedgerOrder {
        orderValues.makeOrder(
            id: String(format: "UITEST-CF-%03d", number),
            customer: orderValues.makeCustomer("分類驗收客", "CF"),
            status: .confirmed,
            date: orderValues.date(daysBefore: daysBefore, from: referenceDate),
            items: [
                orderValues.makeItem(
                    seed: 9_000 + number,
                    name: categories.joined(separator: "、"),
                    quantity: 1,
                    unitPrice: 1_000
                ),
            ],
            itemCost: 1_000,
            categories: categories,
            paymentMethod: paymentMethod,
            chargedAmount: 1_500,
            campaignNames: campaignName.map { [$0] } ?? [],
            paymentReceiptStatus: .pending
        )
    }
}

#endif
