//
//  IdeographicCommaListFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `IdeographicCommaListFormatStyle` 的單元測試
struct IdeographicCommaListFormatStyleTests {

    /// 驗證略過空白時，項目前後空白先修剪、空項目不顯示，其餘依原順序以頓號串接，沒有有效項目為空字串
    ///
    /// - Parameter scenario: 要串接的項目與預期文字
    // spectra-scenario: order-row-summary / Category absent / category rendering by value
    @Test(arguments: [
        ListCase(names: ["服飾"], expected: "服飾"),
        ListCase(names: ["服飾", "美妝"], expected: "服飾、美妝"),
        ListCase(names: [" 服飾 ", "", "   ", "美妝"], expected: "服飾、美妝"),
        ListCase(names: [], expected: ""),
        ListCase(names: ["   "], expected: ""),
    ])
    func ideographicCommaList_略過空白_修剪後以頓號串接(scenario: ListCase) {
        // Given
        let names = scenario.names

        // When
        let text = names.formatted(.ideographicCommaList(omitsBlank: true))

        // Then
        #expect(text == scenario.expected)
    }

    // spectra-scenario: test-guard-effectiveness / Merged order categories are joined without a pixel snapshot
    // spectra-scenario: test-guard-effectiveness / Merged order categories are joined without a pixel snapshot / category text
    /// 驗證不略過空白時，項目依原順序與原內容以頓號串接，空字串與前後空白原樣保留，空陣列為空字串
    ///
    /// - Parameter scenario: 要串接的項目與預期文字
    @Test(arguments: [
        ListCase(names: ["服飾"], expected: "服飾"),
        ListCase(names: ["服飾", "美妝"], expected: "服飾、美妝"),
        ListCase(names: [" 服飾 ", "", "美妝"], expected: " 服飾 、、美妝"),
        ListCase(names: [], expected: ""),
    ])
    func ideographicCommaList_不略過空白_原樣以頓號串接(scenario: ListCase) {
        // Given
        let names = scenario.names

        // When
        let text = names.formatted(.ideographicCommaList(omitsBlank: false))

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension IdeographicCommaListFormatStyleTests {

    /// 一組項目與預期串接文字的測試案例
    struct ListCase: Sendable {

        /// 要串接的項目，空陣列代表沒有項目
        let names: [String]

        /// 預期的串接文字
        let expected: String
    }
}
