//
//  LookupItemRenameTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Testing

@testable import BuyLedger

/// `LookupItemRename` 的單元測試，涵蓋新名稱去除前後空白，以及空白或未變更時不需要改名
struct LookupItemRenameTests {

    /// 驗證新名稱含前後空白或換行時，`normalizedNewName` 只去除前後空白，名稱中間的空白保留
    ///
    /// - Parameter example: 新名稱與預期的正規化結果
    @Test(arguments: [
        TrimmedNameExample(newName: " 新名稱 ", expectedName: "新名稱"),
        TrimmedNameExample(newName: "\n新名稱\t", expectedName: "新名稱"),
        TrimmedNameExample(newName: "  新 名稱  ", expectedName: "新 名稱"),
    ])
    func normalizedNewName_新名稱含前後空白_回傳去除空白後的名稱(example: TrimmedNameExample) {
        // Given
        let rename = LookupItemRename(oldName: "舊名稱", newName: example.newName)

        // When
        let normalizedName = rename.normalizedNewName

        // Then
        #expect(normalizedName == example.expectedName)
    }

    /// 驗證新名稱為空字串或只含空白與換行時，`normalizedNewName` 為 `nil`
    ///
    /// - Parameter newName: 空字串或只含空白與換行的新名稱
    @Test(arguments: ["", "   ", " \n\t "])
    func normalizedNewName_新名稱為空白_回傳nil(newName: String) {
        // Given
        let rename = LookupItemRename(oldName: "舊名稱", newName: newName)

        // When
        let normalizedName = rename.normalizedNewName

        // Then
        #expect(normalizedName == nil)
    }

    /// 驗證新名稱與舊名稱完全相同，或只差前後空白時，`normalizedNewName` 為 `nil`，代表這次改名不需要執行
    ///
    /// - Parameter newName: 去除前後空白後等於舊名稱的新名稱
    @Test(arguments: ["舊名稱", " 舊名稱 ", "\n舊名稱\t"])
    func normalizedNewName_去除空白後與舊名稱相同_回傳nil(newName: String) {
        // Given
        let rename = LookupItemRename(oldName: "舊名稱", newName: newName)

        // When
        let normalizedName = rename.normalizedNewName

        // Then
        #expect(normalizedName == nil)
    }
}

// MARK: - Nested Types

extension LookupItemRenameTests {

    /// 一筆新名稱含前後空白的測試資料
    struct TrimmedNameExample: Sendable {

        /// 傳入的新名稱，含前後空白或換行
        let newName: String

        /// 去除前後空白後預期的名稱
        let expectedName: String
    }
}
