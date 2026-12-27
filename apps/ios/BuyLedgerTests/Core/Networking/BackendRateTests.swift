//
//  BackendRateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `BackendRate` 的單元測試，涵蓋契約定義的匯率寫法
struct BackendRateTests {

    // spectra-scenario: backend-client-access / A rate keeps its exact value
    /// 驗證契約列出可以使用的寫法都讀得出來，數值和文字完全相同
    ///
    /// - Throws: 讀不到契約的樣本，或有寫法讀不出來時丟出錯誤
    @Test
    func init_契約可以使用的寫法_數值和文字相同() throws {
        // Given
        let texts = try makeContractTexts().valid
        try #require(!texts.isEmpty)

        // When
        let values = try texts.map { try decode($0).value }

        // Then
        #expect(values.map { CanonicalDecimal($0).text } == texts.map(removingTrailingZeros))
    }

    // spectra-scenario: backend-client-access / A rate keeps its exact value / rate text
    /// 驗證契約列出不可以使用的寫法都是解析失敗
    ///
    /// - Throws: 讀不到契約的樣本時丟出錯誤
    @Test
    func init_契約不可以使用的寫法_都是解析失敗() throws {
        // Given
        let texts = try makeContractTexts().invalid
        try #require(!texts.isEmpty)

        // When
        let accepted = texts.filter { (try? decode($0)) != nil }

        // Then
        #expect(accepted == [])
    }

    // spectra-scenario: backend-client-access / A rate keeps its exact value / rate text
    /// 驗證整段文字都符合寫法才轉換，不接受只有開頭正確的文字
    ///
    /// - Parameter testCase: 回應中的文字與預期的數值
    @Test(arguments: [
        TextCase(text: "4.7123", expected: "4.7123"),
        TextCase(text: "0.000012", expected: "0.000012"),
        TextCase(text: "4.7abc", expected: nil),
        TextCase(text: "04.7", expected: nil),
        TextCase(text: "+4.7", expected: nil),
        TextCase(text: "1e-5", expected: nil),
        TextCase(text: "0", expected: nil),
        TextCase(text: "", expected: nil),
    ])
    func init_各種寫法_只接受整段都符合的文字(testCase: TextCase) {
        // When
        let value = try? decode(testCase.text).value

        // Then
        #expect(value.map { CanonicalDecimal($0).text } == testCase.expected)
    }
}

// MARK: - Nested Types

extension BackendRateTests {

    /// 一種寫法與預期的數值
    struct TextCase: Sendable {

        /// 回應中的文字
        let text: String

        /// 預期的十進位字串；預期解析失敗時為 `nil`
        let expected: String?
    }

    /// `rate-strings.json` 的內容
    struct ContractTexts: Decodable {

        /// 可以使用的寫法
        let valid: [String]

        /// 不可以使用的寫法
        let invalid: [String]
    }
}

// MARK: - Private Method

private extension BackendRateTests {

    /// 讀取契約列出的寫法
    ///
    /// - Returns: 可以與不可以使用的寫法
    /// - Throws: 讀不到檔案或內容不符時丟出錯誤
    func makeContractTexts() throws -> ContractTexts {
        try JSONDecoder().decode(
            ContractTexts.self,
            from: BackendClientTestSupport.contractSample("rate-strings.json")
        )
    }

    /// 把一段文字當成回應中的匯率讀取
    ///
    /// - Parameter text: 回應中的文字
    /// - Returns: 讀到的匯率
    /// - Throws: 文字不符合寫法時丟出 `DecodingError`
    func decode(_ text: String) throws -> BackendRate {
        try JSONDecoder().decode(BackendRate.self, from: JSONEncoder().encode(text))
    }

    /// 去掉小數尾端的 0，和數值寫回文字的結果比較
    ///
    /// - Parameter text: 契約列出的寫法
    /// - Returns: 沒有多餘的 0 與小數點的文字
    func removingTrailingZeros(_ text: String) -> String {
        text.replacing(/(\.[0-9]*[1-9])0+$|\.0+$/) { match in
            String(match.output.1 ?? "")
        }
    }
}
