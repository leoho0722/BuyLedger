//
//  TestFileItem.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation
import Testing

/// 測試要改權限、讀出內容或刪除的一個檔案或目錄
struct TestFileItem {

    // MARK: - Properties

    /// 檔案或目錄的位置
    private let url: URL

    // MARK: - Init

    /// 指定讀寫的對象
    ///
    /// - Parameter url: 檔案或目錄的位置
    init(url: URL) {
        self.url = url
    }
}

// MARK: - Internal Method

extension TestFileItem {

    /// 改變檔案或目錄的存取權限
    ///
    /// - Parameter permissions: POSIX 權限
    /// - Throws: 權限無法修改時丟出底層檔案錯誤
    func setPermissions(_ permissions: Int) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: permissions],
            ofItemAtPath: url.path
        )
    }

    /// 讀出檔案內的 JSON 物件
    ///
    /// - Returns: 檔案內的物件
    /// - Throws: 讀檔、解析失敗或內容不是物件時丟出錯誤
    func readObject() throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        let object = try JSONSerialization.jsonObject(with: data)
        return try #require(object as? [String: Any])
    }

    /// 刪除檔案或目錄；刪不掉時記錄測試失敗
    func remove() {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            Issue.record("無法清除測試的暫存檔案：\(error.localizedDescription)")
        }
    }
}
