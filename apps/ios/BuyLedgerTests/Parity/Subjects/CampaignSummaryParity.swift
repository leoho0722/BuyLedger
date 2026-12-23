//
//  CampaignSummaryParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

@testable import BuyLedger

/// 開團的分貨與結算彙總
struct CampaignSummaryParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "campaign-summary"
}

// MARK: - Nested Types

extension CampaignSummaryParity {

    /// 案例輸入
    struct Input: Codable {

        /// 要彙總的開團名稱
        var campaignName: String

        /// 全部訂單
        var orders: [ParityOrder]
    }

    /// 案例結果
    struct Expected: Codable {

        /// 未取消也未合併的訂單筆數
        var activeCount: Int

        /// 已到貨的訂單筆數
        var arrivedCount: Int

        /// 到貨進度，只用於進度條長度
        var deliveryRatio: Double

        /// 分貨清單，依客戶名稱排序
        var distribution: [DistributionRow]

        /// 利潤率
        var margin: CanonicalDecimal

        /// 歸屬這個開團的訂單編號，依輸入順序
        var memberOrderIDs: [String]

        /// 未收金額
        var outstandingAmount: CanonicalDecimal

        /// 毛利
        var profit: CanonicalDecimal

        /// 應收總額
        var receivables: CanonicalDecimal

        /// 已收金額
        var receivedAmount: CanonicalDecimal

        /// 已收比例，只用於進度條長度
        var receivedRatio: Double

        /// 總成本
        var totalCost: CanonicalDecimal

        /// 商品件數
        var totalItemQuantity: Int

        /// 總實際收款
        var totalRevenue: CanonicalDecimal
    }

    /// 分貨清單的一列
    struct DistributionRow: Codable {

        /// 客戶名稱，已去頭尾空白
        var customerName: String

        /// 是否全部已收款
        var isFullyReceived: Bool

        /// 這位客戶的訂單編號，依畫面的排列順序
        var orderIDs: [String]

        /// 應收金額
        var totalAmount: CanonicalDecimal

        /// 商品件數
        var totalQuantity: Int
    }
}

// MARK: - ParitySubjectProtocol

extension CampaignSummaryParity: ParitySubjectProtocol {

    /// 成員歸屬、分貨排序、收款與到貨進度的案例
    var cases: [ParityCase<Input>] {
        [
            makeCase("no member orders", [ParityOrder(id: "a", campaignNames: ["Summer"])]),
            makeCase(
                "customers listed by name with natural numbers",
                [
                    order(
                        "a",
                        customer: "Item 10",
                        charged: 1_290,
                        cost: 1_153,
                        quantity: 2
                    ),
                    order(
                        "b",
                        customer: "Item 2",
                        charged: 300,
                        cost: 120,
                        receipt: .received
                    ),
                ]
            ),
            makeCase(
                "customer names are trimmed before grouping",
                [
                    order(
                        "a",
                        customer: " Amy ",
                        charged: 600,
                        receipt: .received
                    ),
                    order(
                        "b",
                        customer: "Amy",
                        charged: 300,
                        quantity: 3
                    ),
                    order(
                        "c",
                        customer: "   ",
                        charged: 100,
                        receipt: .received
                    ),
                ]
            ),
            makeCase(
                "orders of a customer on the same date follow the id",
                [
                    order("b", charged: 1),
                    order("A", charged: 2),
                    order("a10", charged: 3),
                    order("a2", charged: 4),
                ]
            ),
            makeCase(
                "delivery progress ignores cancelled and merged orders",
                OrderStatus.allCases.map {
                    order(
                        $0.rawValue,
                        charged: 100,
                        cost: 40,
                        status: $0
                    )
                }
            ),
            makeCase(
                "merged result is not a member",
                [
                    order("a", charged: 1_000, status: .merged),
                    order("b", charged: 2_000, status: .merged),
                    ParityOrder(
                        id: "m",
                        chargedAmount: 3_000,
                        campaignNames: ["Spring"],
                        mergedSourceIDs: ["a", "b"]
                    ),
                ]
            ),
            makeCase(
                "nothing receivable",
                [
                    order(
                        "a",
                        charged: 0,
                        cost: 50,
                        receipt: .received
                    ),
                ]
            ),
            makeCase(
                "revenue differs from receivables after a cardless deduction",
                [
                    ParityOrder(
                        id: "a",
                        itemCost: 400,
                        chargedAmount: 900,
                        cardlessDeductionAmount: 100,
                        cardlessSupplementAmount: 30,
                        campaignNames: ["Spring", "Summer"],
                        feeEntries: [ParityFeeEntry(name: "Fee", value: "0.0367")]
                    ),
                ]
            ),
        ]
    }

    /// 彙總開團
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 開團彙總
    func evaluate(_ input: Input) -> Expected {
        let summary = CampaignSummary(
            campaignName: input.campaignName,
            orders: input.orders.map(\.ledgerOrder)
        )
        return Expected(
            activeCount: summary.activeCount,
            arrivedCount: summary.arrivedCount,
            deliveryRatio: summary.deliveryRatio,
            distribution: summary.distribution.map {
                DistributionRow(
                    customerName: $0.customerName,
                    isFullyReceived: $0.isFullyReceived,
                    orderIDs: $0.orders.map(\.id),
                    totalAmount: CanonicalDecimal($0.totalAmount),
                    totalQuantity: $0.totalQuantity
                )
            },
            margin: CanonicalDecimal(summary.margin),
            memberOrderIDs: summary.memberOrders.map(\.id),
            outstandingAmount: CanonicalDecimal(summary.outstandingAmount),
            profit: CanonicalDecimal(summary.profit),
            receivables: CanonicalDecimal(summary.receivables),
            receivedAmount: CanonicalDecimal(summary.receivedAmount),
            receivedRatio: summary.receivedRatio,
            totalCost: CanonicalDecimal(summary.totalCost),
            totalItemQuantity: summary.totalItemQuantity,
            totalRevenue: CanonicalDecimal(summary.totalRevenue)
        )
    }
}

// MARK: - Private Method

private extension CampaignSummaryParity {

    /// 建立開團 `Spring` 的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - orders: 全部訂單
    /// - Returns: 案例
    func makeCase(_ name: String, _ orders: [ParityOrder]) -> ParityCase<Input> {
        ParityCase(name: name, input: Input(campaignName: "Spring", orders: orders))
    }

    /// 建立開團 `Spring` 內的訂單，商品一件
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - customer: 客戶姓名
    ///   - charged: 收款金額
    ///   - cost: 商品成本
    ///   - quantity: 商品數量
    ///   - status: 訂單狀態
    ///   - receipt: 收款狀態
    /// - Returns: 訂單
    func order(
        _ id: String,
        customer: String = "Amy",
        charged: CanonicalDecimal,
        cost: CanonicalDecimal = 0,
        quantity: Int = 1,
        status: OrderStatus = .confirmed,
        receipt: PaymentReceiptStatus = .pending
    ) -> ParityOrder {
        ParityOrder(
            id: id,
            customer: ParityOrder.Customer(name: customer),
            status: status,
            items: [ParityOrder.Item(quantity: quantity)],
            itemCost: cost,
            chargedAmount: charged,
            campaignNames: ["Spring"],
            paymentReceiptStatus: receipt
        )
    }
}
