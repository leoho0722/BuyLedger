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

/// `OrderDetailFeature` 成本拆解的單元測試，涵蓋成本項目的金額、順序與語意色調
struct OrderDetailFeatureCostTests {

    /// 驗證一般訂單保留商品與三種手續費，排除三種運費
    @Test
    func costComponents_一般訂單_不含運費() {
        // Given
        let order = LedgerOrder.fixture(
            date: TestDependencies.fixedNow,
            itemCost: 100,
            domesticShipping: 11,
            internationalShipping: 22,
            foreignDomesticShipping: 33,
            cardFeeRate: Decimal(1) / 100,
            platformFeeRate: Decimal(5) / 1_000,
            paymentFeeRate: Decimal(2) / 100,
            chargedAmount: 1_010
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // When
        let components = state.costComponents

        // Then
        #expect(
            components.map(\.title.key) == [
                "orders.detail.label.itemCost",
                "orders.detail.label.cardFee",
                "orders.detail.label.platformFee",
                "orders.detail.label.paymentProcessingFee",
            ]
        )
        #expect(components.map(\.value) == [100, Decimal(101) / 10, 6, Decimal(202) / 10])
        #expect(components.map(\.tone) == [.accent, .orange, .teal, .purple])
    }

    /// 驗證金額與費率為零或負值時，所有成本項目都不出現在拆解清單
    ///
    /// - Parameter value: 零或負的測試金額與費率
    @Test(arguments: [Decimal(0), Decimal(-1)])
    func costComponents_非正值項目_全部篩掉(value: Decimal) {
        // Given
        let order = LedgerOrder.fixture(
            date: TestDependencies.fixedNow,
            itemCost: value,
            domesticShipping: value,
            internationalShipping: value,
            foreignDomesticShipping: value,
            cardFeeRate: value,
            platformFeeRate: value,
            paymentFeeRate: value,
            chargedAmount: 1,
            isCashOnDelivery: true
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

    /// 驗證零值項目被篩掉，金額僅 0.01 的極小正值仍保留，並保留各自的標題與色調
    @Test
    func costComponents_零值與極小正值混合_只保留正值() {
        // Given
        let order = LedgerOrder.fixture(
            date: TestDependencies.fixedNow,
            itemCost: Decimal(1) / 100,
            internationalShipping: Decimal(1) / 100,
            paymentFeeRate: Decimal(1) / 100,
            chargedAmount: 1,
            isCashOnDelivery: true
        )
        let state = OrderDetailFeature.State(
            orderID: order.id,
            orders: SharedReader(value: [order])
        )

        // When
        let components = state.costComponents

        // Then
        #expect(
            components.map(\.title.key) == [
                "orders.detail.label.itemCost",
                "orders.detail.label.paymentProcessingFee",
                "orders.detail.label.internationalShipping",
            ]
        )
        #expect(components.map(\.value) == [Decimal(1) / 100, Decimal(1) / 100, Decimal(1) / 100])
        #expect(components.map(\.tone) == [.accent, .purple, .pink])
    }

    /// 驗證成本標題 key 經 AppLanguage 解析成兩種語言的既有目錄文字
    ///
    /// - Parameter scenario: 測試語言與對應的預期翻譯
    @Test(arguments: [
        CostTitleLocalizationCase(language: .traditionalChinese, expected: "國內運費"),
        CostTitleLocalizationCase(language: .english, expected: "Local Shipping"),
    ])
    func costComponentTitle_不同語言_解析既有成本翻譯(scenario: CostTitleLocalizationCase) {
        // Given
        let component = OrderDetailFeature.State.CostComponent(
            title: "orders.detail.label.localShipping",
            value: 1,
            tone: .indigo
        )

        // When
        let title = scenario.language.resolve(component.title)

        // Then
        #expect(title == scenario.expected)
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
