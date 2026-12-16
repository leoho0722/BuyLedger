//
//  LedgerOrder+Samples.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import Foundation

// MARK: - Properties

extension LedgerOrder {

#if DEBUG

    /// Preview 與測試使用的訂單範例
    nonisolated static let sampleOrders: [LedgerOrder] = [
        LedgerOrder(
            id: "BL-2604-018",
            customer: LedgerCustomer(name: "林書宇", initials: "SY", tier: .vip),
            status: .shipping,
            currency: .krw,
            date: sampleDate(year: 2026, month: 4, day: 26),
            items: [
                LedgerOrderItem(name: "Tamburins 香水 Chamo 50ml", quantity: 1, unitPrice: 95_000),
                LedgerOrderItem(name: "Gentle Monster Her 02", quantity: 1, unitPrice: 295_000),
            ],
            itemCost: decimal(significand: 390_000) * decimal(significand: 228, exponent: -4),
            domesticShipping: 80,
            internationalShipping: 320,
            foreignDomesticShipping: 0,
            cardFeeRate: decimal(significand: 15, exponent: -3),
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: 11_800,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "蝦皮",
            categories: ["美妝"],
            paymentMethod: "信用卡",
            notes: "客戶指定到貨後先拍照確認，再安排出貨。",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: [],
            feeEntries: legacyFeeEntries(cardFeeRate: decimal(significand: 15, exponent: -3))
        ),
        LedgerOrder(
            id: "BL-2604-017",
            customer: LedgerCustomer(name: "Mika 周", initials: "MZ", tier: .regular),
            status: .purchased,
            currency: .jpy,
            date: sampleDate(year: 2026, month: 4, day: 24),
            items: [
                LedgerOrderItem(name: "Snidel 春季針織外套 (M)", quantity: 1, unitPrice: 18_700),
            ],
            itemCost: decimal(significand: 18_700) * decimal(significand: 2_105, exponent: -4),
            domesticShipping: 0,
            internationalShipping: 380,
            foreignDomesticShipping: 0,
            cardFeeRate: decimal(significand: 15, exponent: -3),
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: 4_980,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "官方網站",
            categories: ["服飾"],
            paymentMethod: "銀行轉帳",
            notes: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: [],
            feeEntries: legacyFeeEntries(cardFeeRate: decimal(significand: 15, exponent: -3))
        ),
        LedgerOrder(
            id: "BL-2604-016",
            customer: LedgerCustomer(name: "Ariel 陳", initials: "AC", tier: .regular),
            status: .delivered,
            currency: .krw,
            date: sampleDate(year: 2026, month: 4, day: 22),
            items: [
                LedgerOrderItem(
                    name: "Aesop Rōzu Eau de Parfum 50ml",
                    quantity: 1,
                    unitPrice: 220_000
                ),
                LedgerOrderItem(name: "Hera Black Cushion #21", quantity: 2, unitPrice: 68_000),
            ],
            itemCost: decimal(significand: 356_000) * decimal(significand: 228, exponent: -4),
            domesticShipping: 0,
            internationalShipping: 290,
            foreignDomesticShipping: 0,
            cardFeeRate: decimal(significand: 15, exponent: -3),
            platformFeeRate: decimal(significand: 3, exponent: -2),
            paymentFeeRate: 0,
            chargedAmount: 9_890,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "Instagram",
            categories: ["美妝"],
            paymentMethod: "信用卡",
            notes: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: [],
            feeEntries: legacyFeeEntries(
                cardFeeRate: decimal(significand: 15, exponent: -3),
                platformFeeRate: decimal(significand: 3, exponent: -2)
            )
        ),
        LedgerOrder(
            id: "BL-2604-015",
            customer: LedgerCustomer(name: "Joyce 黃", initials: "JH", tier: .vip),
            status: .quoting,
            currency: CurrencyCode(rawValue: "EUR"),
            date: sampleDate(year: 2026, month: 4, day: 21),
            items: [
                LedgerOrderItem(name: "Polène Numéro Un Nano 米色", quantity: 1, unitPrice: 390),
            ],
            itemCost: decimal(significand: 390) * decimal(significand: 352, exponent: -1),
            domesticShipping: 0,
            internationalShipping: 850,
            foreignDomesticShipping: 0,
            cardFeeRate: decimal(significand: 15, exponent: -3),
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: 0,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "代購社團",
            categories: ["精品"],
            paymentMethod: "",
            notes: "報價中，待客戶確認顏色後再下單。",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: [],
            feeEntries: legacyFeeEntries(cardFeeRate: decimal(significand: 15, exponent: -3))
        ),
        LedgerOrder(
            id: "BL-2604-014",
            customer: LedgerCustomer(name: "Vivi 王", initials: "VW", tier: .regular),
            status: .confirmed,
            currency: .jpy,
            date: sampleDate(year: 2026, month: 4, day: 20),
            items: [
                LedgerOrderItem(name: "Sulwhasoo 滋陰生 60ml", quantity: 1, unitPrice: 27_000),
                LedgerOrderItem(name: "Innisfree 綠茶精華 80ml", quantity: 1, unitPrice: 4_500),
            ],
            itemCost: decimal(significand: 31_500) * decimal(significand: 2_105, exponent: -4),
            domesticShipping: 250,
            internationalShipping: 320,
            foreignDomesticShipping: 0,
            cardFeeRate: decimal(significand: 15, exponent: -3),
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: 8_650,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "蝦皮",
            categories: ["美妝"],
            paymentMethod: "LINE Pay",
            notes: "已收訂金，尾款到貨後結清。",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: [],
            feeEntries: legacyFeeEntries(cardFeeRate: decimal(significand: 15, exponent: -3))
        ),
        LedgerOrder(
            id: "BL-2604-013",
            customer: LedgerCustomer(name: "Iris 楊", initials: "IY", tier: .new),
            status: .delivered,
            currency: .usd,
            date: sampleDate(year: 2026, month: 4, day: 18),
            items: [
                LedgerOrderItem(name: "Le Labo Santal 33 50ml", quantity: 1, unitPrice: 218),
            ],
            itemCost: decimal(significand: 218) * decimal(significand: 3_245, exponent: -2),
            domesticShipping: 0,
            internationalShipping: 380,
            foreignDomesticShipping: 0,
            cardFeeRate: decimal(significand: 15, exponent: -3),
            platformFeeRate: decimal(significand: 3, exponent: -2),
            paymentFeeRate: 0,
            chargedAmount: 8_420,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "官方網站",
            categories: ["美妝"],
            paymentMethod: "Apple Pay",
            notes: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: [],
            feeEntries: legacyFeeEntries(
                cardFeeRate: decimal(significand: 15, exponent: -3),
                platformFeeRate: decimal(significand: 3, exponent: -2)
            )
        ),
        LedgerOrder(
            id: "BL-2604-012",
            customer: LedgerCustomer(name: "林書宇", initials: "SY", tier: .vip),
            status: .delivered,
            currency: .krw,
            date: sampleDate(year: 2026, month: 4, day: 15),
            items: [
                LedgerOrderItem(name: "Adererror 標準 Logo Tee 黑", quantity: 2, unitPrice: 89_000),
            ],
            itemCost: decimal(significand: 178_000) * decimal(significand: 228, exponent: -4),
            domesticShipping: 60,
            internationalShipping: 280,
            foreignDomesticShipping: 0,
            cardFeeRate: decimal(significand: 15, exponent: -3),
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: 5_680,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "Instagram",
            categories: ["服飾"],
            paymentMethod: "信用卡",
            notes: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: [],
            feeEntries: legacyFeeEntries(cardFeeRate: decimal(significand: 15, exponent: -3))
        ),
        LedgerOrder(
            id: "BL-2604-011",
            customer: LedgerCustomer(name: "Mika 周", initials: "MZ", tier: .regular),
            status: .shipping,
            currency: .krw,
            date: sampleDate(year: 2026, month: 4, day: 12),
            items: [
                LedgerOrderItem(name: "Hince 絲絨唇釉 #07", quantity: 1, unitPrice: 22_000),
                LedgerOrderItem(name: "Matin Kim 寬版牛仔褲 (S)", quantity: 1, unitPrice: 79_000),
            ],
            itemCost: decimal(significand: 101_000) * decimal(significand: 228, exponent: -4),
            domesticShipping: 60,
            internationalShipping: 300,
            foreignDomesticShipping: 0,
            cardFeeRate: decimal(significand: 15, exponent: -3),
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: 4_360,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "Instagram",
            categories: ["美妝", "服飾"],
            paymentMethod: "信用卡",
            notes: "原訂單 A 備註。\n----------\n原訂單 B 備註。",
            reconciliationStatus: "",
            campaignNames: ["四月韓國團", "三月日本團"],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: ["BL-2603-905", "BL-2603-906"],
            feeEntries: legacyFeeEntries(cardFeeRate: decimal(significand: 15, exponent: -3))
        ),
    ]
#else
    /// 沒有除錯資料時提供的空訂單範例
    nonisolated static let sampleOrders: [LedgerOrder] = []
#endif
}

// MARK: - Computed Properties

extension LedgerOrder {

    /// 將範例訂單分配到範例開團，供 Preview 顯示
    ///
    /// - Note: 非除錯組態回傳空陣列
    nonisolated static var sampleCampaignOrders: [LedgerOrder] {
#if DEBUG
        let assignments: [(campaign: String, receipt: PaymentReceiptStatus)] = [
            ("四月韓國團", .received),
            ("四月韓國團", .pending),
            ("三月日本團", .received),
            ("四月韓國團", .received),
        ]

        let assigned = zip(LedgerOrder.sampleOrders.prefix(assignments.count), assignments)
            .map { order, assignment in
                LedgerOrder(
                    id: order.id,
                    customer: order.customer,
                    status: order.status,
                    currency: order.currency,
                    date: order.date,
                    items: order.items,
                    itemCost: order.itemCost,
                    domesticShipping: order.domesticShipping,
                    internationalShipping: order.internationalShipping,
                    foreignDomesticShipping: order.foreignDomesticShipping,
                    cardFeeRate: order.cardFeeRate,
                    platformFeeRate: order.platformFeeRate,
                    paymentFeeRate: order.paymentFeeRate,
                    chargedAmount: order.chargedAmount,
                    cardlessDeductionAmount: order.cardlessDeductionAmount,
                    cardlessSupplementAmount: order.cardlessSupplementAmount,
                    orderSource: order.orderSource,
                    categories: order.categories,
                    paymentMethod: order.paymentMethod,
                    notes: order.notes,
                    reconciliationStatus: order.reconciliationStatus,
                    campaignNames: [assignment.campaign],
                    paymentReceiptStatus: assignment.receipt,
                    isCashOnDelivery: order.isCashOnDelivery,
                    photos: order.photos,
                    mergedSourceIDs: order.mergedSourceIDs,
                    feeEntries: order.feeEntries
                )
            }

        return assigned + LedgerOrder.sampleOrders.dropFirst(assignments.count)
#else
        return []
#endif
    }
}

// MARK: - Private Method

private extension LedgerOrder {

    /// 建立固定時區的範例日期
    ///
    /// - Parameters:
    ///   - year: 年份
    ///   - month: 月份
    ///   - day: 日期
    /// - Returns: 可重現的範例日期
    nonisolated static func sampleDate(year: Int, month: Int, day: Int) -> Date {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = year
        components.month = month
        components.day = day

        return components.date ?? Date(timeIntervalSince1970: 0)
    }

    /// 以精確的有效數字與十次方建立 `Decimal`
    ///
    /// - Parameters:
    ///   - significand: 有效數字
    ///   - exponent: 十次方次數
    /// - Returns: 可用於金額計算的十進位數值
    nonisolated static func decimal(significand: Decimal, exponent: Int = 0) -> Decimal {
        Decimal(sign: .plus, exponent: exponent, significand: significand)
    }

    /// 把舊的三個費率依 `FeeBackfillRecords` 的回填規則轉成費用清單，順序為刷卡、平台、金流，費率為 0 的不建立
    ///
    /// - Parameters:
    ///   - cardFeeRate: 刷卡手續費率，轉成以國外刷卡支付金額為基準、不處理尾數的費用
    ///   - platformFeeRate: 平台手續費率，轉成以收款為基準、無條件進位的費用
    ///   - paymentFeeRate: 金流手續費率，轉成以收款為基準、不處理尾數的費用
    /// - Returns: 對應舊費率的費用清單
    nonisolated static func legacyFeeEntries(
        cardFeeRate: Decimal = 0,
        platformFeeRate: Decimal = 0,
        paymentFeeRate: Decimal = 0
    ) -> [OrderFeeEntry] {
        let entries = [
            OrderFeeEntry(
                name: "刷卡手續費",
                calculation: .rate,
                rateBase: .foreignCardPayment,
                rounding: .unrounded,
                value: cardFeeRate,
                origin: .other
            ),
            OrderFeeEntry(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                value: platformFeeRate,
                origin: .orderSource
            ),
            OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: paymentFeeRate,
                origin: .paymentMethod
            ),
        ]

        return entries.filter { $0.value != 0 }
    }
}
