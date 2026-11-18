//
//  LookupCatalogTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/8/1.
//

import Testing

@testable import BuyLedger

/// `LookupCatalog` 的單元測試，涵蓋付款方式旗標查詢與逐種類替換規則
struct LookupCatalogTests {

    // MARK: - Properties

    /// 只含銀行匯款旗標的付款方式旗標
    private static let bankTransferFlags = PaymentMethodFlags(
        isCardless: false,
        isBankTransfer: true,
        isCashOnDelivery: false
    )

    /// 只含無卡旗標的付款方式旗標
    private static let cardlessFlags = PaymentMethodFlags(
        isCardless: true,
        isBankTransfer: false,
        isCashOnDelivery: false
    )

    /// 規格範例表列出的三種付款方式旗標查詢情境
    private static let paymentMethodFlagLookupExamples: [PaymentMethodFlagLookupExample] = [
        PaymentMethodFlagLookupExample(
            entries: [
                PaymentMethodInfo(name: "匯款", flags: Self.bankTransferFlags),
                PaymentMethodInfo(name: "匯款", flags: Self.cardlessFlags),
            ],
            name: "匯款",
            expectedFlags: Self.bankTransferFlags
        ),
        PaymentMethodFlagLookupExample(
            entries: [PaymentMethodInfo(name: "信用卡", flags: .none)],
            name: "信用卡",
            expectedFlags: .none
        ),
        PaymentMethodFlagLookupExample(
            entries: [PaymentMethodInfo(name: "信用卡", flags: .none)],
            name: "orders.list.label.cashDelivery",
            expectedFlags: .none
        ),
    ]

    /// 四種主檔各自替換時的預期結果，只有指定種類更新，其餘清單保留舊值
    private static let replaceItemsScenarios: [ReplaceItemsScenario] = [
        ReplaceItemsScenario(
            kind: .orderSource,
            expectedOrderSources: ["新來源"],
            expectedCategories: ["舊分類"],
            expectedPaymentMethods: [PaymentMethodInfo(name: "舊付款", flags: .none)],
            expectedReconciliationStatuses: ["舊狀態"]
        ),
        ReplaceItemsScenario(
            kind: .category,
            expectedOrderSources: ["舊來源"],
            expectedCategories: ["新分類"],
            expectedPaymentMethods: [PaymentMethodInfo(name: "舊付款", flags: .none)],
            expectedReconciliationStatuses: ["舊狀態"]
        ),
        ReplaceItemsScenario(
            kind: .paymentMethod,
            expectedOrderSources: ["舊來源"],
            expectedCategories: ["舊分類"],
            expectedPaymentMethods: [PaymentMethodInfo(name: "新付款", flags: .none)],
            expectedReconciliationStatuses: ["舊狀態"]
        ),
        ReplaceItemsScenario(
            kind: .reconciliationStatus,
            expectedOrderSources: ["舊來源"],
            expectedCategories: ["舊分類"],
            expectedPaymentMethods: [PaymentMethodInfo(name: "舊付款", flags: .none)],
            expectedReconciliationStatuses: ["新狀態"]
        ),
    ]

    /// 驗證目錄包含重複名稱時，`paymentMethodFlags(named:)` 回傳第一筆同名項目的旗標
    ///
    /// - Parameter example: 目錄內容、查詢名稱與預期旗標
    @Test(arguments: LookupCatalogTests.paymentMethodFlagLookupExamples)
    func paymentMethodFlags_重複名稱_採用第一筆的旗標(example: PaymentMethodFlagLookupExample) {
        // Given
        let catalog = LookupCatalog(paymentMethods: example.entries)

        // When
        let flags = catalog.paymentMethodFlags(named: example.name)

        // Then
        #expect(flags == example.expectedFlags)
    }

    /// 驗證原目錄與新目錄都有四種主檔項目時，`replaceItems(of:from:)` 只替換指定種類，其餘清單保留舊值
    ///
    /// - Parameter scenario: 要替換的目錄種類與替換後四種清單的預期值
    @Test(arguments: LookupCatalogTests.replaceItemsScenarios)
    func replaceItems_指定種類_只更新該種類(scenario: ReplaceItemsScenario) {
        // Given
        var catalog = LookupCatalog(
            orderSources: ["舊來源"],
            categories: ["舊分類"],
            paymentMethods: [PaymentMethodInfo(name: "舊付款", flags: .none)],
            reconciliationStatuses: ["舊狀態"]
        )
        let fetchedCatalog = LookupCatalog(
            orderSources: ["新來源"],
            categories: ["新分類"],
            paymentMethods: [PaymentMethodInfo(name: "新付款", flags: .none)],
            reconciliationStatuses: ["新狀態"]
        )

        // When
        catalog.replaceItems(of: scenario.kind, from: fetchedCatalog)

        // Then
        #expect(catalog.orderSources == scenario.expectedOrderSources)
        #expect(catalog.categories == scenario.expectedCategories)
        #expect(catalog.paymentMethods == scenario.expectedPaymentMethods)
        #expect(catalog.reconciliationStatuses == scenario.expectedReconciliationStatuses)
    }
}

// MARK: - Nested Types

extension LookupCatalogTests {

    /// 一筆付款方式旗標查詢測試資料
    struct PaymentMethodFlagLookupExample: Sendable {

        /// 目錄內的付款方式項目
        let entries: [PaymentMethodInfo]

        /// 查詢用的付款方式名稱
        let name: String

        /// 預期的付款方式旗標
        let expectedFlags: PaymentMethodFlags
    }

    /// 一組要替換的目錄種類與替換後四種清單的預期值
    struct ReplaceItemsScenario: Sendable {

        /// 要替換的目錄種類
        let kind: LookupCatalogKind

        /// 替換後的訂單來源清單
        let expectedOrderSources: [String]

        /// 替換後的商品類別清單
        let expectedCategories: [String]

        /// 替換後的付款方式清單
        let expectedPaymentMethods: [PaymentMethodInfo]

        /// 替換後的對帳狀態清單
        let expectedReconciliationStatuses: [String]
    }
}
