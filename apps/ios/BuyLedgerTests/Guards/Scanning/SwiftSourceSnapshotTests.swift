//
//  SwiftSourceSnapshotTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Testing

/// `SwiftSourceSnapshot` 的單元測試
struct SwiftSourceSnapshotTests {

    /// 驗證目錄讀不到 Swift 檔案時丟出錯誤，守門測試才不會因為路徑失效而通過
    @Test("目錄沒有 Swift 檔案時丟出錯誤")
    func init_目錄不存在_丟出錯誤() {
        // Given
        let missingPath = "NonexistentSources"

        // When / Then
        #expect(throws: SwiftSourceError.self) {
            try SwiftSourceSnapshot(iosPath: missingPath, process: StrippedSwiftSource.init)
        }
    }
}
