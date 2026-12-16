//
//  OrderDetailFeatureCostTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/7.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderDetailFeature` 成本拆解的單元測試，涵蓋成本項目的金額、順序、標題與語意色調
struct OrderDetailFeatureCostTests {

    /// 驗證含三種運費與兩筆費用的訂單，依成本明細列出商品成本、三種運費與依名稱排序的費用，各有自己的色調
    @Test
    func costComponents_含三種運費與兩筆費用_依明細列出各區塊與色調() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 100,
            domesticShipping: 11,
            internationalShipping: 22,
            foreignDomesticShipping: 33,
            chargedAmount: 1_010,
            feeEntries: [
                OrderFeeEntry(
                    name: "刷卡手續費",
                    calculation: .rate,
                    rateBase: .foreignCardPayment,
                    rounding: .unrounded,
                    value: Decimal.literal("0.01"),
                    origin: .other
                ),
                OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30),
            ]
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // 刷卡手續費以國外刷卡支付金額 133 (商品成本 100 加來源國當地運費 33) 計算為 1.33

        // When
        let components = state.costComponents

        // Then
        #expect(
            components.map(\.kind) == [
                .itemCost,
                .domesticShipping,
                .internationalShipping,
                .foreignDomesticShipping,
                .fee(name: "包材費"),
                .fee(name: "刷卡手續費"),
            ]
        )
        #expect(
            components.map(\.title) == [
                .catalog("orders.detail.label.itemCost"),
                .catalog("orders.detail.label.localShipping"),
                .catalog("orders.detail.label.internationalShipping"),
                .catalog("orders.detail.label.foreignLocalShipping"),
                .verbatim("包材費"),
                .verbatim("刷卡手續費"),
            ]
        )
        #expect(components.map(\.value) == [100, 11, 22, 33, 30, Decimal.literal("1.33")])
        #expect(components.map(\.tone) == [.accent, .indigo, .pink, .yellow, .orange, .teal])
    }

    // spectra-scenario: order-fee-items / Fee item colors follow the name order
    /// 驗證四個費用項目依名稱順序輪流為橘、藍綠、紫，第四個回到橘，商品成本與三種運費維持強調、靛、粉紅、黃
    @Test
    func costComponents_四個費用項目_依名稱順序輪流使用橘藍綠紫再橘() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 100,
            domesticShipping: 11,
            internationalShipping: 22,
            foreignDomesticShipping: 33,
            feeEntries: [
                OrderFeeEntry.fixture(name: "手續費10", calculation: .fixedAmount, value: 10),
                OrderFeeEntry.fixture(name: "手續費2", calculation: .fixedAmount, value: 2),
                OrderFeeEntry.fixture(name: "手續費3", calculation: .fixedAmount, value: 3),
                OrderFeeEntry.fixture(name: "手續費1", calculation: .fixedAmount, value: 1),
            ]
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // 名稱中的數字依數值排序，順序為手續費 1、2、3、10

        // When
        let components = state.costComponents

        // Then
        #expect(
            components.map(\.title) == [
                .catalog("orders.detail.label.itemCost"),
                .catalog("orders.detail.label.localShipping"),
                .catalog("orders.detail.label.internationalShipping"),
                .catalog("orders.detail.label.foreignLocalShipping"),
                .verbatim("手續費1"),
                .verbatim("手續費2"),
                .verbatim("手續費3"),
                .verbatim("手續費10"),
            ]
        )
        #expect(
            components.map(\.tone) == [
                .accent, .indigo, .pink, .yellow, .orange, .teal, .purple, .orange,
            ]
        )
    }

    // spectra-scenario: order-fee-items / A fee item named like a fixed segment stays separate
    /// 驗證費用項目與國際運費同名「國際運費」時兩塊都保留，各有自己的識別、標題與色調，金額 320 與 50
    @Test
    func costComponents_費用項目與國際運費同名_兩塊都在且識別與色調各自獨立() {
        // Given
        let order = LedgerOrder.fixture(
            internationalShipping: 320,
            feeEntries: [OrderFeeEntry.fixture(name: "國際運費", calculation: .fixedAmount, value: 50)]
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // When
        let components = state.costComponents

        // Then
        #expect(components.map(\.kind) == [.internationalShipping, .fee(name: "國際運費")])
        #expect(
            components.map(\.title) == [
                .catalog("orders.detail.label.internationalShipping"),
                .verbatim("國際運費"),
            ]
        )
        #expect(components.map(\.value) == [320, 50])
        #expect(components.map(\.tone) == [.pink, .orange])
        #expect(Set(components.map(\.id)).count == 2)
    }

    /// 驗證費用項目的名稱與商品成本的 catalog key 相同時，標題仍是原樣顯示的使用者資料，識別也與固定區塊不同
    @Test
    func costComponents_費用名稱等於catalogKey_標題原樣顯示不查翻譯() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 100,
            feeEntries: [
                OrderFeeEntry.fixture(
                    name: "orders.detail.label.itemCost",
                    calculation: .fixedAmount,
                    value: 5
                ),
            ]
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // When
        let components = state.costComponents

        // Then
        #expect(
            components.map(\.title) == [
                .catalog("orders.detail.label.itemCost"),
                .verbatim("orders.detail.label.itemCost"),
            ]
        )
        #expect(Set(components.map(\.id)).count == 2)
    }

    /// 驗證任何付款方式的訂單，三種運費都列出，貨到付款旗標不影響成本圖表
    ///
    /// - Parameter isCashOnDelivery: 訂單是否為貨到付款
    @Test(arguments: [true, false])
    func costComponents_任何付款方式的訂單_三種運費都列出(isCashOnDelivery: Bool) {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 100,
            domesticShipping: 11,
            internationalShipping: 22,
            foreignDomesticShipping: 33,
            chargedAmount: 1_000,
            isCashOnDelivery: isCashOnDelivery
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // When
        let components = state.costComponents

        // Then
        #expect(
            components.map(\.kind) == [
                .itemCost,
                .domesticShipping,
                .internationalShipping,
                .foreignDomesticShipping,
            ]
        )
        #expect(components.map(\.value) == [100, 11, 22, 33])
    }

    /// 驗證金額為零或負值時，商品成本、三種運費與費用都不出現在拆解清單
    ///
    /// - Parameter value: 零或負的測試金額
    @Test(arguments: [Decimal(0), Decimal(-1)])
    func costComponents_非正值項目_全部篩掉(value: Decimal) {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: value,
            domesticShipping: value,
            internationalShipping: value,
            foreignDomesticShipping: value,
            chargedAmount: 1,
            isCashOnDelivery: true,
            feeEntries: [
                OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: value),
            ]
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // When
        let components = state.costComponents

        // Then
        #expect(components.isEmpty)
    }

    /// 驗證零值項目被篩掉，金額僅 0.01 的極小正值仍保留，金額為零的費用不出現
    @Test
    func costComponents_零值與極小正值混合_只保留正值() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: Decimal.literal("0.01"),
            internationalShipping: Decimal.literal("0.01"),
            chargedAmount: 1,
            isCashOnDelivery: true,
            feeEntries: [
                OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 0),
                OrderFeeEntry.fixture(
                    name: "金流手續費",
                    calculation: .fixedAmount,
                    value: Decimal.literal("0.01")
                ),
            ]
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // When
        let components = state.costComponents

        // Then
        #expect(
            components.map(\.kind) == [
                .itemCost,
                .internationalShipping,
                .fee(name: "金流手續費"),
            ]
        )
        #expect(
            components.map(\.value) == [
                Decimal.literal("0.01"),
                Decimal.literal("0.01"),
                Decimal.literal("0.01"),
            ]
        )
        #expect(components.map(\.tone) == [.accent, .pink, .orange])
    }

    /// 驗證固定區塊的標題 key 經 AppLanguage 解析成兩種語言的既有目錄文字
    ///
    /// - Parameter scenario: 測試語言與對應的預期翻譯
    /// - Throws: 取不到國內運費區塊時由 `#require` 丟出
    @Test(arguments: [
        CostTitleLocalizationCase(language: .traditionalChinese, expected: "國內運費"),
        CostTitleLocalizationCase(language: .english, expected: "Local Shipping"),
    ])
    func costComponentTitle_不同語言_解析既有成本翻譯(scenario: CostTitleLocalizationCase) throws {
        // Given
        let order = LedgerOrder.fixture(domesticShipping: 1)
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )
        let component = try #require(state.costComponents.first)
        guard case .catalog(let resource) = component.title else {
            Issue.record("國內運費的標題應是 catalog key")
            return
        }

        // When
        let resolvedTitle = scenario.language.resolve(resource)

        // Then
        #expect(resolvedTitle == scenario.expected)
    }
}

// MARK: - Nested Types

extension OrderDetailFeatureCostTests {

    /// 成本標題本地化測試使用的語言與預期文字
    struct CostTitleLocalizationCase: Sendable {

        /// 測試使用的 App 語言
        let language: AppLanguage

        /// 該語言的目錄翻譯
        let expected: String
    }
}
