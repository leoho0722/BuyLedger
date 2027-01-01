//
//  OrderEditDisplayTextTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// 訂單表單顯示文字的單元測試，守住開團、數量、幣別標題、完整訂購時間、費用數值與費率輸入說明
struct OrderEditDisplayTextTests {

    /// 驗證沒有開團時是未歸團，已選的開團原樣以頓號串接，和本地化鍵相同的名稱也不翻譯
    ///
    /// - Parameters:
    ///   - names: 訂單的開團
    ///   - expected: 預期的呈現資料
    @Test(
        "開團名稱原樣串接，沒有開團時是未歸團",
        arguments: zip(
            [[], ["三月日本團", "四月韓國團"], ["orders.detail.label.unassigned"]],
            [
                OrderEditEditor.CampaignsDisplayText.unassigned,
                .names("三月日本團、四月韓國團"),
                .names("orders.detail.label.unassigned"),
            ]
        )
    )
    func campaignsDisplayText_各種開團_原樣呈現名稱(
        names: [String],
        expected: OrderEditEditor.CampaignsDisplayText
    ) {
        // Given
        var editor = OrderEditEditor.sample
        editor.form.campaignNames = names

        // When
        let display = editor.campaignsDisplayText

        // Then
        #expect(display == expected)
    }

    /// 驗證商品數量在中英文都保留原本標籤、空格與數字
    ///
    /// - Parameter testCase: 數量、語言與字面值預期文字
    /// - Throws: 沒有數量文字時由 `#require` 丟出
    @Test("商品數量保留標籤與數字", arguments: [
        QuantityCase(quantity: 1, localeIdentifier: "zh-Hant-TW", expected: "數量 1"),
        QuantityCase(quantity: 3, localeIdentifier: "zh-Hant-TW", expected: "數量 3"),
        QuantityCase(quantity: 1, localeIdentifier: "en-US", expected: "Quantity 1"),
        QuantityCase(quantity: 3, localeIdentifier: "en-US", expected: "Quantity 3"),
    ])
    func quantityText_語言與數量不同_保留標籤和數字(testCase: QuantityCase) throws {
        // Given
        let item = OrderEditItem(
            id: "item-1",
            name: "面膜",
            quantity: testCase.quantity,
            unitPrice: 0
        )
        let locale = Locale(identifier: testCase.localeIdentifier)

        // When
        let resource = try #require(item.quantityText)

        // Then
        #expect(resource.key == "orders.detail.label.quantity")
        #expect(AppLanguage(locale: locale).resolve(resource) == testCase.expected)
    }

    /// 驗證商品明細標題依語言翻譯，並原樣帶入草稿幣別與半形括號
    ///
    /// - Parameter testCase: 幣別、語言與字面值預期標題
    @Test("商品明細標題帶入幣別", arguments: [
        ItemDetailsTitleCase(
            currencyCode: "TWD",
            localeIdentifier: "zh-Hant-TW",
            expected: "商品明細 (TWD)"
        ),
        ItemDetailsTitleCase(
            currencyCode: "USD",
            localeIdentifier: "zh-Hant-TW",
            expected: "商品明細 (USD)"
        ),
        ItemDetailsTitleCase(
            currencyCode: "TWD",
            localeIdentifier: "en-US",
            expected: "Item Details (TWD)"
        ),
        ItemDetailsTitleCase(
            currencyCode: "USD",
            localeIdentifier: "en-US",
            expected: "Item Details (USD)"
        ),
    ])
    func itemDetailsTitle_語言與草稿幣別不同_保留標題和幣別(testCase: ItemDetailsTitleCase) {
        // Given
        var editor = OrderEditEditor.sample
        editor.form.currencyCode = testCase.currencyCode
        let locale = Locale(identifier: testCase.localeIdentifier)

        // When
        let resource = editor.itemDetailsTitle

        // Then
        #expect(resource.key == "orders.edit.label.itemDetailsCurrency")
        #expect(AppLanguage(locale: locale).resolve(resource) == testCase.expected)
    }

    // spectra-scenario: app-localization / The order editor shows the timestamp in the environment's time zone
    /// 驗證訂購日期說明使用畫面的時區，兩種語言都帶入東十四區的 2026/04/26 14:30:00
    ///
    /// - Parameters:
    ///   - localeIdentifier: 畫面套用的語言與地區
    ///   - expected: 含標籤與完整時間戳的預期文字
    /// - Throws: 時區無法建立時由 `#require` 丟出
    @Test(
        "訂購日期說明使用畫面的時區",
        arguments: zip(
            ["zh-Hant-TW", "en-US"],
            ["訂購日期：2026/04/26 14:30:00", "Order Date: 2026/04/26 14:30:00"]
        )
    )
    func orderDateTimestampText_東十四區_顯示當地訂單時間(
        localeIdentifier: String,
        expected: String
    ) throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
        let locale = Locale(identifier: localeIdentifier)
        var editor = OrderEditEditor.sample
        // UTC 的 2026/04/26 00:30:00
        editor.form.date = Date(timeIntervalSince1970: 1_777_163_400)

        // When
        let resource = editor.orderDateTimestampText(timeZone: timeZone, locale: locale)

        // Then
        #expect(resource.key == "orders.edit.label.orderDateTimestamp")
        #expect(AppLanguage(locale: locale).resolve(resource) == expected)
    }

    /// 驗證衝突畫面的費用：比例顯示百分比最多兩位小數，固定金額顯示新台幣，讀不懂時是「—」
    ///
    /// - Parameter testCase: 計算方式、數值與預期文字
    @Test("費用依計算方式顯示百分比或新台幣", arguments: [
        FeeValueCase(calculation: .rate, value: 5, expected: "5%"),
        FeeValueCase(calculation: .rate, value: Decimal(literal: "4.56"), expected: "4.56%"),
        FeeValueCase(calculation: .fixedAmount, value: 1_200, expected: "$1,200"),
        FeeValueCase(calculation: .rate, value: nil, expected: "—"),
        FeeValueCase(calculation: .fixedAmount, value: nil, expected: "—"),
    ])
    func valueText_兩種計算方式_顯示各自的單位(testCase: FeeValueCase) {
        // Given
        let fee = OrderEditFee(
            name: "平台手續費",
            calculation: testCase.calculation,
            value: testCase.value
        )

        // When
        let text = fee.valueText(locale: Locale(identifier: "zh_TW"))

        // Then
        #expect(text == testCase.expected)
    }

    // spectra-scenario: app-localization / Fee input hint formats every number in code
    // spectra-scenario: app-localization / Fee input hint formats every number in code / Fee input hint text per language
    /// 驗證費率輸入說明在兩種語言都帶入範例 1.5、1.5%、下限 0% 與上限 100%
    ///
    /// - Parameters:
    ///   - language: 說明使用的 App 語言
    ///   - expected: 預期的完整說明文字
    @Test(
        "費率輸入說明的數字由程式格式化",
        arguments: zip(
            [AppLanguage.traditionalChinese, .english],
            [
                "輸入百分比例如 1.5 表示 1.5%；超出 0% ~ 100% 範圍會自動限制。",
                "Enter 1.5 for 1.5%. Values outside 0% ~ 100% are automatically limited.",
            ]
        )
    )
    @MainActor
    func message_各語言_顯示相符說明(language: AppLanguage, expected: String) {
        // Given
        let notice = OrderEditFeeRateNotice()

        // When
        let message = notice.message(locale: language.locale)

        // Then
        #expect(message.key == "orders.edit.message.feeRateInputNotice")
        #expect(AppLanguage(locale: language.locale).resolve(message) == expected)
    }
}

// MARK: - Nested Types

extension OrderEditDisplayTextTests {

    /// 商品數量顯示文字的輸入與預期結果
    struct QuantityCase: Sendable {

        /// 商品數量
        let quantity: Int

        /// 畫面套用的語言與地區
        let localeIdentifier: String

        /// 含標籤與數量的預期文字
        let expected: String
    }

    /// 商品明細標題的輸入與預期結果
    struct ItemDetailsTitleCase: Sendable {

        /// 草稿目前使用的幣別代碼
        let currencyCode: String

        /// 畫面套用的語言與地區
        let localeIdentifier: String

        /// 含標籤與幣別的預期標題
        let expected: String
    }

    /// 費用數值的輸入與預期結果
    struct FeeValueCase: Sendable {

        /// 計算方式
        let calculation: FeeCalculation

        /// 輸入欄的數值；讀不懂時為 `nil`
        let value: Decimal?

        /// 預期的完整文字
        let expected: String
    }
}
