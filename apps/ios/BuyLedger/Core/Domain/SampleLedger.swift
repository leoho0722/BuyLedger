//
//  SampleLedger.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/30.
//

import Foundation

/// Preview 與測試使用的範例帳本，正式 App 不載入
struct SampleLedger {

}

// MARK: - Computed Properties

extension SampleLedger {

#if DEBUG

    /// Preview 與測試使用的幣別清單範例；正式的清單由後端提供
    var currencyCodes: [CurrencyCode] {
        [.twd, .krw, .jpy, .usd, .cny]
    }

    /// Preview 與測試使用的訂單範例
    var orders: [LedgerOrder] {
        [
            LedgerOrder(
                id: "BL-2604-018",
                customer: LedgerCustomer(name: "林書宇", initials: "SY", tier: .vip),
                status: .shipping,
                currency: .krw,
                date: makeDate(year: 2026, month: 4, day: 26),
                items: [
                    LedgerOrderItem(
                        sampleNumber: 1,
                        name: "Tamburins 香水 Chamo 50ml",
                        quantity: 1,
                        unitPrice: 95_000
                    ),
                    LedgerOrderItem(
                        sampleNumber: 2,
                        name: "Gentle Monster Her 02",
                        quantity: 1,
                        unitPrice: 295_000
                    ),
                ],
                itemCost: decimal(significand: 390_000) * decimal(significand: 228, exponent: -4),
                domesticShipping: 80,
                internationalShipping: 320,
                foreignDomesticShipping: 0,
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
                photos: [],
                mergedSourceIDs: [],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: decimal(significand: 15, exponent: -3),
                        origin: .other
                    ),
                ]
            ),
            LedgerOrder(
                id: "BL-2604-017",
                customer: LedgerCustomer(name: "Mika 周", initials: "MZ", tier: .regular),
                status: .purchased,
                currency: .jpy,
                date: makeDate(year: 2026, month: 4, day: 24),
                items: [
                    LedgerOrderItem(
                        sampleNumber: 3,
                        name: "Snidel 春季針織外套 (M)",
                        quantity: 1,
                        unitPrice: 18_700
                    ),
                ],
                itemCost: decimal(significand: 18_700) * decimal(significand: 2_105, exponent: -4),
                domesticShipping: 0,
                internationalShipping: 380,
                foreignDomesticShipping: 0,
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
                photos: [],
                mergedSourceIDs: [],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: decimal(significand: 15, exponent: -3),
                        origin: .other
                    ),
                ]
            ),
            LedgerOrder(
                id: "BL-2604-016",
                customer: LedgerCustomer(name: "Ariel 陳", initials: "AC", tier: .regular),
                status: .delivered,
                currency: .krw,
                date: makeDate(year: 2026, month: 4, day: 22),
                items: [
                    LedgerOrderItem(
                        sampleNumber: 4,
                        name: "Aesop Rōzu Eau de Parfum 50ml",
                        quantity: 1,
                        unitPrice: 220_000
                    ),
                    LedgerOrderItem(
                        sampleNumber: 5,
                        name: "Hera Black Cushion #21",
                        quantity: 2,
                        unitPrice: 68_000
                    ),
                ],
                itemCost: decimal(significand: 356_000) * decimal(significand: 228, exponent: -4),
                domesticShipping: 0,
                internationalShipping: 290,
                foreignDomesticShipping: 0,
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
                photos: [],
                mergedSourceIDs: [],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: decimal(significand: 15, exponent: -3),
                        origin: .other
                    ),
                    OrderFeeEntry(
                        name: "平台手續費",
                        calculation: .rate,
                        rateBase: .chargedAmount,
                        rounding: .roundUp,
                        value: decimal(significand: 3, exponent: -2),
                        origin: .orderSource
                    ),
                ]
            ),
            LedgerOrder(
                id: "BL-2604-015",
                customer: LedgerCustomer(name: "Joyce 黃", initials: "JH", tier: .vip),
                status: .quoting,
                currency: CurrencyCode(rawValue: "EUR"),
                date: makeDate(year: 2026, month: 4, day: 21),
                items: [
                    LedgerOrderItem(
                        sampleNumber: 6,
                        name: "Polène Numéro Un Nano 米色",
                        quantity: 1,
                        unitPrice: 390
                    ),
                ],
                itemCost: decimal(significand: 390) * decimal(significand: 352, exponent: -1),
                domesticShipping: 0,
                internationalShipping: 850,
                foreignDomesticShipping: 0,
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
                photos: [],
                mergedSourceIDs: [],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: decimal(significand: 15, exponent: -3),
                        origin: .other
                    ),
                ]
            ),
            LedgerOrder(
                id: "BL-2604-014",
                customer: LedgerCustomer(name: "Vivi 王", initials: "VW", tier: .regular),
                status: .confirmed,
                currency: .jpy,
                date: makeDate(year: 2026, month: 4, day: 20),
                items: [
                    LedgerOrderItem(
                        sampleNumber: 7,
                        name: "Sulwhasoo 滋陰生 60ml",
                        quantity: 1,
                        unitPrice: 27_000
                    ),
                    LedgerOrderItem(
                        sampleNumber: 8,
                        name: "Innisfree 綠茶精華 80ml",
                        quantity: 1,
                        unitPrice: 4_500
                    ),
                ],
                itemCost: decimal(significand: 31_500) * decimal(significand: 2_105, exponent: -4),
                domesticShipping: 250,
                internationalShipping: 320,
                foreignDomesticShipping: 0,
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
                photos: [],
                mergedSourceIDs: [],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: decimal(significand: 15, exponent: -3),
                        origin: .other
                    ),
                ]
            ),
            LedgerOrder(
                id: "BL-2604-013",
                customer: LedgerCustomer(name: "Iris 楊", initials: "IY", tier: .new),
                status: .delivered,
                currency: .usd,
                date: makeDate(year: 2026, month: 4, day: 18),
                items: [
                    LedgerOrderItem(
                        sampleNumber: 9,
                        name: "Le Labo Santal 33 50ml",
                        quantity: 1,
                        unitPrice: 218
                    ),
                ],
                itemCost: decimal(significand: 218) * decimal(significand: 3_245, exponent: -2),
                domesticShipping: 0,
                internationalShipping: 380,
                foreignDomesticShipping: 0,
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
                photos: [],
                mergedSourceIDs: [],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: decimal(significand: 15, exponent: -3),
                        origin: .other
                    ),
                    OrderFeeEntry(
                        name: "平台手續費",
                        calculation: .rate,
                        rateBase: .chargedAmount,
                        rounding: .roundUp,
                        value: decimal(significand: 3, exponent: -2),
                        origin: .orderSource
                    ),
                ]
            ),
            LedgerOrder(
                id: "BL-2604-012",
                customer: LedgerCustomer(name: "林書宇", initials: "SY", tier: .vip),
                status: .delivered,
                currency: .krw,
                date: makeDate(year: 2026, month: 4, day: 15),
                items: [
                    LedgerOrderItem(
                        sampleNumber: 10,
                        name: "Adererror 標準 Logo Tee 黑",
                        quantity: 2,
                        unitPrice: 89_000
                    ),
                ],
                itemCost: decimal(significand: 178_000) * decimal(significand: 228, exponent: -4),
                domesticShipping: 60,
                internationalShipping: 280,
                foreignDomesticShipping: 0,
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
                photos: [],
                mergedSourceIDs: [],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: decimal(significand: 15, exponent: -3),
                        origin: .other
                    ),
                ]
            ),
            LedgerOrder(
                id: "BL-2604-011",
                customer: LedgerCustomer(name: "Mika 周", initials: "MZ", tier: .regular),
                status: .shipping,
                currency: .krw,
                date: makeDate(year: 2026, month: 4, day: 12),
                items: [
                    LedgerOrderItem(
                        sampleNumber: 11,
                        name: "Hince 絲絨唇釉 #07",
                        quantity: 1,
                        unitPrice: 22_000
                    ),
                    LedgerOrderItem(
                        sampleNumber: 12,
                        name: "Matin Kim 寬版牛仔褲 (S)",
                        quantity: 1,
                        unitPrice: 79_000
                    ),
                ],
                itemCost: decimal(significand: 101_000) * decimal(significand: 228, exponent: -4),
                domesticShipping: 60,
                internationalShipping: 300,
                foreignDomesticShipping: 0,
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
                photos: [],
                mergedSourceIDs: ["BL-2603-905", "BL-2603-906"],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: decimal(significand: 15, exponent: -3),
                        origin: .other
                    ),
                ]
            ),
        ]
    }
#else
    /// 沒有除錯資料時提供的空訂單範例
    var orders: [LedgerOrder] {
        []
    }
#endif

#if DEBUG

    /// Preview 與測試使用的開團範例
    var campaigns: [Campaign] {
        [
            Campaign(
                id: "CMP-SAMPLE-KR-APR",
                name: "四月韓國團",
                openDate: makeDate(year: 2026, month: 4, day: 10),
                closeDate: makeDate(year: 2026, month: 4, day: 30),
                status: .ongoing,
                settledDate: nil,
                notes: "美妝與服飾為主，集運倉收滿即出。"
            ),
            Campaign(
                id: "CMP-SAMPLE-JP-MAR",
                name: "三月日本團",
                openDate: makeDate(year: 2026, month: 3, day: 1),
                closeDate: makeDate(year: 2026, month: 3, day: 15),
                status: .closed,
                settledDate: makeDate(year: 2026, month: 4, day: 5),
                notes: ""
            ),
        ]
    }
#else
    /// 沒有除錯資料時提供的空開團範例
    var campaigns: [Campaign] {
        []
    }
#endif
}

// MARK: - Private Method

private extension SampleLedger {

    /// 建立固定時區的範例日期
    ///
    /// - Parameters:
    ///   - year: 年份
    ///   - month: 月份
    ///   - day: 日期
    /// - Returns: 可重現的範例日期
    func makeDate(year: Int, month: Int, day: Int) -> Date {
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
    func decimal(significand: Decimal, exponent: Int = 0) -> Decimal {
        Decimal(sign: .plus, exponent: exponent, significand: significand)
    }
}

private extension LedgerOrderItem {

    /// 建立識別碼固定的範例商品，每次取得的範例都相同
    ///
    /// - Parameters:
    ///   - sampleNumber: 範例商品的編號，決定識別碼
    ///   - name: 商品名稱
    ///   - quantity: 商品數量
    ///   - unitPrice: 商品單價
    init(sampleNumber: UInt8, name: String, quantity: Int, unitPrice: Decimal) {
        self.init(
            id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, sampleNumber)),
            name: name,
            quantity: quantity,
            unitPrice: unitPrice
        )
    }
}
