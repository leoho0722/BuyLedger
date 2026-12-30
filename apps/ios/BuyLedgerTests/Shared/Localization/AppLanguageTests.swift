//
//  AppLanguageTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/23.
//

import Foundation
import Testing

@testable import BuyLedger

/// `AppLanguage` 的單元測試，涵蓋 locale、顯示名稱與持久化值的解析
struct AppLanguageTests {

    // MARK: - Properties

    /// 各語言對應的固定識別字與顯示名稱
    private static let languageCases = [
        LanguageCase(
            language: .traditionalChinese,
            expectedIdentifier: "zh-Hant",
            expectedTitle: "正體中文"
        ),
        LanguageCase(language: .english, expectedIdentifier: "en", expectedTitle: "English"),
    ]

    /// 缺少、空字串、不支援與英文的儲存值
    private static let storedLanguageCases = [
        StoredLanguageCase(
            testDescription: "沒有儲存值",
            storedValue: nil,
            expectedLanguage: .traditionalChinese
        ),
        StoredLanguageCase(
            testDescription: "空字串",
            storedValue: "",
            expectedLanguage: .traditionalChinese
        ),
        StoredLanguageCase(
            testDescription: "不支援的值",
            storedValue: "unsupported",
            expectedLanguage: .traditionalChinese
        ),
        StoredLanguageCase(
            testDescription: "英文值",
            storedValue: "english",
            expectedLanguage: .english
        ),
    ]

    /// 驗證各支援語言的 `localeIdentifier` 固定為 `zh-Hant` 或 `en`
    ///
    /// - Parameter scenario: App 語言與對應的識別字、顯示名稱
    @Test(arguments: Self.languageCases)
    func localeIdentifier_支援的各語言_回傳固定的識別字(scenario: LanguageCase) {
        // Given
        let language = scenario.language

        // When
        let identifier = language.localeIdentifier

        // Then
        #expect(identifier == scenario.expectedIdentifier)
    }

    /// 驗證各支援語言的 `locale` 識別字為 `zh-Hant` 或 `en`
    ///
    /// - Parameter scenario: App 語言與對應的識別字、顯示名稱
    @Test(arguments: Self.languageCases)
    func locale_支援的各語言_回傳對應的地區設定(scenario: LanguageCase) {
        // Given
        let language = scenario.language

        // When
        let locale = language.locale

        // Then
        #expect(locale.identifier == scenario.expectedIdentifier)
    }

    /// 驗證隱私權政策開到 App 語言的段落
    ///
    /// - Parameters:
    ///   - language: App 語言
    ///   - expectedAddress: 應開啟的網址
    @Test(
        arguments: [
            (AppLanguage.traditionalChinese, "https://buyledger.leoho.app/privacy"),
            (.english, "https://buyledger.leoho.app/privacy#en"),
        ]
    )
    func privacyPolicyURL_支援的各語言_開到對應的段落(language: AppLanguage, expectedAddress: String) {
        // Given

        // When
        let address = language.privacyPolicyURL.absoluteString

        // Then
        #expect(address == expectedAddress)
    }

    /// 驗證各支援語言的 `title` 以原文自稱顯示，即「正體中文」與 English
    ///
    /// - Parameter scenario: App 語言與對應的識別字、顯示名稱
    @Test(arguments: Self.languageCases)
    func title_支援的各語言_顯示原文自稱(scenario: LanguageCase) {
        // Given
        let language = scenario.language

        // When
        let title = language.title

        // Then
        #expect(title == scenario.expectedTitle)
    }

    /// 驗證儲存值缺少、為空字串或不受支援時回退正體中文，已知的英文值則保留英文
    ///
    /// - Parameter scenario: 儲存值的輸入情境與預期語言
    @Test(arguments: Self.storedLanguageCases)
    func init_各種儲存值_已知時沿用否則回退正體中文(scenario: StoredLanguageCase) {
        // Given
        let storedValue = scenario.storedValue

        // When
        let language = AppLanguage(storedValue: storedValue)

        // Then
        #expect(language == scenario.expectedLanguage)
    }
}

// MARK: - Nested Types

extension AppLanguageTests {

    /// 語言屬性的輸入與字面預期值
    struct LanguageCase: Sendable {

        /// 受測的 App 語言
        let language: AppLanguage

        /// 預期的地區識別字
        let expectedIdentifier: String

        /// 預期的語言自稱
        let expectedTitle: String
    }

    /// AppLanguage 的持久化輸入情境
    struct StoredLanguageCase: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 此情境的儲存值
        let storedValue: String?

        /// 此情境預期的語言
        let expectedLanguage: AppLanguage
    }
}
