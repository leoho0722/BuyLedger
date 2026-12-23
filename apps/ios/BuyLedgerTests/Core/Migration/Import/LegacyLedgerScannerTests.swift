//
//  LegacyLedgerScannerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Dependencies
import Foundation
import Testing

@testable import BuyLedger

/// `LegacyLedgerScanner` 的單元測試
struct LegacyLedgerScannerTests {

    // MARK: - Properties

    /// 「が」只用一個字元的寫法
    private let composedName = "\u{304C}"

    /// 「が」用兩個字元的寫法，和 `composedName` 看起來相同
    private let decomposedName = "\u{304B}\u{3099}"

    /// 41 位的整數，超出正規化十進位字串能表示的 38 位
    private let oversizedAmount = Decimal(sign: .plus, exponent: 40, significand: 1)

    // MARK: - Tests

    /// 驗證沒有問題的帳本不會有任何發現，沒有填寫的名稱不算不存在
    @Test
    func findings_沒有問題的帳本_是空的() {
        // Given
        let snapshot = LegacyLedgerSnapshot.fixture(
            categories: ["Drinks", "Snacks"],
            paymentMethods: [makePaymentMethod("Card")],
            orderSources: [LegacyOrderSource(name: "Shop", fees: [], acceptedPaymentMethods: [])],
            reconciliationStatuses: ["Done"],
            feeItems: [makeFeeItem("Tax")],
            campaigns: [makeCampaign("C1", name: "Spring")],
            reminderLinks: [makeReminderLink("C1", event: "E1")],
            orders: [
                makeOrder(
                    "A0001",
                    orderSource: "Shop",
                    categories: ["Snacks"],
                    paymentMethod: "Card",
                    reconciliationStatus: "Done",
                    campaignNames: ["Spring"]
                ),
                makeOrder("A0002"),
            ]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(findings == [])
    }

    /// 驗證重複三次的訂單編號只列一次
    @Test
    func findings_訂單編號重複_以編號指出且只列一次() {
        // Given
        let snapshot = LegacyLedgerSnapshot.fixture(
            orders: [makeOrder("A0001"), makeOrder("A0001"), makeOrder("A0001"), makeOrder("A0002")]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(findings == [finding(.duplicateOrderID, .order, "A0001")])
    }

    /// 驗證編號相同的開團不再列為同名
    @Test
    func findings_開團編號重複_不再列為同名() {
        // Given
        let snapshot = LegacyLedgerSnapshot.fixture(
            campaigns: [makeCampaign("C1", name: "Spring"), makeCampaign("C1", name: "Spring")]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(findings == [finding(.duplicateCampaignID, .campaign, "C1")])
    }

    /// 驗證同名的開團以編號指出
    @Test
    func findings_編號不同的開團同名_列出全部編號() {
        // Given
        let snapshot = LegacyLedgerSnapshot.fixture(
            campaigns: [
                makeCampaign("C1", name: "Spring"),
                makeCampaign("C2", name: "Summer"),
                makeCampaign("C3", name: "Spring"),
            ]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(findings == [finding(.duplicateCampaignName, .campaign, "C1, C3", field: "name")])
    }

    /// 驗證五種主檔的同名紀錄都以位置指出
    @Test
    func findings_主檔同名_以位置指出() {
        // Given
        let source = LegacyOrderSource(name: "Shop", fees: [], acceptedPaymentMethods: [])
        let snapshot = LegacyLedgerSnapshot.fixture(
            categories: ["Drinks", "Snacks", "Snacks"],
            paymentMethods: [makePaymentMethod("Card"), makePaymentMethod("Card")],
            orderSources: [source, source],
            reconciliationStatuses: ["Done", "Done"],
            feeItems: [makeFeeItem("Tax"), makeFeeItem("Tax")]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(
            findings == [
                finding(.duplicateReferenceName, .category, "#2, #3", field: "name"),
                finding(.duplicateReferenceName, .paymentMethod, "#1, #2", field: "name"),
                finding(.duplicateReferenceName, .orderSource, "#1, #2", field: "name"),
                finding(.duplicateReferenceName, .reconciliationStatus, "#1, #2", field: "name"),
                finding(.duplicateReferenceName, .feeItem, "#1, #2", field: "name"),
            ]
        )
    }

    /// 驗證每一個列舉欄位的原始字串沒有對應值時都列出
    @Test
    func findings_列舉的原始字串沒有對應值_逐一列出欄位() {
        // Given
        var feeItem = makeFeeItem("Tax")
        feeItem.calculation = "?"
        feeItem.rateBase = "?"
        feeItem.rounding = "?"
        var campaign = makeCampaign("C1", name: "Spring")
        campaign.statusRaw = "?"
        var order = makeOrder("A0001")
        order.paymentReceiptStatus = "?"
        order.feeEntries = [
            PersistedFeeEntry(
                name: "Tax",
                calculation: "?",
                rateBase: "?",
                rounding: "?",
                value: 1,
                origin: "?"
            ),
        ]
        let snapshot = LegacyLedgerSnapshot.fixture(
            feeItems: [feeItem],
            campaigns: [campaign],
            orders: [order]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(
            findings == [
                finding(.unknownEnumValue, .feeItem, "#1", field: "calculation"),
                finding(.unknownEnumValue, .feeItem, "#1", field: "rateBase"),
                finding(.unknownEnumValue, .feeItem, "#1", field: "rounding"),
                finding(.unknownEnumValue, .campaign, "C1", field: "status"),
                finding(.unknownEnumValue, .order, "A0001", field: "paymentReceiptStatus"),
                finding(.unknownEnumValue, .order, "A0001", field: "feeEntries.calculation"),
                finding(.unknownEnumValue, .order, "A0001", field: "feeEntries.rateBase"),
                finding(.unknownEnumValue, .order, "A0001", field: "feeEntries.rounding"),
                finding(.unknownEnumValue, .order, "A0001", field: "feeEntries.origin"),
            ]
        )
    }

    /// 驗證每一個金額欄位無法轉換時都列出，不是數字的值也算
    @Test
    func findings_金額無法轉換_逐一列出欄位() {
        // Given
        let fee = PersistedFeeItemValue(feeItemName: "Tax", value: oversizedAmount)
        let source = LegacyOrderSource(
            name: "Shop",
            fees: [fee],
            acceptedPaymentMethods: [
                PersistedAcceptedPaymentMethod(paymentMethodName: "Card", fees: [fee]),
            ]
        )
        var feeItem = makeFeeItem("Tax")
        feeItem.defaultValue = .nan
        var order = makeOrder("A0001")
        order.itemCost = oversizedAmount
        order.domesticShipping = oversizedAmount
        order.internationalShipping = oversizedAmount
        order.foreignDomesticShipping = oversizedAmount
        order.chargedAmount = oversizedAmount
        order.cardlessDeductionAmount = oversizedAmount
        order.cardlessSupplementAmount = oversizedAmount
        order.items = [makeItem(unitPrice: oversizedAmount), makeItem(unitPrice: oversizedAmount)]
        order.feeEntries = [makeFeeEntry("Tax", value: oversizedAmount)]
        let snapshot = LegacyLedgerSnapshot.fixture(
            orderSources: [source],
            feeItems: [feeItem],
            orders: [order]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        let sourceFields = ["fees.value", "acceptedPaymentMethods.fees.value"]
        let orderFields = [
            "itemCost", "domesticShipping", "internationalShipping", "foreignDomesticShipping",
            "chargedAmount", "cardlessDeductionAmount", "cardlessSupplementAmount",
            "items.unitPrice", "feeEntries.value",
        ]
        let expected = sourceFields.map { finding(.invalidAmount, .orderSource, "#1", field: $0) }
            + [finding(.invalidAmount, .feeItem, "#1", field: "defaultValue")]
            + orderFields.map { finding(.invalidAmount, .order, "A0001", field: $0) }
        #expect(findings == expected)
    }

    /// 驗證 32 位元整數的上下限可以匯入，超出時列出
    @Test
    func findings_商品數量超出32位元_列出訂單() {
        // Given
        var orderInRange = makeOrder("A0001")
        orderInRange.items = [
            makeItem(quantity: Int(Int32.max)),
            makeItem(quantity: Int(Int32.min)),
        ]
        var orderAboveRange = makeOrder("A0002")
        orderAboveRange.items = [makeItem(quantity: Int(Int32.max) + 1)]
        var orderBelowRange = makeOrder("A0003")
        orderBelowRange.items = [makeItem(quantity: Int(Int32.min) - 1)]
        let snapshot = LegacyLedgerSnapshot.fixture(
            orders: [orderInRange, orderAboveRange, orderBelowRange]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(
            findings == [
                finding(.quantityOutOfRange, .order, "A0002", field: "items.quantity"),
                finding(.quantityOutOfRange, .order, "A0003", field: "items.quantity"),
            ]
        )
    }

    /// 驗證只差大小寫的主檔名稱另外列出，不算完全相同
    @Test
    func findings_主檔名稱只差大小寫_不算完全相同() {
        // Given
        let snapshot = LegacyLedgerSnapshot.fixture(categories: ["Drinks", "Snacks", "snacks"])

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(findings == [finding(.caseOnlyNameDifference, .category, "#2, #3", field: "name")])
    }

    /// 驗證訂單使用不存在的名稱時列出欄位，沒有列入費用快照
    @Test
    func findings_訂單使用不存在的名稱_列出欄位() {
        // Given
        var order = makeOrder(
            "A0001",
            orderSource: "Shop",
            categories: ["Snacks", "Drinks"],
            paymentMethod: "Card",
            reconciliationStatus: "Done",
            campaignNames: ["Spring"]
        )
        order.feeEntries = [makeFeeEntry("Tax", value: 1)]
        let snapshot = LegacyLedgerSnapshot.fixture(orders: [order])

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        let fields = [
            "orderSource", "paymentMethod", "reconciliationStatus", "categories", "campaignNames",
        ]
        #expect(findings == fields.map { finding(.missingReference, .order, "A0001", field: $0) })
    }

    /// 驗證同一個開團的多筆提醒列出開團編號
    @Test
    func findings_同一個開團有多筆提醒_列出開團編號() {
        // Given
        let snapshot = LegacyLedgerSnapshot.fixture(
            campaigns: [makeCampaign("C1", name: "Spring"), makeCampaign("C2", name: "Summer")],
            reminderLinks: [
                makeReminderLink("C1", event: "E1"),
                makeReminderLink("C2", event: "E2"),
                makeReminderLink("C2", event: "E3"),
            ]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(findings == [finding(.multipleReminderLinks, .campaignReminderLink, "C2")])
    }

    /// 驗證主檔、開團與客戶名稱有不同的 Unicode 寫法時，每一種寫法只列第一筆，而且不算重複
    @Test
    func findings_名稱有不同的Unicode寫法_每種寫法列第一筆() {
        // Given
        let snapshot = LegacyLedgerSnapshot.fixture(
            categories: [decomposedName, composedName],
            campaigns: [
                makeCampaign("C1", name: composedName),
                makeCampaign("C2", name: decomposedName),
            ],
            orders: [
                makeOrder("A0001", customerName: composedName),
                makeOrder("A0002", customerName: composedName),
                makeOrder("A0003", customerName: decomposedName),
            ]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        #expect(
            findings == [
                finding(.mixedUnicodeForm, .category, "#1, #2", field: "name"),
                finding(.mixedUnicodeForm, .campaign, "C1, C2", field: "name"),
                finding(.mixedUnicodeForm, .order, "A0001, A0003", field: "customerName"),
            ]
        )
    }

    /// 驗證使用的名稱和主檔只差 Unicode 寫法時不算不存在
    @Test
    func findings_使用的名稱和主檔寫法不同_不算不存在() {
        // Given
        let fee = PersistedFeeItemValue(feeItemName: decomposedName, value: 1)
        let source = LegacyOrderSource(
            name: composedName,
            fees: [fee],
            acceptedPaymentMethods: [
                PersistedAcceptedPaymentMethod(paymentMethodName: decomposedName, fees: [fee]),
            ]
        )
        var order = makeOrder(
            "A0001",
            orderSource: decomposedName,
            categories: [decomposedName],
            paymentMethod: decomposedName,
            reconciliationStatus: decomposedName,
            campaignNames: [decomposedName]
        )
        order.feeEntries = [makeFeeEntry(decomposedName, value: 1)]
        let snapshot = LegacyLedgerSnapshot.fixture(
            categories: [composedName],
            paymentMethods: [makePaymentMethod(composedName)],
            orderSources: [source],
            reconciliationStatuses: [composedName],
            feeItems: [makeFeeItem(composedName)],
            campaigns: [makeCampaign("C1", name: composedName)],
            orders: [order]
        )

        // When
        let findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        // Then
        let sourceFields = [
            "fees.feeItemName",
            "acceptedPaymentMethods.paymentMethodName",
            "acceptedPaymentMethods.fees.feeItemName",
        ]
        let orderFields = [
            "orderSource", "paymentMethod", "reconciliationStatus", "categories", "campaignNames",
            "feeEntries.name",
        ]
        let sourceFindings = sourceFields.map {
            finding(.mixedUnicodeForm, .orderSource, "#1", field: $0)
        }
        let orderFindings = orderFields.map {
            finding(.mixedUnicodeForm, .order, "A0001", field: $0)
        }
        #expect(findings == sourceFindings + orderFindings)
    }
}

// MARK: - Private Method

private extension LegacyLedgerScannerTests {

    /// 建立預期的問題
    ///
    /// - Parameters:
    ///   - code: 問題的種類
    ///   - entity: 紀錄種類
    ///   - reference: 有問題的紀錄
    ///   - field: 有問題的欄位
    /// - Returns: 預期的問題
    func finding(
        _ code: LegacyLedgerFinding.Code,
        _ entity: DatasetEntity,
        _ reference: String,
        field: String = ""
    ) -> LegacyLedgerFinding {
        LegacyLedgerFinding(code: code, entity: entity, reference: reference, field: field)
    }

    /// 建立付款方式
    ///
    /// - Parameter name: 名稱
    /// - Returns: 不屬於任何類別的付款方式
    func makePaymentMethod(_ name: String) -> LegacyPaymentMethod {
        LegacyPaymentMethod(name: name, isCardless: false, isBankTransfer: false)
    }

    /// 建立費用項目
    ///
    /// - Parameter name: 名稱
    /// - Returns: 列舉都有對應值的費用項目
    func makeFeeItem(_ name: String) -> LegacyFeeItem {
        LegacyFeeItem(
            name: name,
            calculation: FeeCalculation.rate.rawValue,
            rateBase: FeeRateBase.chargedAmount.rawValue,
            rounding: FeeRounding.unrounded.rawValue,
            defaultValue: 1.5,
            appliesToNewOrders: false
        )
    }

    /// 建立開團
    ///
    /// - Parameters:
    ///   - id: 編號
    ///   - name: 名稱
    /// - Returns: 進行中的開團
    func makeCampaign(_ id: String, name: String) -> LegacyCampaign {
        LegacyCampaign(
            id: id,
            name: name,
            openDate: Date(timeIntervalSince1970: 0),
            closeDate: nil,
            statusRaw: CampaignStatus.ongoing.rawValue,
            settledDate: nil,
            notes: ""
        )
    }

    /// 建立開團的行事曆提醒
    ///
    /// - Parameters:
    ///   - campaignID: 開團編號
    ///   - event: 行事曆事件識別碼
    /// - Returns: 行事曆提醒
    func makeReminderLink(_ campaignID: String, event: String) -> LegacyReminderLink {
        LegacyReminderLink(
            campaignID: campaignID,
            eventIdentifier: event,
            reminderTimestamp: Date(timeIntervalSince1970: 0)
        )
    }

    /// 建立訂單，沒有指定的名稱都沒有填寫
    ///
    /// - Parameters:
    ///   - id: 編號
    ///   - customerName: 客戶名稱
    ///   - orderSource: 訂單來源
    ///   - categories: 商品類別
    ///   - paymentMethod: 付款方式
    ///   - reconciliationStatus: 對帳狀態
    ///   - campaignNames: 所屬開團名稱
    /// - Returns: 沒有商品項目與費用的訂單
    func makeOrder(
        _ id: String,
        customerName: String = "Amy",
        orderSource: String = "",
        categories: [String] = [],
        paymentMethod: String = "",
        reconciliationStatus: String = "",
        campaignNames: [String] = []
    ) -> LegacyOrder {
        LegacyOrder(
            OrderRecord(
                order: .fixture(
                    id: id,
                    customer: LedgerCustomer(name: customerName, initials: "", tier: .regular),
                    orderSource: orderSource,
                    categories: categories,
                    paymentMethod: paymentMethod,
                    reconciliationStatus: reconciliationStatus,
                    campaignNames: campaignNames
                )
            )
        )
    }

    /// 建立商品項目
    ///
    /// - Parameters:
    ///   - quantity: 數量
    ///   - unitPrice: 單價
    /// - Returns: 商品項目
    func makeItem(quantity: Int = 1, unitPrice: Decimal = 1) -> LedgerOrderItem {
        LedgerOrderItem(id: UUID(0), name: "Matcha", quantity: quantity, unitPrice: unitPrice)
    }

    /// 建立訂單上的一筆費用
    ///
    /// - Parameters:
    ///   - name: 名稱
    ///   - value: 費率或金額
    /// - Returns: 列舉都有對應值的費用
    func makeFeeEntry(_ name: String, value: Decimal) -> PersistedFeeEntry {
        PersistedFeeEntry(
            name: name,
            calculation: FeeCalculation.rate.rawValue,
            rateBase: FeeRateBase.chargedAmount.rawValue,
            rounding: FeeRounding.unrounded.rawValue,
            value: value,
            origin: FeeEntryOrigin.other.rawValue
        )
    }
}
