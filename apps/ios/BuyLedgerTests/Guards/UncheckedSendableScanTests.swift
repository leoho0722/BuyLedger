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

    /// 唯一可以包裝 Kotlin 物件的檔案
    private let kotlinReferencePath = "Core/SharedBridge/KotlinReference.swift"

    /// 可以標註 `@unchecked Sendable` 的檔案
    private var allowedPaths: Set<String> {
        [kotlinReferencePath]
    }

    /// 驗證 App 的正式原始碼只有列出的檔案標註 `@unchecked Sendable`
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func uncheckedSendable_App原始碼_只出現在列出的檔案() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try strippedSources(under: root)

        // When
        let paths = uncheckedSendablePaths(in: sources)

        // Then
        #expect(Set(paths) == allowedPaths)
    }

    /// 驗證列出的檔案中，只有 `KotlinReference` 可以用在 Kotlin 物件：其他檔案不可引用共用模組
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func uncheckedSendable_其他列出的檔案_不引用共用模組() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try strippedSources(under: root)

        // When
        let violations = allowedPaths.subtracting([kotlinReferencePath]).filter { path in
            sources[path]?.contains("import BuyLedgerShared") ?? false
        }

        // Then
        #expect(violations.sorted() == [])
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
        ]

        // When
        let paths = uncheckedSendablePaths(in: sources)

        // Then
        #expect(paths == ["A.swift", "B.swift"])
    }
}

// MARK: - Private Method

private extension UncheckedSendableScanTests {

    /// 讀取目錄下的 Swift 檔並去掉註解與字串
    ///
    /// - Parameter root: 遞迴掃描的目錄
    /// - Returns: 以相對路徑為鍵的原始碼
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    func strippedSources(under root: URL) throws -> [String: String] {
        var sources: [String: String] = [:]
        for file in try SwiftSourceFiles.swiftFiles(under: root) {
            var mode = SwiftSourceStripping.StripMode.normal
            sources[SwiftSourceFiles.relativePath(of: file, under: root)] =
                try String(contentsOf: file, encoding: .utf8)
                    .components(separatedBy: "\n")
                    .map { SwiftSourceStripping.stripCommentsAndStrings(from: $0, mode: &mode) }
                    .joined(separator: "\n")
        }
        return sources
    }

    /// 標註 `@unchecked Sendable` 的檔案
    ///
    /// - Parameter sources: 以相對路徑為鍵的原始碼
    /// - Returns: 依路徑排序的檔案
    func uncheckedSendablePaths(in sources: [String: String]) -> [String] {
        sources.filter { $0.value.contains(/@unchecked\s+Sendable\b/) }.keys.sorted()
    }
}
