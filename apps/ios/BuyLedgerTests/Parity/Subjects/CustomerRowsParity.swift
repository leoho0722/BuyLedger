//
//  CustomerRowsParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

@testable import BuyLedger

/// 客戶名單的彙總列
struct CustomerRowsParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "customer-rows"
}

// MARK: - Nested Types

extension CustomerRowsParity {

    /// 案例輸入
    struct Input: Codable {

        /// 全部訂單
        var orders: [ParityOrder]
    }

    /// 案例結果
    struct Expected: Codable {

        /// 客戶列，依累計消費由高到低，消費相同時依名稱
        var rows: [Row]
    }

    /// 一位客戶的彙總
    struct Row: Codable {

        /// 姓名縮寫
        var initials: String

        /// 最近一筆訂單的日期
        var lastOrderDateEpochMillis: EpochMilliseconds

        /// 客戶姓名
        var name: String

        /// 計入營收的訂單筆數
        var orderCount: Int

        /// 客戶分級
        var tier: CustomerTier

        /// 累計消費
        var totalSpent: CanonicalDecimal
    }
}

// MARK: - ParitySubjectProtocol

extension CustomerRowsParity: ParitySubjectProtocol {

    /// 同分排序、保留沒有消費的客戶、合併訂單與姓名分組的案例
    var cases: [ParityCase<Input>] {
        [
            ParityCase(name: "no orders", input: Input(orders: [])),
            ParityCase(
                name: "customers with the same total follow the name",
                input: Input(orders: [
                    order("a", "Bob", charged: 500),
                    order("b", "Item 10", charged: 500),
                    order("c", "Amy", charged: 200),
                    order("d", "Item 2", charged: 500),
                    order("e", "Amy", charged: 300),
                    order("f", "Zoe", charged: "500.5"),
                ])
            ),
            ParityCase(
                name: "customer whose orders are all cancelled stays",
                input: Input(orders: [
                    order(
                        "a",
                        "Bob",
                        charged: 900,
                        day: "12",
                        status: .cancelled
                    ),
                    order(
                        "b",
                        "Bob",
                        charged: 100,
                        day: "11",
                        status: .cancelled
                    ),
                    order("c", "Amy", charged: 300),
                ])
            ),
            ParityCase(
                name: "last order date includes orders without revenue",
                input: Input(orders: [
                    order(
                        "a",
                        "Amy",
                        charged: 300,
                        day: "08"
                    ),
                    order(
                        "b",
                        "Amy",
                        charged: 900,
                        day: "15",
                        status: .quoting
                    ),
                ])
            ),
            ParityCase(
                name: "merged result replaces its sources",
                input: Input(orders: [
                    order(
                        "a",
                        "Amy",
                        charged: 1_000,
                        status: .merged
                    ),
                    order(
                        "b",
                        "Amy",
                        charged: 2_000,
                        status: .merged
                    ),
                    ParityOrder(id: "m", chargedAmount: 3_000, mergedSourceIDs: ["a", "b"]),
                    order("c", "Bob", charged: 3_100),
                ])
            ),
            ParityCase(
                name: "total uses the received amount after a cardless deduction",
                input: Input(orders: [
                    ParityOrder(
                        id: "a",
                        chargedAmount: 900,
                        cardlessDeductionAmount: 100,
                        cardlessSupplementAmount: "30.5"
                    ),
                ])
            ),
            ParityCase(
                name: "costs do not reduce the total spent",
                input: Input(orders: [
                    ParityOrder(
                        id: "a",
                        itemCost: 400,
                        domesticShipping: 60,
                        chargedAmount: 900
                    ),
                ])
            ),
            ParityCase(
                name: "customer names are not trimmed",
                input: Input(orders: [
                    order("a", "Amy", charged: 300),
                    order("b", " Amy ", charged: 200),
                    order("c", "   ", charged: 100),
                ])
            ),
            ParityCase(
                name: "first order decides the initials and the tier",
                input: Input(orders: [
                    ParityOrder(
                        id: "a",
                        customer: ParityOrder.Customer(initials: "A", tier: .vip),
                        chargedAmount: 100
                    ),
                    ParityOrder(
                        id: "b",
                        customer: ParityOrder.Customer(initials: "Z", tier: .new),
                        chargedAmount: 200
                    ),
                ])
            ),
        ]
    }

    /// 彙總客戶列
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 客戶列
    func evaluate(_ input: Input) -> Expected {
        let rows = CustomerRow.aggregate(orders: input.orders.map(\.ledgerOrder))
        return Expected(
            rows: rows.map {
                Row(
                    initials: $0.initials,
                    lastOrderDateEpochMillis: EpochMilliseconds($0.lastOrderDate),
                    name: $0.name,
                    orderCount: $0.orderCount,
                    tier: $0.tier,
                    totalSpent: CanonicalDecimal($0.totalSpent)
                )
            }
        )
    }
}

// MARK: - Private Method

private extension CustomerRowsParity {

    /// 建立一位客戶的訂單
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - customer: 客戶姓名
    ///   - charged: 收款金額
    ///   - day: 訂單日期在 2026 年 4 月的第幾天，兩位數字
    ///   - status: 訂單狀態
    /// - Returns: 訂單
    func order(
        _ id: String,
        _ customer: String,
        charged: CanonicalDecimal,
        day: String = "10",
        status: OrderStatus = .confirmed
    ) -> ParityOrder {
        ParityOrder(
            id: id,
            customer: ParityOrder.Customer(name: customer),
            status: status,
            dateEpochMillis: EpochMilliseconds(stringLiteral: "2026-04-\(day)T12:00:00.000+08:00"),
            chargedAmount: charged
        )
    }
}
