//
//  RepositoryScenariosParity+Names.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension RepositoryScenariosParity {

    /// 讀取主檔，以及只處理名稱的主檔操作
    var nameCases: [ParityCase<RepositoryScenario>] {
        [
            ParityCase(name: "reading the catalog", input: readingCatalog),
            ParityCase(name: "adding names", input: addingNames),
            ParityCase(name: "adding payment methods", input: addingPaymentMethods),
            ParityCase(name: "removing names used by orders", input: removingUsedNames),
            ParityCase(name: "renaming a category", input: renamingCategory),
            ParityCase(name: "renaming a category to a used name", input: mergingCategories),
            ParityCase(name: "renaming a missing category", input: renamingMissingCategory),
            ParityCase(name: "renaming a category without a new name", input: renamingToNoName),
            ParityCase(name: "renaming a reconciliation status", input: renamingStatus),
        ]
    }
}

// MARK: - Private Method

private extension RepositoryScenariosParity {

    /// 每一種主檔都依名稱的自然排序，數字依大小、不分大小寫
    var readingCatalog: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                categories: ["Item 10", "banana", "Item 2", "Apple"],
                paymentMethods: [
                    ParityDataset.PaymentMethod(name: "Card 10", isCardless: true),
                    ParityDataset.PaymentMethod(name: "bank", isBankTransfer: true),
                    ParityDataset.PaymentMethod(name: "Card 9"),
                ],
                orderSources: [
                    ParityDataset.OrderSource(name: "Shop 10"),
                    ParityDataset.OrderSource(
                        name: "Shop 2",
                        fees: [
                            ParityDataset.FeeValue(feeItemName: "Fee 10", value: "0.05"),
                            ParityDataset.FeeValue(feeItemName: "Fee 2", value: 30),
                        ],
                        acceptedPaymentMethods: [
                            ParityDataset.AcceptedPaymentMethod(
                                paymentMethodName: "Card 9",
                                fees: [ParityDataset.FeeValue(feeItemName: "Fee 3", value: "0.01")]
                            ),
                            ParityDataset.AcceptedPaymentMethod(paymentMethodName: "bank"),
                        ]
                    ),
                    ParityDataset.OrderSource(name: "market"),
                ],
                reconciliationStatuses: ["Step 11", "Step 2", "open"],
                feeItems: [
                    ParityDataset.FeeItem(name: "Fee 10"),
                    ParityDataset.FeeItem(
                        name: "Fee 2",
                        calculation: .fixedAmount,
                        rounding: .unrounded,
                        defaultValue: "12.5",
                        appliesToNewOrders: false
                    ),
                    ParityDataset.FeeItem(
                        name: "Fee 3",
                        rateBase: .foreignCardPayment,
                        rounding: .roundUp,
                        defaultValue: "0.015"
                    ),
                ]
            ),
            operations: [.fetchCatalog]
        )
    }

    /// 名稱去掉前後空白；空的名稱與已存在的名稱不寫入，既有的訂單來源保留設定
    var addingNames: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                categories: ["Cups"],
                orderSources: [
                    ParityDataset.OrderSource(
                        name: "Shop",
                        fees: [ParityDataset.FeeValue(feeItemName: "Tax", value: "0.05")]
                    ),
                ],
                feeItems: [ParityDataset.FeeItem(name: "Tax")]
            ),
            operations: [
                .addItem(kind: .category, name: " Tea ", flags: .none),
                .addItem(kind: .category, name: "  ", flags: .none),
                .addItem(kind: .category, name: "Tea", flags: .none),
                .addItem(kind: .orderSource, name: " Market ", flags: .none),
                .addItem(kind: .orderSource, name: "Shop ", flags: .none),
                .addItem(kind: .reconciliationStatus, name: "Open", flags: .none),
                .addItem(kind: .reconciliationStatus, name: "", flags: .none),
            ]
        )
    }

    /// 付款方式已存在時改用新的分類，訂單不變
    var addingPaymentMethods: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                paymentMethods: [ParityDataset.PaymentMethod(name: "Cash", isCardless: true)],
                orders: [
                    ParityOrder(id: "A0001", chargedAmount: 500, cardlessDeductionAmount: 20),
                ]
            ),
            operations: [
                .addItem(kind: .paymentMethod, name: " Pay later ", flags: cardless),
                .addItem(kind: .paymentMethod, name: " Cash", flags: bankTransfer),
                .addItem(kind: .paymentMethod, name: " ", flags: cardless),
            ]
        )
    }

    /// 訂單保留已刪除的名稱；付款方式同時從訂單來源移除
    var removingUsedNames: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                categories: ["Tea", "Cups"],
                paymentMethods: [
                    ParityDataset.PaymentMethod(name: "Cash"),
                    ParityDataset.PaymentMethod(name: "Card"),
                ],
                orderSources: [
                    ParityDataset.OrderSource(name: "Shop"),
                    ParityDataset.OrderSource(
                        name: "Market",
                        fees: [ParityDataset.FeeValue(feeItemName: "Tax", value: "0.05")],
                        acceptedPaymentMethods: [
                            ParityDataset.AcceptedPaymentMethod(
                                paymentMethodName: "Cash",
                                fees: [ParityDataset.FeeValue(feeItemName: "Packing", value: 10)]
                            ),
                            ParityDataset.AcceptedPaymentMethod(paymentMethodName: "Card"),
                        ]
                    ),
                ],
                reconciliationStatuses: ["Open", "Done"],
                feeItems: [
                    ParityDataset.FeeItem(name: "Tax"),
                    ParityDataset.FeeItem(name: "Packing", calculation: .fixedAmount),
                ],
                orders: [
                    ParityOrder(
                        id: "A0001",
                        categories: ["Tea", "Cups"],
                        reconciliationStatus: "Open"
                    ),
                ]
            ),
            operations: [
                .removeItem(kind: .category, name: "Tea"),
                .removeItem(kind: .orderSource, name: "Shop"),
                .removeItem(kind: .paymentMethod, name: "Cash"),
                .removeItem(kind: .reconciliationStatus, name: "Open"),
                .removeItem(kind: .category, name: "Unknown"),
                .removeItem(kind: .category, name: "Cups "),
            ]
        )
    }

    /// 訂單使用去掉前後空白的新名稱，順序不變
    var renamingCategory: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                categories: ["Tea", "Cups"],
                orders: [
                    ParityOrder(id: "A0001", categories: ["Cups", "Tea"]),
                    ParityOrder(id: "A0002", categories: ["Cups"]),
                    ParityOrder(id: "A0003", categories: ["Tea pot"]),
                ]
            ),
            operations: [.renameItem(kind: .category, oldName: "Tea", newName: " Green tea ")]
        )
    }

    /// 新名稱已存在時只留下一個，兩個名稱都有的訂單會出現兩次
    var mergingCategories: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                categories: ["Tea", "Cups"],
                orders: [ParityOrder(id: "A0001", categories: ["Tea", "Cups"])]
            ),
            operations: [.renameItem(kind: .category, oldName: "Tea", newName: "Cups")]
        )
    }

    /// 舊名稱不在主檔時新增新名稱，訂單照樣改名
    var renamingMissingCategory: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                categories: ["Cups"],
                orders: [ParityOrder(id: "A0001", categories: ["Tea"])]
            ),
            operations: [.renameItem(kind: .category, oldName: "Tea", newName: "Snacks")]
        )
    }

    /// 新名稱是空的或沒有改變時不寫入
    var renamingToNoName: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                categories: ["Tea"],
                orders: [ParityOrder(id: "A0001", categories: ["Tea"])]
            ),
            operations: [
                .renameItem(kind: .category, oldName: "Tea", newName: "  "),
                .renameItem(kind: .category, oldName: "Tea", newName: " Tea"),
                .renameItem(kind: .category, oldName: "Unknown", newName: "Unknown"),
            ]
        )
    }

    /// 對帳狀態改名，再改成已存在的名稱
    var renamingStatus: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                reconciliationStatuses: ["Open", "Done"],
                orders: [
                    ParityOrder(id: "A0001", reconciliationStatus: "Open"),
                    ParityOrder(id: "A0002", reconciliationStatus: "Done"),
                    ParityOrder(id: "A0003"),
                ]
            ),
            operations: [
                .renameItem(kind: .reconciliationStatus, oldName: "Open", newName: " Waiting "),
                .renameItem(kind: .reconciliationStatus, oldName: "Waiting", newName: "Done"),
            ]
        )
    }

    /// 無卡付款
    var cardless: PaymentMethodFlags {
        PaymentMethodFlags(isCardless: true, isBankTransfer: false)
    }

    /// 銀行匯款
    var bankTransfer: PaymentMethodFlags {
        PaymentMethodFlags(isCardless: false, isBankTransfer: true)
    }
}
