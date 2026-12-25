//
//  StagedPhotoFileNameTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `StagedPhotoFileName` 的單元測試，涵蓋寫入與還原
struct StagedPhotoFileNameTests {

    /// 驗證含連字號的識別碼寫進檔名後可以原樣還原
    ///
    /// - Throws: 檔名無法還原時由 `#require` 丟出
    @Test("檔名可以還原成識別碼與雜湊")
    func init_寫好的檔名_還原識別碼與雜湊() throws {
        // Given
        let hash = Data("照片".utf8).sha256
        let fileName = StagedPhotoFileName(
            id: "00000000-0000-0000-0000-000000000001",
            sha256: hash
        )

        // When
        let restored = try #require(StagedPhotoFileName(text: fileName.text))

        // Then
        #expect(fileName.text == "00000000-0000-0000-0000-000000000001-\(hash)")
        #expect(restored == fileName)
    }

    /// 驗證缺少識別碼、雜湊長度不對或含有大寫字母的檔名都不接受
    ///
    /// - Parameter text: 格式不符的檔名
    @Test(
        "格式不符的檔名無法還原",
        arguments: [
            "",
            "P1",
            "P1-abc",
            "-\(String(repeating: "a", count: 64))",
            String(repeating: "a", count: 64),
            "P1-\(String(repeating: "A", count: 64))",
            "P1-\(String(repeating: "a", count: 65))",
        ]
    )
    func init_格式不符_無法還原(text: String) {
        // Given / When
        let fileName = StagedPhotoFileName(text: text)

        // Then
        #expect(fileName == nil)
    }
}
