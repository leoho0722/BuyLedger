//
//  ReturnedContentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `ReturnedContent` 的單元測試
struct ReturnedContentTests {

    /// 驗證兩邊的比較結果
    ///
    /// - Parameter comparison: 要比較的兩邊與預期的結果
    @Test(arguments: [
        Comparison(
            testDescription: "都沒有內容",
            primary: ReturnedContent(),
            secondary: ReturnedContent(),
            expected: nil
        ),
        Comparison(
            testDescription: "內容相同",
            primary: ReturnedContent(fields: ["name": .string("甲"), "count": .integer(1)]),
            secondary: ReturnedContent(fields: ["name": .string("甲"), "count": .integer(1)]),
            expected: nil
        ),
        Comparison(
            testDescription: "一個欄位不同",
            primary: ReturnedContent(fields: ["name": .string("甲"), "count": .integer(1)]),
            secondary: ReturnedContent(fields: ["name": .string("甲"), "count": .integer(2)]),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["count"]
            )
        ),
        Comparison(
            testDescription: "清單順序不同",
            primary: ReturnedContent(fields: ["names": .strings(["甲", "乙"])]),
            secondary: ReturnedContent(fields: ["names": .strings(["乙", "甲"])]),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["names"]
            )
        ),
        Comparison(
            testDescription: "看起來相同、Unicode 寫法不同",
            primary: ReturnedContent(fields: ["name": .string("caf\u{E9}")]),
            secondary: ReturnedContent(fields: ["name": .string("cafe\u{301}")]),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["name"]
            )
        ),
        Comparison(
            testDescription: "兩邊各有對方沒有的欄位",
            primary: ReturnedContent(fields: ["name": .string("甲"), "old": .null]),
            secondary: ReturnedContent(fields: ["new": .null, "name": .string("甲")]),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["old", "new"]
            )
        ),
        Comparison(
            testDescription: "結果代碼不同時不列欄位",
            primary: ReturnedContent(fields: ["name": .string("甲")]),
            secondary: ReturnedContent(resultCode: "identifierCollision"),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "identifierCollision",
                fieldNames: []
            )
        ),
        Comparison(
            testDescription: "多筆紀錄相同",
            primary: ReturnedContent(records: [.init(category: "甲"), .init(category: "乙")]),
            secondary: ReturnedContent(records: [.init(category: "甲"), .init(category: "乙")]),
            expected: nil
        ),
        Comparison(
            testDescription: "多筆紀錄只有順序不同",
            primary: ReturnedContent(records: [.init(category: "甲"), .init(category: "乙")]),
            secondary: ReturnedContent(records: [.init(category: "乙"), .init(category: "甲")]),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["name"]
            )
        ),
        Comparison(
            testDescription: "少一筆紀錄",
            primary: ReturnedContent(records: [.init(category: "甲"), .init(category: "乙")]),
            secondary: ReturnedContent(records: [.init(category: "甲")]),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["name"]
            )
        ),
        Comparison(
            testDescription: "一邊沒有任何紀錄",
            primary: ReturnedContent(records: []),
            secondary: ReturnedContent(records: [.init(category: "甲")]),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["name"]
            )
        ),
        Comparison(
            testDescription: "同一筆訂單的付款方式不同",
            primary: ReturnedContent(orders: [
                OrderServiceTestSupport.makeOrder(id: "A1", paymentMethod: "轉帳"),
            ]),
            secondary: ReturnedContent(orders: [
                OrderServiceTestSupport.makeOrder(id: "A1", paymentMethod: "現金"),
            ]),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["paymentMethod"]
            )
        ),
        Comparison(
            testDescription: "接上的內容不同時欄位帶前綴",
            primary: ReturnedContent(fields: ["name": .string("甲")])
                .appending(ReturnedContent(fields: ["name": .string("乙")]), prefix: "orders."),
            secondary: ReturnedContent(fields: ["name": .string("甲")])
                .appending(ReturnedContent(fields: ["name": .string("丙")]), prefix: "orders."),
            expected: ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["orders.name"]
            )
        ),
        Comparison(
            testDescription: "接上內容後保留原本的結果代碼",
            primary: ReturnedContent(resultCode: "unchanged")
                .appending(ReturnedContent(fields: ["name": .string("甲")])),
            secondary: ReturnedContent(fields: ["name": .string("甲")]),
            expected: ReturnedContentDifference(
                primaryCode: "unchanged",
                secondaryCode: "succeeded",
                fieldNames: []
            )
        ),
    ])
    func difference_各種兩邊的內容_指出不同的地方(comparison: Comparison) {
        // When
        let difference = comparison.primary.difference(from: comparison.secondary)

        // Then
        #expect(difference == comparison.expected)
    }
}

// MARK: - Nested Types

extension ReturnedContentTests {

    /// 一組要比較的內容
    struct Comparison: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 主要來源的內容
        let primary: ReturnedContent

        /// 第二個資料庫的內容
        let secondary: ReturnedContent

        /// 預期的差異
        let expected: ReturnedContentDifference?
    }
}
