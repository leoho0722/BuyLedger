//
//  CanonicalDecimalTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CanonicalDecimal` 的單元測試，涵蓋正規化寫法、語系與嚴格讀取
struct CanonicalDecimalTests {

    // spectra-scenario: financial-formula-parity / Converting decimal values
    // spectra-scenario: financial-formula-parity / Converting decimal values / canonical decimal strings
    // spectra-scenario: kmp-shared-module / Normalising the canonical examples in Kotlin and Swift
    // spectra-scenario: kmp-shared-module / Normalising the canonical examples in Kotlin and Swift / shared normalisation results
    /// 驗證數值寫成正規化字串：去掉尾端的 0，零與負零都是 `0`
    ///
    /// - Parameters:
    ///   - source: 數值的原始寫法
    ///   - expected: 預期的正規化字串
    /// - Throws: 原始寫法無法讀取時拋出錯誤
    @Test(arguments: [
        ("100.00", "100"),
        ("-0.50", "-0.5"),
        ("0.000", "0"),
        ("-0", "0"),
        ("1234567.891", "1234567.891"),
        ("0.0001", "0.0001"),
        ("999999999999.0001", "999999999999.0001"),
    ])
    func text_各種寫法的數值_輸出正規化字串(source: String, expected: String) throws {
        // Given
        let decimal = try CanonicalDecimal(parsing: source)

        // When
        let text = decimal.text

        // Then
        #expect(text == expected)
    }

    // spectra-scenario: financial-formula-parity / Locale does not affect the conversion
    /// 驗證以不同語系的寫法輸入同一組數值，寫出的字串完全相同
    ///
    /// - Parameter localeIdentifier: 輸入寫法所屬的語系
    /// - Throws: 語系沒有小數點，或數值無法讀取時拋出錯誤
    @Test(arguments: ["en_US_POSIX", "zh_Hant_TW", "de_DE"])
    func text_不同語系的寫法_輸出相同字串(localeIdentifier: String) throws {
        // Given
        let locale = Locale(identifier: localeIdentifier)
        let separator = try #require(locale.decimalSeparator)
        let localizedTexts = ["100\(separator)00", "-0\(separator)50", "1234567\(separator)891"]

        // When
        let texts = try localizedTexts.map {
            CanonicalDecimal(try #require(Decimal(string: $0, locale: locale))).text
        }

        // Then
        #expect(texts == ["100", "-0.5", "1234567.891"])
    }

    // spectra-scenario: financial-formula-parity / Reading a string that is not a canonical decimal
    // spectra-scenario: kmp-shared-module / Normalising the canonical examples in Kotlin and Swift
    // spectra-scenario: kmp-shared-module / Normalising the canonical examples in Kotlin and Swift / shared normalisation results
    /// 驗證整個字串不是十進位數字，或有效數字超過 38 位時讀取失敗，不回傳能表示的部分
    ///
    /// - Parameter text: 不符合格式的字串
    @Test(arguments: [
        "1,5",
        "12abc",
        "-",
        ".5",
        "5.",
        "1e3",
        " 1",
        "1 ",
        "+1",
        "１",
        "",
        "123456789012345678901234567890.123456789",
        "1.2.3",
        "--1",
        "1-",
        "1\u{301}",
        "-.5",
    ])
    func initParsing_不完整的十進位字串_讀取失敗(text: String) {
        // Given
        var actualError: CanonicalDecimalError?

        // When
        do throws(CanonicalDecimalError) {
            _ = try CanonicalDecimal(parsing: text)
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == .malformed(text))
    }

    /// 驗證有效數字剛好 38 位時讀得出來，開頭的 0 不計入
    ///
    /// - Parameter digits: 38 位有效數字，可能另外有開頭的 0
    /// - Throws: 數值無法讀取時拋出錯誤
    @Test(arguments: [
        "12345678901234567890123456789012345678",
        "00012345678901234567890123456789012345678",
        "-0.00012345678901234567890123456789012345678",
    ])
    func initParsing_有效數字剛好38位_讀得出完整的數值(digits: String) throws {
        // When
        let decimal = try CanonicalDecimal(parsing: digits)

        // Then
        #expect(decimal.text.hasSuffix("12345678901234567890123456789012345678"))
        #expect(decimal.text.hasPrefix("-") == digits.hasPrefix("-"))
    }

    /// 驗證整數與小數位數不含負號與小數點
    ///
    /// - Throws: 測試的數值無法讀取時拋出錯誤
    @Test
    func digitCounts_負數與小數_不計負號與小數點() throws {
        // Given
        let decimal = try CanonicalDecimal(parsing: "-1234.0367")

        // When
        let counts = [decimal.integerDigitCount, decimal.fractionDigitCount]

        // Then
        #expect(counts == [4, 4])
    }

    /// 驗證寫進 JSON 的是字串，讀回後數值不變
    ///
    /// - Throws: 寫出或讀回 JSON 失敗時拋出錯誤
    @Test
    func codable_寫出再讀回_以字串保存且數值不變() throws {
        // Given
        let decimals: [CanonicalDecimal] = ["0.0367", "-12.5"]

        // When
        let data = try JSONEncoder().encode(decimals)
        let restored = try JSONDecoder().decode([CanonicalDecimal].self, from: data)

        // Then
        #expect(String(decoding: data, as: UTF8.self) == #"["0.0367","-12.5"]"#)
        #expect(restored == decimals)
    }
}
