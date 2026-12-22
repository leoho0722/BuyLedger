//
//  RevenueAttributionParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

@testable import BuyLedger

/// 哪些訂單計入營收與類別收益，以及合併兩筆訂單後的完整內容
struct RevenueAttributionParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "revenue-attribution"
}

// MARK: - Nested Types

extension RevenueAttributionParity {

    /// 案例輸入
    struct Input: Codable {

        /// 全部訂單
        var orders: [ParityOrder]

        /// 計算前要做的合併；不合併時為缺值
        @ExplicitNull var merge: Merge?
    }

    /// 合併的設定
    struct Merge: Codable {

        /// 主訂單的編號
        var primaryID = "a"

        /// 副訂單的編號
        var secondaryID = "b"

        /// 合併結果儲存時的編號
        var resultID = "m"

        /// 合併當下的時間
        var nowEpochMillis: EpochMilliseconds = "2026-04-20T09:30:00.000+08:00"

        /// 屬於無卡付款的付款方式名稱
        var cardlessPaymentMethods: [String] = []
    }

    /// 案例結果
    struct Expected: Codable {

        /// 計入營收的訂單編號，依輸入順序
        var attributedOrderIDs: [String]

        /// 計入類別收益的訂單編號，依輸入順序
        var categoryCountedOrderIDs: [String]

        /// 合併結果；沒有合併時為缺值
        @ExplicitNull var mergedOrder: ParityOrder?
    }
}

// MARK: - ParitySubjectProtocol

extension RevenueAttributionParity: ParitySubjectProtocol {

    /// 歸屬規則與合併的案例
    var cases: [ParityCase<Input>] {
        attributionCases + mergeCases
    }

    /// 先依設定合併，再列出計入營收與類別收益的訂單
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 計入的訂單編號與合併結果
    /// - Throws: 找不到要合併的訂單時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        var orders = input.orders.map(\.ledgerOrder)
        var mergedOrder: ParityOrder?
        if let merge = input.merge {
            let merged = try applying(merge, to: orders)
            orders = merged.orders
            mergedOrder = ParityOrder(merged.result)
        }
        return Expected(
            attributedOrderIDs: LedgerOrder.revenueAttributionOrders(from: orders).map(\.id),
            categoryCountedOrderIDs: orders.filter(\.isCountedInCategoryBreakdown).map(\.id),
            mergedOrder: mergedOrder
        )
    }
}

// MARK: - Private Method

private extension RevenueAttributionParity {

    /// 不做合併的案例：每種狀態、已合併的來源與結果、取消的合併結果
    var attributionCases: [ParityCase<Input>] {
        let sources = [
            ParityOrder(id: "a", status: .merged, chargedAmount: 1_000),
            ParityOrder(id: "b", status: .merged, chargedAmount: 2_000),
        ]
        return [
            attribution(
                "every order status",
                OrderStatus.allCases.map { ParityOrder(id: $0.rawValue, status: $0) }
            ),
            attribution(
                "merged result with its sources",
                sources + [
                    ParityOrder(id: "m", chargedAmount: 3_000, mergedSourceIDs: ["a", "b"]),
                    ParityOrder(id: "c", chargedAmount: 500),
                ]
            ),
            attribution(
                "source still confirmed is not counted twice",
                [
                    ParityOrder(id: "a", chargedAmount: 1_000),
                    ParityOrder(id: "m", chargedAmount: 1_000, mergedSourceIDs: ["a"]),
                ]
            ),
            attribution(
                "cancelled merged result",
                sources + [
                    ParityOrder(
                        id: "m",
                        status: .cancelled,
                        chargedAmount: 3_000,
                        mergedSourceIDs: ["a", "b"]
                    ),
                ]
            ),
        ]
    }

    /// 合併兩筆訂單的案例：備註的四種組合、照片順序、去重複與無卡付款
    var mergeCases: [ParityCase<Input>] {
        [
            merge("both notes and photos in order", primary: " first ", secondary: "second\n"),
            merge("only the primary has notes", primary: "first", secondary: "  "),
            merge("only the secondary has notes", primary: "", secondary: "second"),
            merge("no notes", primary: "", secondary: ""),
            ParityCase(
                name: "cardless secondary decides the payment method",
                input: Input(
                    orders: [
                        ParityOrder(
                            id: "a",
                            categories: ["Tea", "Snacks"],
                            paymentMethod: "Card",
                            campaignNames: ["Spring"]
                        ),
                        ParityOrder(
                            id: "b",
                            customer: ParityOrder.Customer(name: "Bob", initials: "BO", tier: .vip),
                            status: .arrived,
                            chargedAmount: 800,
                            cardlessDeductionAmount: 50,
                            cardlessSupplementAmount: 20,
                            categories: ["Snacks", "Cups"],
                            paymentMethod: "Installment",
                            reconciliationStatus: "Checked",
                            campaignNames: ["Spring", "Summer"],
                            paymentReceiptStatus: .received
                        ),
                    ],
                    merge: Merge(cardlessPaymentMethods: ["Installment"])
                )
            ),
        ]
    }

    /// 建立不做合併的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - orders: 全部訂單
    /// - Returns: 案例
    func attribution(_ name: String, _ orders: [ParityOrder]) -> ParityCase<Input> {
        ParityCase(name: name, input: Input(orders: orders, merge: nil))
    }

    /// 建立只差備註的合併案例，兩筆訂單都有商品、照片與比例費用
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - primary: 主訂單的備註
    ///   - secondary: 副訂單的備註
    /// - Returns: 案例
    func merge(_ name: String, primary: String, secondary: String) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                orders: [
                    ParityOrder(
                        id: "a",
                        items: [ParityOrder.Item(name: "Tea", quantity: 2, unitPrice: 300)],
                        itemCost: 600,
                        domesticShipping: 60,
                        chargedAmount: 1_000,
                        notes: primary,
                        photos: [Data([1]), Data([2])],
                        feeEntries: [ParityFeeEntry(name: "Fee", value: "0.05")]
                    ),
                    ParityOrder(
                        id: "b",
                        items: [ParityOrder.Item(name: "Cup", quantity: 1, unitPrice: 1_100)],
                        itemCost: 1_100,
                        internationalShipping: "80.5",
                        chargedAmount: 2_000,
                        notes: secondary,
                        photos: [Data([3])],
                        feeEntries: [ParityFeeEntry(name: "Fee", value: "0.03")]
                    ),
                ],
                merge: Merge()
            )
        )
    }

    /// 依設定合併兩筆訂單，來源改為已合併，結果以儲存時的編號接在最後
    ///
    /// - Parameters:
    ///   - merge: 合併的設定
    ///   - orders: 全部訂單
    /// - Returns: 合併結果與合併後的全部訂單
    /// - Throws: 找不到主副訂單時拋出 `ParityFixtureError.invalidInput`
    func applying(
        _ merge: Merge,
        to orders: [LedgerOrder]
    ) throws(ParityFixtureError) -> (result: LedgerOrder, orders: [LedgerOrder]) {
        guard let primary = orders.first(where: { $0.id == merge.primaryID }),
              let secondary = orders.first(where: { $0.id == merge.secondaryID }) else {
            throw .invalidInput(reason: "找不到要合併的訂單")
        }
        let result = primary
            .merged(with: secondary, now: merge.nowEpochMillis.date) {
                merge.cardlessPaymentMethods.contains($0)
            }
            .rebuilt(id: merge.resultID)
        let remaining = orders.map {
            [merge.primaryID, merge.secondaryID].contains($0.id)
                ? $0.rebuilt(status: .merged)
                : $0
        }
        return (result, remaining + [result])
    }
}
