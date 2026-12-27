//
//  OrderDateSectionTitleFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderDateSectionTitleFormatStyle` 與區段標題內容對映的單元測試
@MainActor
struct OrderDateSectionTitleFormatStyleTests {

    /// 驗證今天與昨天顯示相對日期，同年顯示月日與星期，其他年份顯示年月日，都依 App 語言顯示
    ///
    /// - Parameter scenario: 標題內容、App 語言的 locale 與逐字的標題
    @Test("相對日期、同年與其他年份的標題", arguments: TitleScenario.all)
    func format_各種標題內容_依語言顯示(scenario: TitleScenario) {
        // Given
        let style = OrderDateSectionTitleFormatStyle(
            timeZone: TimeZone(identifier: "Asia/Taipei"),
            locale: Locale(identifier: scenario.localeIdentifier)
        )

        // When
        let text = style.format(scenario.title)

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證英文的日期標題寫出英文月份與日期，不含中文字
    @Test("英文的日期標題使用英文月份")
    func format_英文語系_使用英文月份() {
        // Given
        let style = OrderDateSectionTitleFormatStyle(
            timeZone: TimeZone(identifier: "Asia/Taipei"),
            locale: Locale(identifier: "en")
        )

        // When
        let sameYear = style.format(.sameYear(Date(timeIntervalSince1970: 1_777_305_600)))
        let otherYear = style.format(.otherYear(Date(timeIntervalSince1970: 1_767_110_400)))

        // Then
        #expect(sameYear.contains("April 28"))
        #expect(otherYear.contains("December 31"))
        #expect(otherYear.contains("2025"))
        #expect((sameYear + otherYear).unicodeScalars.allSatisfy { !$0.properties.isIdeographic })
    }

    // spectra-scenario: app-localization / An order near midnight is titled with the day it is grouped under
    /// 驗證當天的起始時刻以分組採用的時區換算成日期，不使用裝置的時區
    @Test("日期以分組採用的時區換算")
    func format_不同時區_顯示該時區的日期() {
        // Given
        let day = OrderDateSectionTitle.sameYear(Date(timeIntervalSince1970: 1_777_305_600))
        let locale = Locale(identifier: "zh-Hant")

        // When
        let texts = ["Asia/Taipei", "UTC"].map {
            OrderDateSectionTitleFormatStyle(timeZone: TimeZone(identifier: $0), locale: locale)
                .format(day)
        }

        // Then
        #expect(texts == ["4月28日週二", "4月27日週一"])
    }

    /// 驗證系統不認得時區時，有日期的標題顯示空值符號，相對日期照常顯示
    @Test("沒有時區時有日期的標題顯示空值符號")
    func format_沒有時區_有日期的標題顯示空值符號() {
        // Given
        let style = OrderDateSectionTitleFormatStyle(
            timeZone: nil,
            locale: Locale(identifier: "zh-Hant")
        )
        let day = Date(timeIntervalSince1970: 1_777_305_600)
        let titles: [OrderDateSectionTitle] = [.today, .yesterday, .sameYear(day), .otherYear(day)]

        // When
        let texts = titles.map { style.format($0) }

        // Then
        #expect(texts == ["今天", "昨天", "—", "—"])
    }

    /// 驗證共用模組的每種區段各對映成一種標題內容，有日期的帶入當天的起始時刻
    @Test("共用模組的每種區段逐一對映")
    func init_共用模組的每種區段_逐一對映() {
        // Given
        let day = Date(timeIntervalSince1970: 1_777_305_600)
        let kinds: [SharedPresentation.orderlist.OrderListSectionKind] = [
            .TODAY,
            .YESTERDAY,
            .SAME_YEAR,
            .OTHER_YEAR,
        ]

        // When
        let titles = kinds.map { OrderDateSectionTitle($0, dayStart: day) }

        // Then
        #expect(titles == [.today, .yesterday, .sameYear(day), .otherYear(day)])
        #expect(
            kinds.count == SharedPresentation.orderlist.OrderListSectionKind.allCases.count
        )
    }
}

// MARK: - Nested Types

extension OrderDateSectionTitleFormatStyleTests {

    /// 區段標題的情境
    struct TitleScenario: Sendable {

        /// 標題內容
        let title: OrderDateSectionTitle

        /// App 語言的 locale
        let localeIdentifier: String

        /// 逐字的標題
        let expected: String
    }
}

// MARK: - Computed Properties

extension OrderDateSectionTitleFormatStyleTests.TitleScenario {

    /// 相對日期在兩種語言的標題，以及 2026-04-28 與 2025-12-31 (台北) 的正體中文標題
    static var all: [Self] {
        let sameYear = OrderDateSectionTitle.sameYear(Date(timeIntervalSince1970: 1_777_305_600))
        let otherYear = OrderDateSectionTitle.otherYear(Date(timeIntervalSince1970: 1_767_110_400))
        return [
            Self(title: .today, localeIdentifier: "zh-Hant", expected: "今天"),
            Self(title: .yesterday, localeIdentifier: "zh-Hant", expected: "昨天"),
            Self(title: sameYear, localeIdentifier: "zh-Hant", expected: "4月28日週二"),
            Self(title: otherYear, localeIdentifier: "zh-Hant", expected: "2025年12月31日"),
            Self(title: .today, localeIdentifier: "en", expected: "Today"),
            Self(title: .yesterday, localeIdentifier: "en", expected: "Yesterday"),
        ]
    }
}
