//
//  SharedStoreClosingScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

/// 共用 Store 關閉方式的守門；工廠沒有接上關閉時，離開畫面後讀取不會取消，Store 也不會釋放
struct SharedStoreClosingScanTests {

    /// 驗證每個建立共用 Store 的工廠都把宿主的關閉交給外觀類別
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func unclosedPaths_App原始碼的工廠_全部接上關閉() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger/Features")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let factories = storeFactories(in: sources)
        let paths = unclosedPaths(in: factories)

        // Then
        #expect(!factories.isEmpty)
        #expect(paths == [])
    }

    /// 驗證空的閉包、漏掉參數與註解掉的呼叫都算沒有接上，不建立來源的檔案不檢查
    @Test
    func unclosedPaths_合成原始碼_只列出沒有接上的工廠() {
        // Given
        let sources = [
            "AStoreFactory.swift": "Source(currentState: read, close: { facade.close() })",
            "BStoreFactory.swift": "Source(close: {\n    facade.close()\n})",
            "CStoreFactory.swift": "Source(currentState: read, close: {})",
            "DStoreFactory.swift": "Source(currentState: read)",
            "EView.swift": "SharedStoreSource(close: {})",
        ]

        // When
        let paths = unclosedPaths(in: storeFactories(in: sources))

        // Then
        #expect(paths == ["CStoreFactory.swift", "DStoreFactory.swift"])
    }
}

// MARK: - Private Method

private extension SharedStoreClosingScanTests {

    /// 建立共用 Store 的工廠
    ///
    /// - Parameter sources: 以相對路徑為鍵、去掉註解與字串的原始碼
    /// - Returns: 檔名以 `StoreFactory.swift` 結尾的原始碼
    func storeFactories(in sources: [String: String]) -> [String: String] {
        sources.filter { $0.key.hasSuffix("StoreFactory.swift") }
    }

    /// 沒有把關閉交給外觀類別的工廠
    ///
    /// - Parameter factories: 以相對路徑為鍵的工廠原始碼
    /// - Returns: 依路徑排序的檔案
    func unclosedPaths(in factories: [String: String]) -> [String] {
        factories
            .filter { !$0.value.contains(/close:\s*\{\s*facade\.close\(\)\s*\}/) }
            .keys
            .sorted()
    }
}
