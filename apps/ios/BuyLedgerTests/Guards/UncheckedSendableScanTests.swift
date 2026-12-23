//
//  UncheckedSendableScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

/// 標註 `@unchecked Sendable` 的型別守門；編譯器不再檢查這些型別，只有列出的檔案可以使用
struct UncheckedSendableScanTests {

    // MARK: - Properties

    /// 可以標註 `@unchecked Sendable` 的檔案；增加時要確認新的檔案不引用共用模組
    ///
    /// Kotlin 物件只由 `KotlinReference` 包裝
    private let allowedPaths: Set = ["Core/SharedBridge/KotlinReference.swift"]

    /// 驗證 App 的正式原始碼只有列出的檔案標註 `@unchecked Sendable`
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func uncheckedSendable_App原始碼_只出現在列出的檔案() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = uncheckedSendablePaths(in: sources)

        // Then
        #expect(Set(paths) == allowedPaths)
    }

    /// 驗證換行與多餘空白都算標註，註解與名稱相近的寫法不算
    @Test
    func uncheckedSendablePaths_合成原始碼_只列出真正的標註() {
        // Given
        let sources = [
            "A.swift": "final class Box: @unchecked Sendable {}",
            "B.swift": "extension Box: @unchecked\n    Sendable {}",
            "C.swift": "final class Box: Sendable {}",
            "D.swift": "struct Box: @uncheckedSendable {}",
            "E.swift": "struct Box: @unchecked SendableBox {}",
        ]

        // When
        let paths = uncheckedSendablePaths(in: sources)

        // Then
        #expect(paths == ["A.swift", "B.swift"])
    }
}

// MARK: - Private Method

private extension UncheckedSendableScanTests {

    /// 標註 `@unchecked Sendable` 的檔案
    ///
    /// - Parameter sources: 以相對路徑為鍵的原始碼
    /// - Returns: 依路徑排序的檔案
    func uncheckedSendablePaths(in sources: [String: String]) -> [String] {
        sources.filter { $0.value.contains(/@unchecked\s+Sendable(?![A-Za-z0-9_])/) }.keys.sorted()
    }
}
