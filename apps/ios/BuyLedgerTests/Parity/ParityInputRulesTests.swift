//
//  ParityInputRulesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Testing

/// `ParityInputRules` 的單元測試，涵蓋位數上限、名稱字元與只差大小寫的名稱
struct ParityInputRulesTests {

    /// 驗證位數在上限內、名稱只有英數與空白時沒有違反
    @Test
    func violations_位數與名稱都符合_沒有違反() {
        // Given
        let input = ParityJSON.object([
            "amount": .string("-999999999999.9999"),
            "name": .string("Item 10"),
            "nowEpochMillis": .number(1_700_000_000_000),
            "timeZone": .string("America/Los_Angeles"),
        ])

        // When
        let violations = ParityInputRules().violations(in: input)

        // Then
        #expect(violations.isEmpty)
    }

    /// 驗證小數超過五位、整數超過十二位，或沒有寫成正規化字串時列為違反
    @Test
    func violations_超過位數或未正規化的數字_逐項列出() {
        // Given
        let input = ParityJSON.object([
            "amounts": .array([
                .string("0.000001"),
                .string("1000000000000"),
                .string("1.50"),
            ]),
        ])

        // When
        let violations = ParityInputRules().violations(in: input)

        // Then
        #expect(violations == [
            "amounts「0.000001」超過位數上限",
            "amounts「1.50」不是正規化寫法",
            "amounts「1000000000000」超過位數上限",
        ])
    }

    /// 驗證名稱含中文或標點、識別欄位含中文，以及同一案例有只差大小寫的名稱時列為違反
    @Test
    func violations_會隨語系改變排序的名稱_逐項列出() {
        // Given
        let input = ParityJSON.object([
            "categories": .array([.string("tea"), .string("Tea")]),
            "customerName": .string("小明"),
            "id": .string("order-1"),
            "notes": .string("備註"),
            "orderSource": .string("Shop-1"),
        ])

        // When
        let violations = ParityInputRules().violations(in: input)

        // Then
        #expect(violations == [
            "customerName「小明」含英數與空白以外的字元",
            "notes「備註」含 ASCII 與全形空白以外的字元",
            "orderSource「Shop-1」含英數與空白以外的字元",
            "只差大小寫的名稱：Tea、tea",
        ])
    }

    /// 驗證備註含半形空格、Tab、換行與全形空白，對帳狀態頭尾只有半形空格時沒有違反
    @Test
    func violations_備註含各種空白_沒有違反() {
        // Given
        let input = ParityJSON.object([
            "notes": .string("\u{3000} first\t\n\u{3000}"),
            "reconciliationStatus": .string(" Checked "),
        ])

        // When
        let violations = ParityInputRules().violations(in: input)

        // Then
        #expect(violations.isEmpty)
    }

    /// 驗證備註含全形空白以外的非 ASCII 字元時列為違反，訊息說明全形空白可以使用
    @Test
    func violations_備註含全形空白以外的非ASCII字元_逐項列出() {
        // Given
        let input = ParityJSON.object([
            "notes": .array([.string("備註\u{3000}"), .string("\u{FF21}")]),
        ])

        // When
        let violations = ParityInputRules().violations(in: input)

        // Then
        #expect(violations == [
            "notes「備註\u{3000}」含 ASCII 與全形空白以外的字元",
            "notes「\u{FF21}」含 ASCII 與全形空白以外的字元",
        ])
    }

    /// 驗證全形空白出現在備註以外的識別欄位或名稱欄位時列為違反
    @Test
    func violations_全形空白出現在備註以外的欄位_逐項列出() {
        // Given
        let input = ParityJSON.object([
            "id": .string("a\u{3000}"),
            "reconciliationStatus": .string("Done\u{3000}"),
            "customerName": .string("Amy\t"),
        ])

        // When
        let violations = ParityInputRules().violations(in: input)

        // Then
        #expect(violations == [
            "customerName「Amy\t」含英數與空白以外的字元",
            "id「a\u{3000}」含 ASCII 以外的字元",
            "reconciliationStatus「Done\u{3000}」含英數與空白以外的字元",
        ])
    }

    /// 驗證不限制文字時只檢查數字，中文名稱與只差大小寫的名稱都可以使用
    @Test
    func violations_不限制文字_只檢查數字() {
        // Given
        let input = ParityJSON.object([
            "amount": .string("1.50"),
            "categories": .array([.string("tea"), .string("Tea"), .string("零食")]),
            "notes": .string("備註\u{1}"),
        ])

        // When
        let violations = ParityInputRules().violations(in: input, allowsAnyText: true)

        // Then
        #expect(violations == ["amount「1.50」不是正規化寫法"])
    }
}
