//
//  OrderDetailCostComponentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderDetailCostComponent` 的單元測試，涵蓋種類的對映、標題與色調
struct OrderDetailCostComponentTests {

    /// 驗證四種固定項目與費用項目各對映成一種，識別與金額原樣保留
    @Test("四種固定項目與費用項目逐一對映")
    @MainActor
    func init_共用模組的每個種類_逐一對映() {
        // Given
        let components = [
            makeComponent(
                identifier: "a",
                kind: Shared.OrderDetailCostKind.ItemCost.shared,
                amount: "100"
            ),
            makeComponent(
                identifier: "b",
                kind: Shared.OrderDetailCostKind.DomesticShipping.shared,
                amount: "11"
            ),
            makeComponent(
                identifier: "c",
                kind: Shared.OrderDetailCostKind.InternationalShipping.shared,
                amount: "22"
            ),
            makeComponent(
                identifier: "d",
                kind: Shared.OrderDetailCostKind.ForeignDomesticShipping.shared,
                amount: "33"
            ),
            makeComponent(
                identifier: "e",
                kind: Shared.OrderDetailCostKind.Fee(name: "刷卡手續費", index: 1),
                amount: "1.33"
            ),
        ]

        // When
        let mapped = components.map { OrderDetailCostComponent($0, reader: reader) }

        // Then
        #expect(
            mapped == [
                OrderDetailCostComponent(id: "a", kind: .itemCost, amount: 100),
                OrderDetailCostComponent(id: "b", kind: .domesticShipping, amount: 11),
                OrderDetailCostComponent(id: "c", kind: .internationalShipping, amount: 22),
                OrderDetailCostComponent(id: "d", kind: .foreignDomesticShipping, amount: 33),
                OrderDetailCostComponent(
                    id: "e",
                    kind: .fee(name: "刷卡手續費", index: 1),
                    amount: Decimal(literal: "1.33")
                ),
            ]
        )
    }

    // spectra-scenario: order-fee-items / Fee item colors follow the name order
    /// 驗證固定項目各有自己的色調，費用項目依位置輪流使用橘、藍綠、紫，第四項回到橘
    @Test("費用項目依位置輪流使用橘、藍綠、紫，第四項回到橘")
    func tone_四個費用項目_依位置輪流使用色調() {
        // Given
        let kinds: [OrderDetailCostComponent.Kind] = [
            .itemCost,
            .domesticShipping,
            .internationalShipping,
            .foreignDomesticShipping,
            .fee(name: "手續費1", index: 0),
            .fee(name: "手續費2", index: 1),
            .fee(name: "手續費3", index: 2),
            .fee(name: "手續費10", index: 3),
        ]

        // When
        let tones = kinds.map { OrderDetailCostComponent(id: "id", kind: $0, amount: 1).tone }

        // Then
        #expect(
            tones == [.accent, .indigo, .pink, .yellow, .orange, .teal, .purple, .orange]
        )
    }

    // spectra-scenario: order-fee-items / A fee item named like a fixed segment stays separate
    /// 驗證費用項目和國際運費同名時兩項都保留，識別與色調各自獨立
    @Test("費用項目和國際運費同名時各自獨立")
    @MainActor
    func init_費用與國際運費同名_識別與色調各自獨立() {
        // Given
        let breakdown = Shared.OrderDetailCostBreakdown(
            totalCost: "370",
            components: [
                makeComponent(
                    identifier: "internationalShipping",
                    kind: Shared.OrderDetailCostKind.InternationalShipping.shared,
                    amount: "320"
                ),
                makeComponent(
                    identifier: "fee-國際運費",
                    kind: Shared.OrderDetailCostKind.Fee(name: "國際運費", index: 0),
                    amount: "50"
                ),
            ]
        )

        // When
        let components = OrderDetailCostBreakdown(breakdown, reader: reader).components

        // Then
        let locale = AppLanguage.traditionalChinese.locale
        #expect(components.map { $0.title(locale: locale) } == ["國際運費", "國際運費"])
        #expect(components.map(\.amount) == [320, 50])
        #expect(components.map(\.tone) == [.pink, .orange])
        #expect(Set(components.map(\.id)).count == 2)
    }

    /// 驗證固定項目的標題依語言翻譯，費用名稱原樣顯示，即使和翻譯鍵相同也不翻譯
    ///
    /// - Parameters:
    ///   - language: App 語言
    ///   - expected: 依種類順序的預期標題
    @Test(
        "固定項目的標題依語言翻譯，費用名稱原樣顯示",
        arguments: zip(
            [AppLanguage.traditionalChinese, .english],
            [
                [
                    "商品金額",
                    "國內運費",
                    "國際運費",
                    "外國國內運費",
                    "orders.detail.label.itemCost",
                ],
                [
                    "Item Cost",
                    "Local Shipping",
                    "International Shipping",
                    "Foreign Local Shipping",
                    "orders.detail.label.itemCost",
                ],
            ]
        )
    )
    func title_不同語言_只翻譯固定項目(language: AppLanguage, expected: [String]) {
        // Given
        let kinds: [OrderDetailCostComponent.Kind] = [
            .itemCost,
            .domesticShipping,
            .internationalShipping,
            .foreignDomesticShipping,
            .fee(name: "orders.detail.label.itemCost", index: 0),
        ]

        // When
        let titles = kinds.map {
            OrderDetailCostComponent(id: "id", kind: $0, amount: 1).title(locale: language.locale)
        }

        // Then
        #expect(titles == expected)
    }
}

// MARK: - Nested Types

private extension OrderDetailCostComponentTests {

    /// 共用模組的訂單詳情命名空間
    typealias Shared = SharedPresentation.orderdetail
}

// MARK: - Computed Properties

private extension OrderDetailCostComponentTests {

    /// 讀取以字串交出的金額，讀不懂時記錄測試問題
    @MainActor
    var reader: SharedFieldReader {
        SharedFieldReader(
            screenName: "訂單詳情",
            record: { Issue.record("\($0)") }
        )
    }
}

// MARK: - Private Method

private extension OrderDetailCostComponentTests {

    /// 建立共用模組的成本項目
    ///
    /// - Parameters:
    ///   - identifier: 識別字串
    ///   - kind: 項目的種類
    ///   - amount: 金額的字串
    /// - Returns: 共用模組的成本項目
    func makeComponent(
        identifier: String,
        kind: any Shared.OrderDetailCostKind,
        amount: String
    ) -> Shared.OrderDetailCostComponent {
        Shared.OrderDetailCostComponent(identifier: identifier, kind: kind, amount: amount)
    }
}
