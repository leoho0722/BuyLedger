//
//  BLUITestSeedCampaigns.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/19.
//

import Foundation

#if DEBUG

/// 建立開團與營收歸屬情境的開團、訂單及其對應關係
struct BLUITestSeedCampaigns {

    // MARK: - Properties

    /// 組裝種子訂單共用的欄位與日期
    private let orderValues = BLUITestSeedOrderValues()
}

// MARK: - Nested Types

private extension BLUITestSeedCampaigns {

    /// 開團種子的相對日期
    struct CampaignSchedule {

        /// 開始日期距參考日的天數
        let open: Int

        /// 截止日期距參考日的天數
        let close: Int

        /// 結算日期距參考日的天數，未結算為 `nil`
        let settled: Int?
    }

    /// 訂單種子對應的開團、收款狀態與相對日期
    struct CampaignOrderAssignment {

        /// 歸屬的開團名稱
        let name: String

        /// 收款狀態
        let receipt: PaymentReceiptStatus

        /// 訂單距參考日的天數
        let daysBefore: Int
    }
}

// MARK: - Internal Method

extension BLUITestSeedCampaigns {

    /// 產生 `revenueAttribution` 的開團資料
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 供營收歸屬驗收的兩筆開團
    func makeRevenueAttributionCampaigns(referenceDate: Date) -> [Campaign] {
        [
            Campaign(
                id: "UITEST-REV-CAM-001",
                name: "營收驗收美妝團",
                openDate: orderValues.date(daysBefore: 10, from: referenceDate),
                closeDate: nil,
                status: .ongoing,
                settledDate: nil,
                notes: ""
            ),
            Campaign(
                id: "UITEST-REV-CAM-002",
                name: "營收驗收服飾團",
                openDate: orderValues.date(daysBefore: 10, from: referenceDate),
                closeDate: nil,
                status: .ongoing,
                settledDate: nil,
                notes: ""
            ),
        ]
    }

    /// 產生 `revenueAttribution` 的訂單：兩筆來源訂單與一筆合併結果
    ///
    /// - Parameters:
    ///   - referenceDate: 推導日期的基準時間點
    ///   - campaigns: 已寫入的開團，依序對應兩筆來源訂單
    /// - Returns: 供總覽、趨勢、類別與開團排行交叉核對的訂單
    /// - Note: 合併結果的金額與運費是兩筆來源的逐欄加總，與實際合併的結果一致
    func makeRevenueAttributionOrders(
        referenceDate: Date,
        campaigns: [Campaign]
    ) -> [LedgerOrder] {
        guard campaigns.count >= 2 else {
            return []
        }

        let firstSourceID = "UITEST-REV-001"
        let secondSourceID = "UITEST-REV-002"

        let firstSource = orderValues.makeOrder(
            id: firstSourceID,
            customer: orderValues.makeCustomer("營收驗收甲", "RA"),
            status: .delivered,
            date: orderValues.date(daysBefore: 1, from: referenceDate),
            items: [
                orderValues.makeItem(
                    seed: 701,
                    name: "營收驗收美妝品",
                    quantity: 1,
                    unitPrice: 6_000
                ),
            ],
            itemCost: 6_000,
            categories: ["美妝"],
            chargedAmount: 10_000,
            campaignNames: [campaigns[0].name],
            paymentReceiptStatus: .received
        )

        let secondSource = orderValues.makeOrder(
            id: secondSourceID,
            customer: orderValues.makeCustomer("營收驗收乙", "RB"),
            status: .delivered,
            date: orderValues.date(daysBefore: 2, from: referenceDate),
            items: [
                orderValues.makeItem(
                    seed: 702,
                    name: "營收驗收服飾品",
                    quantity: 1,
                    unitPrice: 5_000
                ),
            ],
            itemCost: 5_000,
            categories: ["服飾"],
            chargedAmount: 8_000,
            campaignNames: [campaigns[1].name],
            paymentReceiptStatus: .received
        )

        let mergeResult = orderValues.makeOrder(
            id: "UITEST-REV-RESULT",
            customer: orderValues.makeCustomer("營收驗收合併", "RC"),
            status: .delivered,
            date: orderValues.date(daysBefore: 0, from: referenceDate),
            items: [
                orderValues.makeItem(
                    seed: 703,
                    name: "營收驗收合併品",
                    quantity: 1,
                    unitPrice: 11_000
                ),
            ],
            itemCost: 11_000,
            orderSource: "官方網站",
            categories: [],
            chargedAmount: 18_000,
            domesticShipping: 120,
            internationalShipping: 560,
            campaignNames: [],
            paymentReceiptStatus: .received,
            mergedSourceIDs: [firstSourceID, secondSourceID]
        )

        return [firstSource, secondSource, mergeResult]
    }

    /// 把 `Campaign.sampleCampaigns` 改寫成相對日期，產生 `campaignsWithOrders` 的開團 (共 2 筆)
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 開團種子
    func makeCampaigns(referenceDate: Date) -> [Campaign] {
        let schedules = [
            CampaignSchedule(open: 20, close: -7, settled: nil),
            CampaignSchedule(open: 60, close: 45, settled: 25),
        ]

        return zip(Campaign.sampleCampaigns, schedules).map { campaign, schedule in
            Campaign(
                id: campaign.id,
                name: campaign.name,
                openDate: orderValues.date(daysBefore: schedule.open, from: referenceDate),
                closeDate: orderValues.date(daysBefore: schedule.close, from: referenceDate),
                status: campaign.status,
                settledDate: schedule.settled.map {
                    orderValues.date(daysBefore: $0, from: referenceDate)
                },
                notes: campaign.notes
            )
        }
    }

    /// 產生 `campaignsWithOrders` 的訂單資料
    ///
    /// - Parameters:
    ///   - referenceDate: 推導日期的基準時間點
    ///   - campaigns: 已寫入的開團
    /// - Returns: 歸屬到指定開團的訂單種子
    func makeCampaignOrders(referenceDate: Date, campaigns: [Campaign]) -> [LedgerOrder] {
        let orders = BLUITestSeedOrders().makeFullOrders(referenceDate: referenceDate)

        guard campaigns.count >= 2 else {
            print("[BuyLedger][UITest] 開團少於 2 筆，campaignsWithOrders 的訂單改為全部未歸團")

            return orders
        }

        let assignments = [
            CampaignOrderAssignment(name: campaigns[0].name, receipt: .received, daysBefore: 4),
            CampaignOrderAssignment(name: campaigns[0].name, receipt: .pending, daysBefore: 6),
            CampaignOrderAssignment(name: campaigns[1].name, receipt: .received, daysBefore: 50),
            CampaignOrderAssignment(name: campaigns[0].name, receipt: .received, daysBefore: 9),
        ]

        let assigned = zip(orders.prefix(assignments.count), assignments).map { order, assignment in
            orderValues.rebuild(
                order,
                date: orderValues.date(daysBefore: assignment.daysBefore, from: referenceDate),
                campaignNames: [assignment.name],
                paymentReceiptStatus: assignment.receipt
            )
        }

        return assigned + orders.dropFirst(assignments.count)
    }
}

#endif
