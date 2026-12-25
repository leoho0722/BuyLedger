//
//  OrderSearchSubtotalParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 訂單清單的搜尋文字與各項商品的小計
struct OrderSearchSubtotalParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "order-search-subtotal"

    /// 名稱要涵蓋全形、變音符號與大小寫規則特殊的字母
    let allowsAnyText = true
}

// MARK: - Nested Types

extension OrderSearchSubtotalParity {

    /// 案例輸入
    struct Input: Codable {

        /// 要計算的訂單
        var order: ParityOrder
    }

    /// 案例結果
    struct Expected: Codable {

        /// 訂單清單搜尋用的文字
        var searchableText: String

        /// 每項商品的小計，依商品順序
        var subtotals: [CanonicalDecimal]
    }
}

// MARK: - ParitySubjectProtocol

extension OrderSearchSubtotalParity: ParitySubjectProtocol {

    /// 搜尋涵蓋的欄位、空的欄位、大小寫規則與小計的位數上限
    var cases: [ParityCase<Input>] {
        [
            ParityCase(name: "every searchable field", input: Input(order: everyField)),
            ParityCase(name: "empty fields", input: Input(order: emptyFields)),
            ParityCase(
                name: "empty category and item name",
                input: Input(
                    order: ParityOrder(
                        id: "A0001",
                        items: [ParityOrder.Item(name: "", quantity: 0, unitPrice: 5)],
                        categories: [""]
                    )
                )
            ),
            ParityCase(name: "special lowercase rules", input: Input(order: specialLetters)),
            ParityCase(name: "large and negative subtotals", input: Input(order: subtotalLimits)),
        ]
    }

    /// 取得搜尋文字與每項商品的小計
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 搜尋文字與小計
    func evaluate(_ input: Input) -> Expected {
        let order = input.order.ledgerOrder
        return Expected(
            searchableText: order.searchableText,
            subtotals: order.items.map { CanonicalDecimal($0.subtotal) }
        )
    }
}

// MARK: - Private Method

private extension OrderSearchSubtotalParity {

    /// 每個欄位都有不同內容；付款方式與開團不列入搜尋
    var everyField: ParityOrder {
        ParityOrder(
            id: "BL-A1",
            customer: ParityOrder.Customer(name: "Amy Chen", initials: "AC"),
            currency: "JPY",
            items: [
                ParityOrder.Item(name: "Tote Bag", quantity: 3, unitPrice: "12.345"),
                ParityOrder.Item(name: "Cap", quantity: 1, unitPrice: 0),
            ],
            orderSource: "Shop",
            categories: ["Snacks", "Tea"],
            paymentMethod: "Card",
            campaignNames: ["Spring"]
        )
    }

    /// 名稱、縮寫與訂單來源是空字串，沒有類別與商品；空字串一樣占一格
    var emptyFields: ParityOrder {
        ParityOrder(
            id: "a1",
            customer: ParityOrder.Customer(name: "", initials: ""),
            orderSource: ""
        )
    }

    /// 全形、變音符號、同一個字的兩種 Unicode 寫法，以及轉成小寫時規則特殊的字母
    var specialLetters: ParityOrder {
        ParityOrder(
            id: "A0002",
            customer: ParityOrder.Customer(name: "ＡＢＣ É Straße"),
            items: [
                ParityOrder.Item(name: "帽子"),
                ParityOrder.Item(name: "\u{30AC}"),
                ParityOrder.Item(name: "\u{304B}\u{3099}"),
                ParityOrder.Item(name: "ΟΔΟΣ ΣΑ ς"),
            ],
            orderSource: "İstanbul",
            categories: ["ΟΔΟΣ"]
        )
    }

    /// 接近位數上限的小計與負的單價
    var subtotalLimits: ParityOrder {
        ParityOrder(
            id: "A0003",
            items: [
                ParityOrder.Item(quantity: 1_000_000, unitPrice: "999999999999.99999"),
                ParityOrder.Item(quantity: 2, unitPrice: "-1.5"),
            ]
        )
    }
}
