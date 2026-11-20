//
//  BLUITestSeedAnalytics.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/19.
//

import Foundation

#if DEBUG

/// 建立客戶排行與分析區間情境的訂單
struct BLUITestSeedAnalytics {

    // MARK: - Properties

    /// 組裝種子訂單共用的欄位與日期
    private let orderValues = BLUITestSeedOrderValues()
}

// MARK: - Nested Types

private extension BLUITestSeedAnalytics {

    /// 客戶排行的一筆種子訂單資料
    struct RankingOrder {

        /// 訂單識別值
        let id: String

        /// 客戶姓名
        let name: String

        /// 客戶縮寫
        let initials: String

        /// 客戶分級
        let tier: CustomerTier

        /// 訂單距參考日的天數
        let daysBefore: Int

        /// 收款金額
        let charged: Decimal

        /// 商品成本
        let cost: Decimal
    }
}

// MARK: - Internal Method

extension BLUITestSeedAnalytics {

    /// 產生 `customerRanking` 的訂單：4 位客戶、金額高低差明顯的 5 筆 (第 1 位客戶佔 2 筆)
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 供客戶排行的訂單種子
    func makeCustomerRankingOrders(referenceDate: Date) -> [LedgerOrder] {
        let entries = [
            RankingOrder(
                id: "UITEST-RNK-001",
                name: "林書宇",
                initials: "SY",
                tier: .vip,
                daysBefore: 2,
                charged: 60_000,
                cost: 36_000
            ),
            RankingOrder(
                id: "UITEST-RNK-002",
                name: "林書宇",
                initials: "SY",
                tier: .vip,
                daysBefore: 5,
                charged: 20_000,
                cost: 12_000
            ),
            RankingOrder(
                id: "UITEST-RNK-003",
                name: "Mika 周",
                initials: "MZ",
                tier: .regular,
                daysBefore: 3,
                charged: 45_000,
                cost: 27_000
            ),
            RankingOrder(
                id: "UITEST-RNK-004",
                name: "Ariel 陳",
                initials: "AC",
                tier: .regular,
                daysBefore: 4,
                charged: 24_000,
                cost: 14_000
            ),
            RankingOrder(
                id: "UITEST-RNK-005",
                name: "Iris 楊",
                initials: "IY",
                tier: .new,
                daysBefore: 6,
                charged: 12_000,
                cost: 7_000
            ),
        ]

        return entries.enumerated().map { index, entry in
            orderValues.makeOrder(
                id: entry.id,
                customer: orderValues.makeCustomer(entry.name, entry.initials, tier: entry.tier),
                status: .delivered,
                date: orderValues.date(daysBefore: entry.daysBefore, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 400 + index,
                        name: "代購商品 \(index + 1)",
                        quantity: 1,
                        unitPrice: entry.cost
                    ),
                ],
                itemCost: entry.cost,
                chargedAmount: entry.charged
            )
        }
    }

    /// 產生 `insightsRange` 的訂單：自參考日往前 12 個月每月各 1 筆 (共 12 筆)，金額逐月遞減
    ///
    /// - Parameters:
    ///   - referenceDate: 推導日期的基準時間點
    ///   - orderSourceNames: 種子訂單來源的非空清單
    ///   - categoryNames: 種子商品類別的非空清單
    /// - Returns: 供分析區間的訂單種子
    func makeInsightsRangeOrders(
        referenceDate: Date,
        orderSourceNames: [String],
        categoryNames: [String]
    ) -> [LedgerOrder] {
        let calendar = orderValues.calendar
        let start = calendar.startOfDay(for: referenceDate)
        return (0..<12).map { offset in
            // 西曆 UTC 加減整月不會失敗，失敗代表行事曆設定錯誤
            guard let date = calendar.date(byAdding: .month, value: -offset, to: start) else {
                preconditionFailure("[BuyLedger][UITest] 無法推導 \(offset) 個月前的日期")
            }

            let charged = Decimal(30_000 - offset * 2_000)
            let cost = Decimal(18_000 - offset * 1_200)

            return orderValues.makeOrder(
                id: String(format: "UITEST-INS-%03d", offset + 1),
                customer: orderValues.makeCustomer("Vivi 王", "VW"),
                status: .delivered,
                date: date,
                items: [
                    orderValues.makeItem(
                        seed: 500 + offset,
                        name: "月度代購商品 \(offset + 1)",
                        quantity: 1,
                        unitPrice: cost
                    ),
                ],
                itemCost: cost,
                orderSource: orderSourceNames[offset % orderSourceNames.count],
                categories: [categoryNames[offset % categoryNames.count]],
                chargedAmount: charged
            )
        }
    }
}

#endif
