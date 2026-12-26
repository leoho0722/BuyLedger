//
//  OrderSourceScenarios.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

/// 訂單來源的讀寫情境
struct OrderSourceScenarios {}

// MARK: - Computed Properties

extension OrderSourceScenarios {

    /// 依序寫進對照檔的訂單來源案例
    var cases: [ParityCase<RepositoryScenario>] {
        [
            ParityCase(name: "updating an order source in place", input: updatingOrderSource),
            ParityCase(name: "renaming an order source", input: renamingOrderSource),
            ParityCase(name: "refusing an order source name", input: refusingOrderSourceName),
            ParityCase(name: "merging order sources", input: mergingOrderSources),
            ParityCase(name: "merging order sources with crossed fees", input: mergingCrossedFees),
            ParityCase(name: "invalid order source fees", input: invalidOrderSourceFees),
            ParityCase(name: "invalid accepted payment methods", input: invalidAcceptedMethods),
            ParityCase(name: "merging into an invalid order source", input: mergingIntoInvalid),
        ]
    }
}

// MARK: - Private Method

private extension OrderSourceScenarios {

    /// 兩個有費用的訂單來源、它們使用的主檔，以及使用它們的訂單
    var orderSourceLedger: ParityDataset {
        ParityDataset(
            paymentMethods: ["Cash", "Card", "Bank"].map { ParityPaymentMethod(name: $0) },
            orderSources: [
                ParityOrderSource(
                    name: "Shop",
                    fees: [fee("Tax", "0.05")],
                    acceptedPaymentMethods: [accepted("Cash")]
                ),
                ParityOrderSource(
                    name: "Market",
                    fees: [fee("Tax", "0.08")],
                    acceptedPaymentMethods: [
                        accepted("Card", [fee("Packing", 10)]),
                        accepted("Cash", [fee("Packing", 5)]),
                    ]
                ),
            ],
            feeItems: [
                ParityFeeItem(name: "Tax"),
                ParityFeeItem(name: "Card fee"),
                ParityFeeItem(name: "Platform fee"),
                ParityFeeItem(name: "Packing", calculation: .fixedAmount),
            ],
            orders: [
                ParityOrder(id: "A0001"),
                ParityOrder(id: "A0002", orderSource: "Market"),
                ParityOrder(id: "A0003", orderSource: "Closed shop"),
            ]
        )
    }

    /// 名稱不變時取代設定，包含把接受的付款方式清空，訂單不變
    var updatingOrderSource: RepositoryScenario {
        RepositoryScenario(
            dataset: orderSourceLedger,
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityOrderSource(
                        name: " Shop ",
                        fees: [fee("Packing", 15), fee("Tax", "0.1")],
                        acceptedPaymentMethods: [accepted("Card"), accepted("Cash")]
                    ),
                    onCollision: .refuse
                ),
                .updateOrderSource(
                    originalName: "Market",
                    edited: ParityOrderSource(name: "Market", fees: [fee("Tax", 0)]),
                    onCollision: .refuse
                ),
            ]
        )
    }

    /// 訂單一起改名並保留照片，選擇合併而新名稱沒有被使用時也是改名
    var renamingOrderSource: RepositoryScenario {
        var dataset = orderSourceLedger
        dataset.orders[0].photos = [Data("photo A".utf8), Data("photo B".utf8)]
        dataset.orders[1].photos = [Data("photo C".utf8)]
        return RepositoryScenario(
            dataset: dataset,
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityOrderSource(name: " Corner shop ", fees: [fee("Tax", 1)]),
                    onCollision: .refuse
                ),
                .updateOrderSource(
                    originalName: "Market",
                    edited: ParityOrderSource(name: "Outlet"),
                    onCollision: .merge
                ),
                .fetchOrderPhotos(id: "A0001"),
                .fetchOrderPhotos(id: "A0002"),
            ]
        )
    }

    /// 名稱是空的，或新名稱已被使用而沒有選擇合併時不寫入
    var refusingOrderSourceName: RepositoryScenario {
        RepositoryScenario(
            dataset: orderSourceLedger,
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityOrderSource(name: "  "),
                    onCollision: .merge
                ),
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityOrderSource(name: "Market"),
                    onCollision: .refuse
                ),
            ]
        )
    }

    /// 併入既有的訂單來源：既有的費用優先，其餘加在後面，訂單一起改名
    var mergingOrderSources: RepositoryScenario {
        RepositoryScenario(
            dataset: orderSourceLedger,
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityOrderSource(
                        name: "Market",
                        fees: [fee("Tax", "0.2"), fee("Platform fee", "0.03")],
                        acceptedPaymentMethods: [
                            accepted("Cash", [fee("Card fee", "0.04"), fee("Packing", 20)]),
                            accepted("Bank", [fee("Packing", 25), fee("Card fee", "0.05")]),
                        ]
                    ),
                    onCollision: .merge
                ),
            ]
        )
    }

    /// 同一個費用項目一邊在訂單來源、另一邊在付款方式時，只留下既有的那一邊
    var mergingCrossedFees: RepositoryScenario {
        RepositoryScenario(
            dataset: orderSourceLedger,
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityOrderSource(
                        name: "Market",
                        fees: [fee("Packing", 3), fee("Platform fee", "0.03")],
                        acceptedPaymentMethods: [
                            accepted("Cash", [fee("Tax", "0.2"), fee("Card fee", "0.04")]),
                            accepted("Bank", [fee("Tax", "0.3")]),
                        ]
                    ),
                    onCollision: .merge
                ),
            ]
        )
    }

    /// 費用違反規則的每一種情況，回傳第一個違反的名稱
    var invalidOrderSourceFees: RepositoryScenario {
        RepositoryScenario(
            dataset: orderSourceLedger,
            operations: [
                updatingShop(fees: [fee("Unknown", 1), fee("Tax", 2)]),
                updatingShop(fees: [fee("Tax", "0.1"), fee("Packing", 1), fee("Tax", "0.1")]),
                updatingShop(fees: [fee("Packing", 1_000), fee("Tax", "1.00001")]),
                updatingShop(fees: [fee("Packing", -1)]),
                updatingShop(
                    fees: [fee("Packing", 1), fee("Tax", "0.1")],
                    accepting: [accepted("Cash"), accepted("Card", [fee("Tax", "0.2")])]
                ),
            ]
        )
    }

    /// 接受的付款方式違反規則的每一種情況，回傳第一個違反的名稱
    var invalidAcceptedMethods: RepositoryScenario {
        RepositoryScenario(
            dataset: orderSourceLedger,
            operations: [
                updatingShop(accepting: [accepted("Cash"), accepted("Unknown")]),
                updatingShop(accepting: [accepted("Cash"), accepted("Card"), accepted("Cash")]),
                updatingShop(accepting: [accepted("Cash", [fee("Unknown", 1)])]),
                updatingShop(accepting: [accepted("Cash", [fee("Tax", "0.1"), fee("Tax", "0.2")])]),
                updatingShop(accepting: [accepted("Cash", [fee("Tax", -1)])]),
            ]
        )
    }

    /// 既有的訂單來源引用已不存在的費用項目時，合併的結果違反規則，兩邊都不寫入
    var mergingIntoInvalid: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orderSources: [
                    ParityOrderSource(name: "Shop"),
                    ParityOrderSource(name: "Market", fees: [fee("Lost fee", 1)]),
                ],
                orders: [ParityOrder(id: "A0001")]
            ),
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityOrderSource(name: "Market"),
                    onCollision: .merge
                ),
            ]
        )
    }

    /// 一個費用項目值
    ///
    /// - Parameters:
    ///   - name: 費用項目名稱
    ///   - value: 值
    /// - Returns: 費用項目值
    func fee(_ name: String, _ value: CanonicalDecimal) -> ParityFeeValue {
        ParityFeeValue(feeItemName: name, value: value)
    }

    /// 一個接受的付款方式
    ///
    /// - Parameters:
    ///   - name: 付款方式名稱
    ///   - fees: 搭配時的費用
    /// - Returns: 接受的付款方式
    func accepted(_ name: String, _ fees: [ParityFeeValue] = []) -> ParityAcceptedPaymentMethod {
        ParityAcceptedPaymentMethod(paymentMethodName: name, fees: fees)
    }

    /// 名稱不變的一次修改
    ///
    /// - Parameters:
    ///   - fees: 訂單來源的費用
    ///   - methods: 接受的付款方式
    /// - Returns: 修改 `Shop` 的操作
    func updatingShop(
        fees: [ParityFeeValue] = [],
        accepting methods: [ParityAcceptedPaymentMethod] = []
    ) -> RepositoryOperation {
        .updateOrderSource(
            originalName: "Shop",
            edited: ParityOrderSource(name: "Shop", fees: fees, acceptedPaymentMethods: methods),
            onCollision: .refuse
        )
    }
}
