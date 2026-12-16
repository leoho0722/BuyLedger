//
//  OrderEditFeatureDisplayTextTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/6.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditFeature.State` 顯示文字的單元測試，守住數量、幣別標題、完整訂購時間與手續費輸入說明
struct OrderEditFeatureDisplayTextTests {

    /// 驗證商品數量在中英文都保留原本標籤、空格與數字
    ///
    /// - Parameter testCase: 數量、語言與字面值預期文字
    @Test(arguments: [
        QuantityDisplayCase(quantity: 1, localeIdentifier: "zh-Hant-TW", expected: "數量 1"),
        QuantityDisplayCase(quantity: 3, localeIdentifier: "zh-Hant-TW", expected: "數量 3"),
        QuantityDisplayCase(quantity: 1, localeIdentifier: "en-US", expected: "Quantity 1"),
        QuantityDisplayCase(quantity: 3, localeIdentifier: "en-US", expected: "Quantity 3"),
    ])
    func itemQuantityDisplayText_語言與數量不同_保留標籤和數字(testCase: QuantityDisplayCase) {
        // Given
        let state = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        let locale = Locale(identifier: testCase.localeIdentifier)

        // When
        let resource = state.itemQuantityDisplayText(testCase.quantity)

        // Then
        #expect(resource.key == "orders.detail.label.quantity")
        #expect(AppLanguage.resolve(resource, locale: locale) == testCase.expected)
    }

    /// 驗證商品明細標題依語言翻譯，並原樣帶入草稿幣別與半形括號
    ///
    /// - Parameter testCase: 幣別、語言與字面值預期標題
    @Test(arguments: [
        ItemDetailsTitleCase(
            currency: .twd,
            localeIdentifier: "zh-Hant-TW",
            expected: "商品明細 (TWD)"
        ),
        ItemDetailsTitleCase(
            currency: CurrencyCode(rawValue: "USD"),
            localeIdentifier: "zh-Hant-TW",
            expected: "商品明細 (USD)"
        ),
        ItemDetailsTitleCase(
            currency: .twd,
            localeIdentifier: "en-US",
            expected: "Item Details (TWD)"
        ),
        ItemDetailsTitleCase(
            currency: CurrencyCode(rawValue: "USD"),
            localeIdentifier: "en-US",
            expected: "Item Details (USD)"
        ),
    ])
    func itemDetailsTitle_語言與草稿幣別不同_保留標題和幣別(testCase: ItemDetailsTitleCase) {
        // Given
        var state = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        state.draft.currency = testCase.currency
        let locale = Locale(identifier: testCase.localeIdentifier)

        // When
        let resource = state.itemDetailsTitle()

        // Then
        #expect(resource.key == "orders.edit.label.itemDetailsCurrency")
        #expect(AppLanguage.resolve(resource, locale: locale) == testCase.expected)
    }

    /// 驗證訂購日期說明使用固定的本地化鍵，兩種語言的完整文字都帶入注入行事曆東十四區的 2026/04/26 14:30:00
    ///
    /// - Parameter testCase: 語言與字面值預期日期說明
    /// - Throws: 時區或指定訂單時間無法建立時由 `#require` 丟出
    @Test(arguments: [
        OrderDateTimestampCase(
            localeIdentifier: "zh-Hant-TW",
            expected: "訂購日期：2026/04/26 14:30:00"
        ),
        OrderDateTimestampCase(
            localeIdentifier: "en-US",
            expected: "Order Date: 2026/04/26 14:30:00"
        ),
    ])
    func orderDateTimestampText_注入東十四區行事曆_顯示當地訂單時間(testCase: OrderDateTimestampCase) throws {
        // Given
        var calendar = TestEnvironment.fixedCalendar()
        calendar.timeZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
        let components = DateComponents(
            year: 2026,
            month: 4,
            day: 26,
            hour: 14,
            minute: 30,
            second: 0
        )
        let date = try #require(calendar.date(from: components))
        let state = OrderEditFeature.State(
            original: LedgerOrder.fixture(date: date),
            id: UUID(0),
            options: OrderEditOptions(calendar: calendar),
            currentDate: TestEnvironment.fixedNow
        )
        let locale = Locale(identifier: testCase.localeIdentifier)

        // When
        let resource = state.orderDateTimestampText(locale: locale)

        // Then
        #expect(resource.key == "orders.edit.label.orderDateTimestamp")
        #expect(AppLanguage.resolve(resource, locale: locale) == testCase.expected)
    }

    // spectra-scenario: app-localization / Fee input hint formats every number in code
    // spectra-scenario: app-localization / Fee input hint formats every number in code / Fee input hint text per language
    /// 驗證手續費輸入說明使用固定的本地化鍵，兩種語言的完整文字都帶入範例 1.5、1.5%、下限 0% 與上限 100%
    ///
    /// - Parameter testCase: App 語言與字面值預期說明
    @Test(arguments: [
        FeeRateMessageCase(
            language: .traditionalChinese,
            expected: "輸入百分比例如 1.5 表示 1.5%；超出 0% ~ 100% 範圍會自動限制。"
        ),
        FeeRateMessageCase(
            language: .english,
            expected: "Enter 1.5 for 1.5%. Values outside 0% ~ 100% are automatically limited."
        ),
    ])
    func feeRateInputMessage_各語言_顯示相符說明(testCase: FeeRateMessageCase) {
        // Given
        let state = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        let locale = testCase.language.locale

        // When
        let message = state.feeRateInputMessage(locale: locale)

        // Then
        #expect(message.key == "orders.edit.message.feeRateInputNotice")
        #expect(AppLanguage.resolve(message, locale: locale) == testCase.expected)
    }
}

// MARK: - Nested Types

extension OrderEditFeatureDisplayTextTests {

    /// 商品數量顯示文字的輸入與預期結果
    struct QuantityDisplayCase: Sendable {

        /// 商品數量
        let quantity: Int

        /// 畫面套用的語言與地區
        let localeIdentifier: String

        /// 含標籤與數量的預期文字
        let expected: String
    }

    /// 商品明細標題的輸入與預期結果
    struct ItemDetailsTitleCase: Sendable {

        /// 草稿目前使用的幣別
        let currency: CurrencyCode

        /// 畫面套用的語言與地區
        let localeIdentifier: String

        /// 含標籤與幣別的預期標題
        let expected: String
    }

    /// 訂購日期說明的語言與預期結果
    struct OrderDateTimestampCase: Sendable {

        /// 畫面套用的語言與地區
        let localeIdentifier: String

        /// 含標籤與完整時間戳的預期文字
        let expected: String
    }

    /// 手續費輸入說明的語言與預期結果
    struct FeeRateMessageCase: Sendable {

        /// 說明使用的 App 語言
        let language: AppLanguage

        /// 預期的完整說明文字
        let expected: String
    }
}
