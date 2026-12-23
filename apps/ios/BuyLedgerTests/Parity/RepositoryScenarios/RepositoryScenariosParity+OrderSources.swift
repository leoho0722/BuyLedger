//
//  RepositoryScenariosParity+OrderSources.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension RepositoryScenariosParity {

    /// 訂單來源的案例
    var orderSourceCases: [ParityCase<RepositoryScenario>] {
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

private extension RepositoryScenariosParity {

    /// 名稱不變時取代設定，不存在時新增，訂單不變
    var updatingOrderSource: RepositoryScenario {
        RepositoryScenario(
            dataset: orderSourceLedger,
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityDataset.OrderSource(
                        name: " Shop ",
                        fees: [fee("Packing", 15), fee("Tax", "0.1")],
                        acceptedPaymentMethods: [accepted("Card"), accepted("Cash")]
                    ),
                    onCollision: .refuse
                ),
                .updateOrderSource(
                    originalName: "Outlet",
                    edited: ParityDataset.OrderSource(name: "Outlet", fees: [fee("Tax", 0)]),
                    onCollision: .refuse
                ),
            ]
        )
    }

    /// 訂單一起改名；主檔沒有舊名稱時新增
    var renamingOrderSource: RepositoryScenario {
        RepositoryScenario(
            dataset: orderSourceLedger,
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityDataset.OrderSource(name: " Corner shop ", fees: [fee("Tax", 1)]),
                    onCollision: .refuse
                ),
                .updateOrderSource(
                    originalName: "Closed shop",
                    edited: ParityDataset.OrderSource(name: "Outlet"),
                    onCollision: .merge
                ),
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
                    edited: ParityDataset.OrderSource(name: "  "),
                    onCollision: .merge
                ),
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityDataset.OrderSource(name: "Market"),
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
                    edited: ParityDataset.OrderSource(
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
                    edited: ParityDataset.OrderSource(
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
                updatingShop(
                    accepting: [accepted("Cash", [fee("Tax", "0.1"), fee("Tax", "0.2")])]
                ),
                updatingShop(accepting: [accepted("Cash", [fee("Tax", -1)])]),
            ]
        )
    }

    /// 既有的訂單來源引用已不存在的費用項目時，合併的結果違反規則，兩邊都不寫入
    var mergingIntoInvalid: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orderSources: [
                    ParityDataset.OrderSource(name: "Shop"),
                    ParityDataset.OrderSource(name: "Market", fees: [fee("Lost fee", 1)]),
                ],
                orders: [ParityOrder(id: "A0001")]
            ),
            operations: [
                .updateOrderSource(
                    originalName: "Shop",
                    edited: ParityDataset.OrderSource(name: "Market"),
                    onCollision: .merge
                ),
            ]
        )
    }

    /// 兩個有費用的訂單來源、它們使用的主檔，以及使用它們的訂單
    var orderSourceLedger: ParityDataset {
        ParityDataset(
            paymentMethods: ["Cash", "Card", "Bank"].map { ParityDataset.PaymentMethod(name: $0) },
            orderSources: [
                ParityDataset.OrderSource(
                    name: "Shop",
                    fees: [fee("Tax", "0.05")],
                    acceptedPaymentMethods: [accepted("Cash")]
                ),
                ParityDataset.OrderSource(
                    name: "Market",
                    fees: [fee("Tax", "0.08")],
                    acceptedPaymentMethods: [
                        accepted("Card", [fee("Packing", 10)]),
                        accepted("Cash", [fee("Packing", 5)]),
                    ]
                ),
            ],
            feeItems: [
                ParityDataset.FeeItem(name: "Tax"),
                ParityDataset.FeeItem(name: "Card fee"),
                ParityDataset.FeeItem(name: "Platform fee"),
                ParityDataset.FeeItem(name: "Packing", calculation: .fixedAmount),
            ],
            orders: [
                ParityOrder(id: "A0001"),
                ParityOrder(id: "A0002", orderSource: "Market"),
                ParityOrder(id: "A0003", orderSource: "Closed shop"),
            ]
        )
    }

    /// 名稱不變的一次修改
    ///
    /// - Parameters:
    ///   - fees: 訂單來源的費用
    ///   - methods: 接受的付款方式
    /// - Returns: 修改 `Shop` 的操作
    func updatingShop(
        fees: [ParityDataset.FeeValue] = [],
        accepting methods: [ParityDataset.AcceptedPaymentMethod] = []
    ) -> RepositoryOperation {
        .updateOrderSource(
            originalName: "Shop",
            edited: ParityDataset.OrderSource(
                name: "Shop",
                fees: fees,
                acceptedPaymentMethods: methods
            ),
            onCollision: .refuse
        )
    }

    /// 一個費用項目值
    ///
    /// - Parameters:
    ///   - name: 費用項目名稱
    ///   - value: 值
    /// - Returns: 費用項目值
    func fee(_ name: String, _ value: CanonicalDecimal) -> ParityDataset.FeeValue {
        ParityDataset.FeeValue(feeItemName: name, value: value)
    }

    /// 一個接受的付款方式
    ///
    /// - Parameters:
    ///   - name: 付款方式名稱
    ///   - fees: 搭配時的費用
    /// - Returns: 接受的付款方式
    func accepted(
        _ name: String,
        _ fees: [ParityDataset.FeeValue] = []
    ) -> ParityDataset.AcceptedPaymentMethod {
        ParityDataset.AcceptedPaymentMethod(paymentMethodName: name, fees: fees)
    }
}
