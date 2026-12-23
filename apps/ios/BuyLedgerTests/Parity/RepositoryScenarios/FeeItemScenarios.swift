//
//  FeeItemScenarios.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

/// 費用項目的讀寫情境
struct FeeItemScenarios {}

// MARK: - Computed Properties

extension FeeItemScenarios {

    /// 依序寫進對照檔的費用項目案例
    var cases: [ParityCase<RepositoryScenario>] {
        [
            ParityCase(name: "adding fee items", input: addingFeeItems),
            ParityCase(name: "adding invalid fee items", input: addingInvalidFeeItems),
            ParityCase(name: "removing a fee item", input: removingFeeItem),
            ParityCase(name: "updating a fee item in place", input: updatingFeeItem),
            ParityCase(name: "changing a used calculation", input: changingUsedCalculation),
            ParityCase(name: "renaming a fee item", input: renamingFeeItem),
            ParityCase(name: "renaming a fee item to a used name", input: refusingFeeItemName),
            ParityCase(name: "merging fee items keeping the existing", input: mergingKeeping),
            ParityCase(name: "merging fee items using the edited", input: mergingUsingEdited),
            ParityCase(name: "merging different calculations", input: mergingCalculations),
            ParityCase(name: "updating a missing fee item", input: updatingMissingFeeItem),
            ParityCase(
                name: "updating a missing fee item into one with another calculation",
                input: updatingMissingIntoAnotherCalculation
            ),
        ]
    }
}

// MARK: - Private Method

private extension FeeItemScenarios {

    /// 只有一筆舊名稱、新舊名稱都有且算法相同或不同，以及沒有這些費用的訂單
    var feeItemOrders: [ParityOrder] {
        [
            ParityOrder(
                id: "A0001",
                chargedAmount: 1_000,
                photos: [Data("photo A".utf8)],
                feeEntries: [
                    ParityFeeEntry(name: "Platform fee", value: "0.055", origin: .orderSource),
                    ParityFeeEntry(name: "Tax", value: "0.1"),
                ]
            ),
            ParityOrder(
                id: "A0002",
                chargedAmount: 1_000,
                feeEntries: [
                    ParityFeeEntry(name: "Platform fee", value: "0.055", origin: .orderSource),
                    ParityFeeEntry(name: "Service fee", value: "0.01"),
                    ParityFeeEntry(name: "Card fee", value: "0.02", origin: .paymentMethod),
                ]
            ),
            ParityOrder(
                id: "A0003",
                chargedAmount: 1_000,
                feeEntries: [
                    ParityFeeEntry(name: "Service fee", calculation: .fixedAmount, value: 25),
                    ParityFeeEntry(name: "Card fee", rounding: .roundUp, value: "0.0155"),
                    ParityFeeEntry(name: "Platform fee", value: "0.055", origin: .orderSource),
                ]
            ),
            ParityOrder(id: "A0004", chargedAmount: 1_000),
        ]
    }

    /// 兩個被訂單來源使用、三個沒有使用的費用項目，以及帶有費用的訂單
    var feeItemLedger: ParityDataset {
        ParityDataset(
            paymentMethods: [ParityPaymentMethod(name: "Card")],
            orderSources: [
                ParityOrderSource(
                    name: "Shop 10",
                    fees: [ParityFeeValue(feeItemName: "Card fee", value: "0.03")]
                ),
                ParityOrderSource(
                    name: "Shop 2",
                    fees: [ParityFeeValue(feeItemName: "Platform fee", value: "0.055")],
                    acceptedPaymentMethods: [
                        ParityAcceptedPaymentMethod(
                            paymentMethodName: "Card",
                            fees: [ParityFeeValue(feeItemName: "Card fee", value: "0.015")]
                        ),
                    ]
                ),
            ],
            feeItems: [
                ParityFeeItem(name: "Platform fee"),
                ParityFeeItem(name: "Card fee", defaultValue: "0.02"),
                ParityFeeItem(name: "Tax", defaultValue: "0.1"),
                ParityFeeItem(name: "Packing", calculation: .fixedAmount, defaultValue: 10),
                ParityFeeItem(name: "Gift wrap", calculation: .fixedAmount, defaultValue: 30),
            ],
            orders: feeItemOrders
        )
    }

    /// 名稱去掉前後空白，比例可以是 0 與 1，名稱重複時不寫入
    var addingFeeItems: RepositoryScenario {
        RepositoryScenario(
            operations: [
                .addFeeItem(feeItem: ParityFeeItem(name: " Tax ", defaultValue: 1)),
                .addFeeItem(
                    feeItem: ParityFeeItem(
                        name: "Packing",
                        calculation: .fixedAmount,
                        rateBase: .foreignCardPayment,
                        rounding: .roundDown,
                        defaultValue: 1_500,
                        appliesToNewOrders: false
                    )
                ),
                .addFeeItem(feeItem: ParityFeeItem(name: "Tax", defaultValue: "0.5")),
                .addFeeItem(feeItem: ParityFeeItem(name: "Free", defaultValue: 0)),
            ]
        )
    }

    /// 名稱是空的、比例超出範圍，或固定金額是負數
    var addingInvalidFeeItems: RepositoryScenario {
        RepositoryScenario(
            operations: [
                .addFeeItem(feeItem: ParityFeeItem(name: "  ", defaultValue: 2)),
                .addFeeItem(feeItem: ParityFeeItem(name: "Tax", defaultValue: "1.00001")),
                .addFeeItem(feeItem: ParityFeeItem(name: "Tax", defaultValue: "-0.00001")),
                .addFeeItem(
                    feeItem: ParityFeeItem(
                        name: "Packing",
                        calculation: .fixedAmount,
                        defaultValue: -1
                    )
                ),
            ]
        )
    }

    /// 訂單來源與它接受的付款方式都移除，訂單保留
    var removingFeeItem: RepositoryScenario {
        RepositoryScenario(
            dataset: feeItemLedger,
            operations: [
                .removeFeeItem(name: "Card fee"),
                .removeFeeItem(name: "Platform fee"),
                .removeFeeItem(name: "Unknown"),
            ]
        )
    }

    /// 名稱不變時更新設定，訂單與訂單來源不變；沒有訂單來源使用時可以改計算方式
    var updatingFeeItem: RepositoryScenario {
        RepositoryScenario(
            dataset: feeItemLedger,
            operations: [
                .updateFeeItem(
                    originalName: "Platform fee",
                    edited: ParityFeeItem(
                        name: " Platform fee ",
                        rateBase: .foreignCardPayment,
                        rounding: .roundUp,
                        defaultValue: "0.08",
                        appliesToNewOrders: false
                    ),
                    onCollision: .refuse
                ),
                .updateFeeItem(
                    originalName: "Tax",
                    edited: ParityFeeItem(name: "Tax", calculation: .fixedAmount, defaultValue: 25),
                    onCollision: .refuse
                ),
                .updateFeeItem(
                    originalName: "Tax",
                    edited: ParityFeeItem(name: "Tax", defaultValue: "1.5"),
                    onCollision: .refuse
                ),
            ]
        )
    }

    /// 訂單來源使用時不能改計算方式，列出每個訂單來源，改名或合併時也一樣
    var changingUsedCalculation: RepositoryScenario {
        RepositoryScenario(
            dataset: feeItemLedger,
            operations: [
                .updateFeeItem(
                    originalName: "Card fee",
                    edited: fixedFee(named: "Card fee"),
                    onCollision: .refuse
                ),
                .updateFeeItem(
                    originalName: "Card fee",
                    edited: fixedFee(named: "Swipe fee"),
                    onCollision: .refuse
                ),
                .updateFeeItem(
                    originalName: "Card fee",
                    edited: fixedFee(named: "Packing"),
                    onCollision: .refuse
                ),
            ]
        )
    }

    /// 訂單來源與訂單一起改名並保留數值；訂單已有新名稱的費用時合併成一筆
    var renamingFeeItem: RepositoryScenario {
        RepositoryScenario(
            dataset: feeItemLedger,
            operations: [
                .updateFeeItem(
                    originalName: "Platform fee",
                    edited: ParityFeeItem(name: " Service fee ", defaultValue: "0.09"),
                    onCollision: .refuse
                ),
                .fetchOrderPhotos(id: "A0001"),
                .updateFeeItem(
                    originalName: "Card fee",
                    edited: ParityFeeItem(name: "Swipe fee"),
                    onCollision: .mergeUsingEdited
                ),
            ]
        )
    }

    /// 新名稱已被使用而沒有選擇合併時不寫入
    var refusingFeeItemName: RepositoryScenario {
        RepositoryScenario(
            dataset: feeItemLedger,
            operations: [
                .updateFeeItem(
                    originalName: "Platform fee",
                    edited: ParityFeeItem(name: "Card fee"),
                    onCollision: .refuse
                ),
            ]
        )
    }

    /// 併入既有的費用項目，保留既有的設定
    var mergingKeeping: RepositoryScenario {
        RepositoryScenario(
            dataset: feeItemLedger,
            operations: [
                .updateFeeItem(
                    originalName: "Platform fee",
                    edited: ParityFeeItem(
                        name: "Card fee",
                        rounding: .roundUp,
                        defaultValue: "0.09",
                        appliesToNewOrders: false
                    ),
                    onCollision: .mergeKeepingExisting
                ),
            ]
        )
    }

    /// 併入既有的費用項目，改用編輯後的設定
    var mergingUsingEdited: RepositoryScenario {
        RepositoryScenario(
            dataset: feeItemLedger,
            operations: [
                .updateFeeItem(
                    originalName: "Card fee",
                    edited: ParityFeeItem(
                        name: "Platform fee",
                        rounding: .roundUp,
                        defaultValue: "0.09",
                        appliesToNewOrders: false
                    ),
                    onCollision: .mergeUsingEdited
                ),
            ]
        )
    }

    /// 計算方式不同的兩個費用項目：任何一個有訂單來源使用時不能合併，都沒有時可以
    var mergingCalculations: RepositoryScenario {
        RepositoryScenario(
            dataset: feeItemLedger,
            operations: [
                .updateFeeItem(
                    originalName: "Card fee",
                    edited: ParityFeeItem(name: "Packing"),
                    onCollision: .mergeKeepingExisting
                ),
                .updateFeeItem(
                    originalName: "Packing",
                    edited: fixedFee(named: "Card fee"),
                    onCollision: .mergeUsingEdited
                ),
                .updateFeeItem(
                    originalName: "Tax",
                    edited: ParityFeeItem(name: "Packing"),
                    onCollision: .mergeUsingEdited
                ),
                .updateFeeItem(
                    originalName: "Tax",
                    edited: ParityFeeItem(name: "Gift wrap", defaultValue: "0.07"),
                    onCollision: .mergeUsingEdited
                ),
            ]
        )
    }

    /// 主檔沒有舊名稱時新增或合併，訂單照樣改名
    var updatingMissingFeeItem: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                feeItems: [ParityFeeItem(name: "Tax")],
                orders: [
                    ParityOrder(
                        id: "A0001",
                        chargedAmount: 1_000,
                        feeEntries: [
                            ParityFeeEntry(name: "Old fee", value: "0.05"),
                            ParityFeeEntry(name: "Lost fee", value: "0.01"),
                        ]
                    ),
                ]
            ),
            operations: [
                .updateFeeItem(
                    originalName: "Old fee",
                    edited: ParityFeeItem(name: "Fresh fee"),
                    onCollision: .refuse
                ),
                .updateFeeItem(
                    originalName: "Lost fee",
                    edited: ParityFeeItem(name: "Tax", defaultValue: "0.2"),
                    onCollision: .mergeUsingEdited
                ),
                .updateFeeItem(
                    originalName: "Extra fee",
                    edited: ParityFeeItem(name: "Extra fee"),
                    onCollision: .refuse
                ),
            ]
        )
    }

    /// 主檔沒有舊名稱，新名稱那筆的算法不同且有訂單來源使用時不能合併
    var updatingMissingIntoAnotherCalculation: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orderSources: [
                    ParityOrderSource(
                        name: "Shop",
                        fees: [ParityFeeValue(feeItemName: "Packing", value: 10)]
                    ),
                ],
                feeItems: [fixedFee(named: "Packing")]
            ),
            operations: [
                .updateFeeItem(
                    originalName: "Lost fee",
                    edited: ParityFeeItem(name: "Packing"),
                    onCollision: .mergeUsingEdited
                ),
            ]
        )
    }

    /// 改成固定金額的費用項目
    ///
    /// - Parameter name: 名稱
    /// - Returns: 費用項目
    func fixedFee(named name: String) -> ParityFeeItem {
        ParityFeeItem(name: name, calculation: .fixedAmount, defaultValue: 15)
    }
}
