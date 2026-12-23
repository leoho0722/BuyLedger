//
//  RepositoryScenariosParity+Orders.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

// MARK: - Computed Properties

extension RepositoryScenariosParity {

    /// 訂單讀寫的案例
    var orderCases: [ParityCase<RepositoryScenario>] {
        [
            ParityCase(name: "orders sharing a date", input: ordersSharingDate),
            ParityCase(name: "creating an order", input: creatingOrder),
            ParityCase(name: "saving an order keeps its photos", input: savingOrder),
            ParityCase(name: "saving a missing order", input: savingMissingOrder),
            ParityCase(name: "saving several orders", input: savingSeveralOrders),
            ParityCase(name: "replacing the photos of an order", input: replacingPhotos),
            ParityCase(name: "removing an order", input: removingOrder),
            ParityCase(name: "merging orders", input: mergingOrders),
            ParityCase(name: "merging into a used id", input: mergingIntoUsedID),
            ParityCase(name: "merging with the new id as a source", input: mergingNewIDAsSource),
        ]
    }
}

// MARK: - Private Method

private extension RepositoryScenariosParity {

    /// 日期相同的訂單依編號的位元組排序，和寫入的順序無關
    var ordersSharingDate: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orders: [
                    ParityOrder(id: "A0003"),
                    ParityOrder(id: "A0001"),
                    ParityOrder(id: "b1"),
                    ParityOrder(id: "A2"),
                    ParityOrder(id: "A10"),
                    ParityOrder(id: "older", dateEpochMillis: "2026-04-15T11:59:59.999+08:00"),
                    ParityOrder(id: "newer", dateEpochMillis: "2026-04-15T12:00:00.001+08:00"),
                    ParityOrder(id: "A0002"),
                ]
            ),
            operations: [.fetchOrders]
        )
    }

    /// 新增訂單，再以相同的編號新增另一筆
    var creatingOrder: RepositoryScenario {
        RepositoryScenario(
            operations: [
                .createOrder(order: detailedOrder),
                .fetchOrderPhotos(id: "A0001"),
                .createOrder(
                    order: ParityOrder(
                        id: "A0001",
                        chargedAmount: 1,
                        photos: photos("photo C")
                    )
                ),
                .fetchOrderPhotos(id: "A0001"),
                .fetchOrders,
            ]
        )
    }

    /// 更新每個欄位，照片維持原樣
    var savingOrder: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orders: [detailedOrder, ParityOrder(id: "A0002", photos: photos("photo A"))]
            ),
            operations: [
                .saveOrder(order: replacementOrder),
                .fetchOrderPhotos(id: "A0001"),
                .saveOrder(order: ParityOrder(id: "A0002", photos: photos("photo C"))),
                .fetchOrderPhotos(id: "A0002"),
            ]
        )
    }

    /// 編號不存在時連同照片新增
    var savingMissingOrder: RepositoryScenario {
        RepositoryScenario(
            operations: [
                .saveOrder(order: ParityOrder(id: "A0009", photos: photos("photo A"))),
                .fetchOrderPhotos(id: "A0009"),
            ]
        )
    }

    /// 同一批有已存在與新的訂單，以及空的一批
    var savingSeveralOrders: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orders: [detailedOrder, ParityOrder(id: "A0002", notes: "untouched")]
            ),
            operations: [
                .saveOrders(
                    orders: [
                        ParityOrder(id: "A0003", photos: photos("photo C", "photo A")),
                        replacementOrder,
                    ]
                ),
                .saveOrders(orders: []),
                .fetchOrderPhotos(id: "A0001"),
                .fetchOrderPhotos(id: "A0003"),
                .fetchOrders,
            ]
        )
    }

    /// 沿用、新增、重複與清空照片，以及編號不存在時新增
    var replacingPhotos: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orders: [
                    ParityOrder(id: "A0001", photos: photos("photo A", "photo B")),
                    ParityOrder(id: "A0002", photos: photos("photo A")),
                ]
            ),
            operations: [
                .saveOrderPersistingPhotos(
                    order: ParityOrder(
                        id: "A0001",
                        notes: "three photos",
                        photos: photos("photo B", "photo C", "photo B")
                    )
                ),
                .fetchOrderPhotos(id: "A0001"),
                .saveOrderPersistingPhotos(order: ParityOrder(id: "A0002")),
                .fetchOrderPhotos(id: "A0002"),
                .saveOrderPersistingPhotos(
                    order: ParityOrder(id: "A0003", photos: photos("photo A"))
                ),
                .fetchOrderPhotos(id: "A0003"),
            ]
        )
    }

    /// 刪除和其他訂單共用照片的訂單，再刪除不存在的訂單
    var removingOrder: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orders: [detailedOrder, ParityOrder(id: "A0002", photos: photos("photo A"))]
            ),
            operations: [
                .removeOrder(id: "A0001"),
                .fetchOrderPhotos(id: "A0001"),
                .fetchOrderPhotos(id: "A0002"),
                .removeOrder(id: "A0001"),
                .fetchOrders,
            ]
        )
    }

    /// 新增合併後的訂單，存在的來源改為已合併，其餘欄位不變
    var mergingOrders: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(orders: [detailedOrder, ParityOrder(id: "A0002"), otherOrder]),
            operations: [
                .mergeOrders(
                    newOrder: ParityOrder(
                        id: "M0001",
                        chargedAmount: 5_000,
                        photos: photos("photo A", "photo B"),
                        mergedSourceIDs: ["A0001", "A0002"]
                    ),
                    consumedIDs: ["A0001", "A0002", "A0404"]
                ),
                .fetchOrderPhotos(id: "M0001"),
                .fetchOrders,
            ]
        )
    }

    /// 合併後的編號已存在時，來源維持原狀
    var mergingIntoUsedID: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(orders: [detailedOrder, ParityOrder(id: "A0002"), otherOrder]),
            operations: [
                .mergeOrders(
                    newOrder: ParityOrder(id: "A0003", mergedSourceIDs: ["A0001", "A0002"]),
                    consumedIDs: ["A0001", "A0002"]
                ),
            ]
        )
    }

    /// 來源列出合併後的編號時，新訂單不會變成已合併
    var mergingNewIDAsSource: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(orders: [ParityOrder(id: "A0001")]),
            operations: [
                .mergeOrders(
                    newOrder: ParityOrder(id: "M0001", mergedSourceIDs: ["A0001"]),
                    consumedIDs: ["A0001", "M0001"]
                ),
            ]
        )
    }

    /// 每個欄位都有值的訂單
    var detailedOrder: ParityOrder {
        ParityOrder(
            id: "A0001",
            customer: ParityOrder.Customer(name: "Betty Lin", initials: "BL", tier: .vip),
            status: .purchased,
            currency: "JPY",
            dateEpochMillis: "2026-04-16T00:00:00.123+08:00",
            items: [
                ParityOrder.Item(name: "Item 2", quantity: 2, unitPrice: "1280.5"),
                ParityOrder.Item(name: "Item 1", quantity: 3, unitPrice: 90),
            ],
            itemCost: "2830.5",
            domesticShipping: 60,
            internationalShipping: "350.25",
            foreignDomesticShipping: "80.5",
            chargedAmount: 5_000,
            cardlessDeductionAmount: "100.1",
            cardlessSupplementAmount: 20,
            orderSource: "Shop B",
            categories: ["Snacks", "Tea"],
            paymentMethod: "Card",
            notes: "first line\nsecond line",
            reconciliationStatus: "Done",
            campaignNames: ["Summer", "Spring"],
            paymentReceiptStatus: .received,
            photos: photos("photo A", "photo B"),
            mergedSourceIDs: ["M2", "M1"],
            feeEntries: [
                ParityFeeEntry(name: "Platform fee", value: "0.055", origin: .orderSource),
                ParityFeeEntry(name: "Packing", calculation: .fixedAmount, value: "12.5"),
            ]
        )
    }

    /// 和 `detailedOrder` 編號相同、其他欄位都不同的訂單
    var replacementOrder: ParityOrder {
        ParityOrder(
            id: "A0001",
            customer: ParityOrder.Customer(name: "Carol Wu", initials: "CW", tier: .new),
            status: .arrived,
            currency: "USD",
            dateEpochMillis: "2026-05-01T09:30:00.000+08:00",
            items: [ParityOrder.Item(name: "Item 3", quantity: 1, unitPrice: 40)],
            itemCost: 40,
            domesticShipping: 1,
            internationalShipping: 2,
            foreignDomesticShipping: 3,
            chargedAmount: 1_900,
            cardlessDeductionAmount: 4,
            cardlessSupplementAmount: 5,
            orderSource: "Shop A",
            categories: ["Cups"],
            paymentMethod: "Bank",
            notes: "replaced",
            reconciliationStatus: "Open",
            campaignNames: ["Autumn"],
            paymentReceiptStatus: .pending,
            photos: photos("photo C"),
            mergedSourceIDs: ["M3"],
            feeEntries: [ParityFeeEntry(name: "Tax", value: "0.05", origin: .paymentMethod)]
        )
    }

    /// 不參與合併的訂單
    var otherOrder: ParityOrder {
        ParityOrder(id: "A0003", notes: "not a source")
    }

    /// 以文字當作照片內容
    ///
    /// - Parameter texts: 每張照片的內容
    /// - Returns: 照片內容
    func photos(_ texts: String...) -> [Data] {
        texts.map { Data($0.utf8) }
    }
}
