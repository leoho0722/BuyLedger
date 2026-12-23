//
//  RepositoryScenariosParity+PaymentMethods.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

// MARK: - Computed Properties

extension RepositoryScenariosParity {

    /// 付款方式的修改，以及訂單來源接受的付款方式
    var paymentMethodCases: [ParityCase<RepositoryScenario>] {
        [
            ParityCase(name: "counting orders of a payment method", input: countingOrders),
            ParityCase(name: "renaming a payment method", input: renamingPaymentMethod),
            ParityCase(name: "merging payment methods", input: mergingPaymentMethods),
            ParityCase(name: "changing the flags of a payment method", input: changingFlags),
            ParityCase(name: "editing a payment method without a name", input: editingToNoName),
            ParityCase(name: "editing a missing payment method", input: editingMissingMethod),
            ParityCase(name: "accepting a payment method", input: acceptingPaymentMethod),
            ParityCase(name: "accepting without a name", input: acceptingWithoutName),
        ]
    }
}

// MARK: - Private Method

private extension RepositoryScenariosParity {

    /// 計算筆數，主檔沒有的名稱也依訂單計算
    var countingOrders: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                paymentMethods: [
                    ParityDataset.PaymentMethod(name: "Cash"),
                    ParityDataset.PaymentMethod(name: "Bank"),
                ],
                orders: [
                    ParityOrder(id: "A0001"),
                    ParityOrder(id: "A0002"),
                    ParityOrder(id: "A0003", paymentMethod: "Card"),
                ]
            ),
            operations: [
                .countOrders(paymentMethod: "Cash"),
                .countOrders(paymentMethod: "Card"),
                .countOrders(paymentMethod: "Bank"),
            ]
        )
    }

    /// 改名並改成一般付款：訂單清掉無卡金額與對帳狀態、保留照片，訂單來源一起改名
    var renamingPaymentMethod: RepositoryScenario {
        RepositoryScenario(
            dataset: paymentMethodLedger,
            operations: [
                .applyPaymentMethodEdit(
                    originalName: "Pay later",
                    newName: " Card ",
                    flags: .none
                ),
                .fetchOrderPhotos(id: "A0001"),
            ]
        )
    }

    /// 改成已存在的名稱：訂單來源保留既有的那一個
    var mergingPaymentMethods: RepositoryScenario {
        RepositoryScenario(
            dataset: paymentMethodLedger,
            operations: [
                .applyPaymentMethodEdit(
                    originalName: "Pay later",
                    newName: "Cash",
                    flags: PaymentMethodFlags(isCardless: true, isBankTransfer: true)
                ),
            ]
        )
    }

    /// 名稱不變，只改分類；訂單的無卡金額限制在 0 到收款金額之間
    var changingFlags: RepositoryScenario {
        RepositoryScenario(
            dataset: paymentMethodLedger,
            operations: [
                .applyPaymentMethodEdit(
                    originalName: "Cash",
                    newName: "Cash",
                    flags: PaymentMethodFlags(isCardless: true, isBankTransfer: false)
                ),
                .applyPaymentMethodEdit(
                    originalName: "Pay later",
                    newName: "Pay later",
                    flags: PaymentMethodFlags(isCardless: false, isBankTransfer: true)
                ),
            ]
        )
    }

    /// 新名稱是空的時不寫入
    var editingToNoName: RepositoryScenario {
        RepositoryScenario(
            dataset: paymentMethodLedger,
            operations: [
                .applyPaymentMethodEdit(originalName: "Cash", newName: "  ", flags: .none),
            ]
        )
    }

    /// 主檔沒有舊名稱時新增新名稱，訂單與訂單來源照樣改名
    var editingMissingMethod: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orderSources: [
                    ParityDataset.OrderSource(
                        name: "Shop",
                        acceptedPaymentMethods: [
                            ParityDataset.AcceptedPaymentMethod(paymentMethodName: "Cash"),
                        ]
                    ),
                ],
                orders: [ParityOrder(id: "A0001")]
            ),
            operations: [
                .applyPaymentMethodEdit(
                    originalName: "Cash",
                    newName: "Bank",
                    flags: PaymentMethodFlags(isCardless: false, isBankTransfer: true)
                ),
            ]
        )
    }

    /// 既有的付款方式保留分類，已接受的不重複加入，訂單來源不存在時先新增
    var acceptingPaymentMethod: RepositoryScenario {
        RepositoryScenario(
            dataset: paymentMethodLedger,
            operations: [
                .addAcceptedPaymentMethod(
                    orderSourceName: "Shop",
                    name: " Bank ",
                    flags: PaymentMethodFlags(isCardless: false, isBankTransfer: true)
                ),
                .addAcceptedPaymentMethod(orderSourceName: "Market", name: "Cash", flags: .none),
                .addAcceptedPaymentMethod(
                    orderSourceName: " Market ",
                    name: "Pay later",
                    flags: .none
                ),
                .addAcceptedPaymentMethod(orderSourceName: "Shop", name: "Cash", flags: .none),
            ]
        )
    }

    /// 訂單來源的名稱是空的時仍新增付款方式；付款方式的名稱是空的時都不寫入
    var acceptingWithoutName: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(orderSources: [ParityDataset.OrderSource(name: "Shop")]),
            operations: [
                .addAcceptedPaymentMethod(orderSourceName: " ", name: "Cash", flags: .none),
                .addAcceptedPaymentMethod(orderSourceName: "Shop", name: " ", flags: .none),
                .addAcceptedPaymentMethod(orderSourceName: "Market", name: "", flags: .none),
            ]
        )
    }

    /// 兩個付款方式、接受它們的訂單來源，以及使用它們的訂單
    var paymentMethodLedger: ParityDataset {
        ParityDataset(
            paymentMethods: [
                ParityDataset.PaymentMethod(name: "Pay later", isCardless: true),
                ParityDataset.PaymentMethod(name: "Cash"),
            ],
            orderSources: [
                ParityDataset.OrderSource(
                    name: "Shop",
                    acceptedPaymentMethods: [
                        ParityDataset.AcceptedPaymentMethod(
                            paymentMethodName: "Pay later",
                            fees: [ParityDataset.FeeValue(feeItemName: "Card fee", value: "0.015")]
                        ),
                        ParityDataset.AcceptedPaymentMethod(
                            paymentMethodName: "Cash",
                            fees: [ParityDataset.FeeValue(feeItemName: "Packing", value: 10)]
                        ),
                    ]
                ),
                ParityDataset.OrderSource(
                    name: "Outlet",
                    acceptedPaymentMethods: [
                        ParityDataset.AcceptedPaymentMethod(
                            paymentMethodName: "Pay later",
                            fees: [ParityDataset.FeeValue(feeItemName: "Card fee", value: "0.02")]
                        ),
                    ]
                ),
            ],
            feeItems: [
                ParityDataset.FeeItem(name: "Card fee"),
                ParityDataset.FeeItem(name: "Packing", calculation: .fixedAmount),
            ],
            orders: [
                ParityOrder(
                    id: "A0002",
                    chargedAmount: 1_000,
                    cardlessDeductionAmount: "1500.5",
                    cardlessSupplementAmount: -20,
                    reconciliationStatus: " Open "
                ),
                ParityOrder(
                    id: "A0001",
                    chargedAmount: 800,
                    cardlessDeductionAmount: 100,
                    cardlessSupplementAmount: 30,
                    paymentMethod: "Pay later",
                    reconciliationStatus: " Done ",
                    photos: [Data("photo A".utf8)]
                ),
                ParityOrder(id: "A0003", paymentMethod: "Bank", reconciliationStatus: "Done"),
            ]
        )
    }
}
