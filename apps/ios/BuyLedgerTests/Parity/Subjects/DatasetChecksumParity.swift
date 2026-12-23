//
//  DatasetChecksumParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

/// 帳本資料集的 checksum
struct DatasetChecksumParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "dataset-checksum"

    /// 名稱與備註要涵蓋中文、控制字元與同一個字的兩種 Unicode 寫法
    let allowsAnyText = true

    /// 案例共用的開團日期
    private let openDate: EpochMilliseconds = "2026-04-01T12:00:00.000+08:00"

    /// 案例共用的提醒時間
    private let reminderTime: EpochMilliseconds = "2026-04-12T21:20:00.000+08:00"
}

// MARK: - ParitySubjectProtocol

extension DatasetChecksumParity: ParitySubjectProtocol {

    /// 每一種紀錄、排序、跳脫、插入順序與多種幣別的案例
    var cases: [ParityCase<ParityDataset>] {
        [
            ParityCase(name: "empty dataset", input: ParityDataset()),
            ParityCase(name: "reference data only", input: referenceData),
            ParityCase(name: "campaigns and reminders", input: campaignsAndReminders),
            ParityCase(name: "orders with photos", input: ordersWithPhotos),
            ParityCase(name: "traditional Chinese names", input: traditionalChineseNames),
            ParityCase(name: "notes with escaped characters", input: escapedNotes),
            ParityCase(name: "insertion order", input: shuffled),
            ParityCase(name: "another insertion order", input: reversedShuffled),
            ParityCase(name: "control totals of two currencies", input: twoCurrencies),
        ]
    }

    /// 寫入記憶體資料庫後計算
    ///
    /// - Parameter input: 帳本內容
    /// - Returns: checksum、逐筆雜湊與金額合計
    /// - Throws: 資料庫無法寫入或讀取時拋出錯誤
    func evaluate(_ input: ParityDataset) throws(ParityFixtureError) -> LedgerDatasetReport {
        do {
            return try LedgerDatasetChecksum(container: input.makeContainer()).report()
        } catch {
            throw .invalidInput(reason: "\(error)")
        }
    }
}

// MARK: - Private Method

private extension DatasetChecksumParity {

    /// 只有主檔；名稱依 UTF-8 位元組排序，大寫在小寫前，`Item 10` 在 `Item 2` 前
    var referenceData: ParityDataset {
        ParityDataset(
            categories: ["apple", "Item 2", "Zebra", "Item 10"],
            paymentMethods: [
                ParityDataset.PaymentMethod(name: "Pay later", isCardless: true),
                ParityDataset.PaymentMethod(name: "Cash"),
                ParityDataset.PaymentMethod(name: "Bank", isBankTransfer: true),
            ],
            orderSources: [
                ParityDataset.OrderSource(
                    name: "Shop B",
                    fees: [
                        ParityDataset.FeeValue(feeItemName: "Platform fee", value: "0.055"),
                        ParityDataset.FeeValue(feeItemName: "Packing", value: "12.5"),
                    ],
                    acceptedPaymentMethods: [
                        ParityDataset.AcceptedPaymentMethod(
                            paymentMethodName: "Pay later",
                            fees: [ParityDataset.FeeValue(feeItemName: "Card fee", value: "0.015")]
                        ),
                        ParityDataset.AcceptedPaymentMethod(paymentMethodName: "Cash"),
                    ]
                ),
                ParityDataset.OrderSource(name: "Shop A"),
            ],
            reconciliationStatuses: ["Open", "Done"],
            feeItems: [
                ParityDataset.FeeItem(name: "Platform fee"),
                ParityDataset.FeeItem(
                    name: "Packing",
                    calculation: .fixedAmount,
                    rounding: .unrounded,
                    defaultValue: "12.5",
                    appliesToNewOrders: false
                ),
                ParityDataset.FeeItem(
                    name: "Card fee",
                    rateBase: .foreignCardPayment,
                    rounding: .roundUp,
                    defaultValue: "0.015"
                ),
                ParityDataset.FeeItem(name: "Tax", rounding: .roundDown, defaultValue: 0),
            ]
        )
    }

    /// 名稱相同的開團、1970 年以前的日期，以及開團已經不在的提醒
    var campaignsAndReminders: ParityDataset {
        ParityDataset(
            campaigns: [
                ParityCampaign(
                    id: "c2",
                    openDateEpochMillis: openDate,
                    closeDateEpochMillis: "2026-04-15T23:59:59.999+08:00",
                    status: .closed,
                    settledDateEpochMillis: "2026-04-24T11:06:40.001+08:00",
                    notes: "closed early"
                ),
                ParityCampaign(id: "c10", openDateEpochMillis: openDate),
                ParityCampaign(id: "c1", openDateEpochMillis: "1970-01-01T07:59:59.000+08:00"),
            ],
            reminderLinks: [
                ParityDataset.ReminderLink(
                    campaignID: "c2",
                    eventIdentifier: "event 2",
                    reminderTimestampEpochMillis: reminderTime
                ),
                ParityDataset.ReminderLink(
                    campaignID: "c2",
                    eventIdentifier: "event 1",
                    reminderTimestampEpochMillis: "2026-04-12T21:20:00.500+08:00"
                ),
                ParityDataset.ReminderLink(
                    campaignID: "c2",
                    eventIdentifier: "event 1",
                    reminderTimestampEpochMillis: "2026-04-12T21:20:00.400+08:00"
                ),
                ParityDataset.ReminderLink(
                    campaignID: "c0",
                    eventIdentifier: "",
                    reminderTimestampEpochMillis: "1970-01-01T08:00:00.000+08:00"
                ),
            ]
        )
    }

    /// 只有必要欄位的訂單，以及每個欄位都有值的訂單
    var ordersWithPhotos: ParityDataset {
        ParityDataset(
            orders: [
                ParityOrder(id: "A0002", photos: [Data("first photo".utf8)]),
                fullOrder,
            ]
        )
    }

    /// 每個欄位都有值的訂單，清單都不是排序過的順序
    ///
    /// - Note: SwiftData 的金額欄位只保留 15 位有效數字，更長的數字放在商品單價
    var fullOrder: ParityOrder {
        ParityOrder(
            id: "A0001",
            customer: ParityOrder.Customer(name: "Betty Lin", initials: "BL", tier: .vip),
            status: .purchased,
            currency: "JPY",
            dateEpochMillis: "2026-04-16T00:00:00.123+08:00",
            items: [
                ParityOrder.Item(name: "Item 2", quantity: 2, unitPrice: "1280.5"),
                ParityOrder.Item(name: "Item 10"),
                ParityOrder.Item(name: "Item 1", quantity: 999, unitPrice: "123456789012.34567"),
            ],
            itemCost: "1234567890.12345",
            domesticShipping: 60,
            internationalShipping: "350.25",
            foreignDomesticShipping: "80.5",
            chargedAmount: 5_000,
            cardlessDeductionAmount: "100.1",
            cardlessSupplementAmount: "-20",
            orderSource: "Shop B",
            categories: ["Snacks", "Tea"],
            paymentMethod: "Card",
            notes: "first line\nsecond line",
            reconciliationStatus: "Done",
            campaignNames: ["Summer", "Spring"],
            paymentReceiptStatus: .received,
            photos: ["second photo", "first photo", "second photo", "third photo"].map {
                Data($0.utf8)
            },
            mergedSourceIDs: ["M2", "M1"],
            feeEntries: fullOrderFeeEntries
        )
    }

    /// 每一種計算方式、比例基準、尾數處理與來源的費用
    var fullOrderFeeEntries: [ParityFeeEntry] {
        [
            ParityFeeEntry(
                name: "Platform fee",
                rounding: .roundHalfUp,
                value: "0.055",
                origin: .orderSource
            ),
            ParityFeeEntry(
                name: "Card fee",
                rateBase: .foreignCardPayment,
                rounding: .roundUp,
                value: "0.015",
                origin: .paymentMethod
            ),
            ParityFeeEntry(name: "Packing", calculation: .fixedAmount, value: "12.5"),
            ParityFeeEntry(name: "Tax", rounding: .roundDown, value: 0),
        ]
    }

    /// 中文名稱、UTF-8 與 UTF-16 順序相反的字元，以及同一個字的兩種寫法
    var traditionalChineseNames: ParityDataset {
        ParityDataset(
            categories: ["\u{1F375} 茶", "\u{FF5E}飲料", "零食"],
            paymentMethods: [ParityDataset.PaymentMethod(name: "無卡分期", isCardless: true)],
            reconciliationStatuses: ["已對帳"],
            campaigns: [
                ParityCampaign(
                    id: "c1",
                    name: "春季連線\u{FF08}日本\u{FF09}",
                    openDateEpochMillis: openDate
                ),
            ],
            orders: [
                ParityOrder(
                    id: "A0001",
                    customer: ParityOrder.Customer(name: "王小美", initials: "王", tier: .new),
                    orderSource: "蝦皮購物",
                    categories: ["零食", "\u{1F375} 茶"],
                    paymentMethod: "無卡分期",
                    notes: "caf\u{E9} cafe\u{301}",
                    reconciliationStatus: "已對帳",
                    campaignNames: ["春季連線\u{FF08}日本\u{FF09}"]
                ),
            ]
        )
    }

    /// 要跳脫的字元，以及範圍外、有些函式庫會跳脫的字元
    var escapedNotes: ParityDataset {
        ParityDataset(
            orders: [
                ParityOrder(id: "A0001", notes: "a/b\tc"),
                ParityOrder(id: "A0002", notes: "\"quoted\" \\ back\r\n"),
                ParityOrder(
                    id: "A0003",
                    notes: "\u{1}\u{8}\u{C}\u{1F}\u{7F}\u{2028}\u{2029}<&>'"
                ),
            ]
        )
    }

    /// 每一種紀錄都不是排序過的插入順序
    var shuffled: ParityDataset {
        ParityDataset(
            categories: ["Tea", "Cups", "Snacks"],
            paymentMethods: [
                ParityDataset.PaymentMethod(name: "Cash"),
                ParityDataset.PaymentMethod(name: "Bank", isBankTransfer: true),
            ],
            orderSources: [
                ParityDataset.OrderSource(name: "Shop"),
                ParityDataset.OrderSource(name: "Market"),
            ],
            reconciliationStatuses: ["Open", "Done"],
            feeItems: [
                ParityDataset.FeeItem(name: "Tax"),
                ParityDataset.FeeItem(name: "Packing"),
            ],
            campaigns: [
                ParityCampaign(id: "c2", openDateEpochMillis: openDate),
                ParityCampaign(id: "c1", openDateEpochMillis: openDate),
                ParityCampaign(id: "C3", openDateEpochMillis: "2026-04-01T12:00:00.001+08:00"),
            ],
            reminderLinks: [
                ParityDataset.ReminderLink(
                    campaignID: "c2",
                    eventIdentifier: "e1",
                    reminderTimestampEpochMillis: reminderTime
                ),
                ParityDataset.ReminderLink(
                    campaignID: "c1",
                    eventIdentifier: "e2",
                    reminderTimestampEpochMillis: reminderTime
                ),
                ParityDataset.ReminderLink(
                    campaignID: "c1",
                    eventIdentifier: "e1",
                    reminderTimestampEpochMillis: "2026-04-12T21:20:00.001+08:00"
                ),
                ParityDataset.ReminderLink(
                    campaignID: "c1",
                    eventIdentifier: "e1",
                    reminderTimestampEpochMillis: reminderTime
                ),
            ],
            orders: [
                ParityOrder(id: "b1"),
                ParityOrder(id: "A10"),
                ParityOrder(id: "A2", dateEpochMillis: "2026-04-15T12:00:00.001+08:00"),
                ParityOrder(id: "a1"),
                ParityOrder(id: "B1"),
            ]
        )
    }

    /// 和 `shuffled` 相同的內容，以相反的順序寫入
    var reversedShuffled: ParityDataset {
        ParityDataset(
            categories: shuffled.categories.reversed(),
            paymentMethods: shuffled.paymentMethods.reversed(),
            orderSources: shuffled.orderSources.reversed(),
            reconciliationStatuses: shuffled.reconciliationStatuses.reversed(),
            feeItems: shuffled.feeItems.reversed(),
            campaigns: shuffled.campaigns.reversed(),
            reminderLinks: shuffled.reminderLinks.reversed(),
            orders: shuffled.orders.reversed()
        )
    }

    /// 兩種幣別的訂單，含負數與小數
    var twoCurrencies: ParityDataset {
        ParityDataset(
            orders: [
                ParityOrder(id: "A0001", itemCost: "800.5", chargedAmount: 1_290),
                ParityOrder(
                    id: "A0002",
                    currency: "JPY",
                    itemCost: "0.00001",
                    chargedAmount: "100.25"
                ),
                ParityOrder(id: "A0003", itemCost: "99.5", chargedAmount: "-90.5"),
                ParityOrder(id: "A0004", chargedAmount: "0.5"),
            ]
        )
    }
}
