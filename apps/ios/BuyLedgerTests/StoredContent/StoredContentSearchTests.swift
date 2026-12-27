//
//  StoredContentSearchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Security
import Testing

/// `StoredContentSearch` 的單元測試，確認它找得到文字，也不會略過搜尋不到的地方
struct StoredContentSearchTests {

    /// 驗證寫進三個地方的文字都找得到，其他測試的「沒有找到」才有意義
    ///
    /// - Throws: 寫入或搜尋失敗時丟出錯誤
    @Test("寫進三個地方的文字都找得到")
    func locations_寫進三個地方_都找得到() throws {
        // Given
        let text = "text-written-by-storage-search"
        let key = "storage-search-tests"
        let item: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: key,
        ]
        let file = URL.temporaryDirectory.appending(path: "\(key).txt")
        defer {
            SecItemDelete(item as CFDictionary)
            UserDefaults.standard.removeObject(forKey: key)
            try? FileManager.default.removeItem(at: file) // 清理失敗不影響這次的結果
        }
        SecItemDelete(item as CFDictionary)
        let status = SecItemAdd(
            item.merging([kSecValueData: Data(text.utf8)]) { $1 } as CFDictionary,
            nil
        )
        UserDefaults.standard.set(["nested": [text]], forKey: key)
        try Data("prefix \(text) suffix".utf8).write(to: file)

        // When
        let locations = try StoredContentSearch(text: text).locations()

        // Then
        #expect(status == errSecSuccess)
        #expect(
            locations.isSuperset(
                of: [.keychain, .userDefaults, .file(name: "\(key).txt")]
            )
        )
    }

    /// 驗證寫進指定 suite 的文字找得到，使用獨立 suite 的測試才不會漏掉
    ///
    /// - Throws: 搜尋失敗時丟出錯誤
    @Test("寫進指定 suite 的文字找得到")
    func locations_寫進指定的suite_找得到() throws {
        // Given
        let text = "text-written-to-suite"
        let suiteName = "BuyLedgerTests.StoredContentSearchTests.suite"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set(text, forKey: "key")

        // When
        let locations = try StoredContentSearch(text: text, suiteNames: [suiteName]).locations()

        // Then
        #expect(locations.contains(.userDefaults))
    }

    /// 驗證容器內有列不出的資料夾時丟出錯誤，不當成沒有找到
    ///
    /// - Throws: 建立資料夾失敗時丟出錯誤
    @Test("有列不出的資料夾時，搜尋丟出錯誤")
    func locations_有列不出的資料夾_丟出錯誤() throws {
        // Given
        let folder = URL.temporaryDirectory.appending(path: "storage-search-unreadable")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try setPermissions(0o000, of: folder)
        defer {
            // 清理失敗不影響這次的結果
            try? setPermissions(0o700, of: folder)
            try? FileManager.default.removeItem(at: folder)
        }

        // When / Then
        #expect(throws: CocoaError.self) {
            try StoredContentSearch(text: "text-in-unreadable-folder").locations()
        }
    }
}

// MARK: - Private Method

private extension StoredContentSearchTests {

    /// 改變資料夾的權限
    ///
    /// - Parameters:
    ///   - permissions: POSIX 權限
    ///   - folder: 要改變的資料夾
    /// - Throws: 無法改變時丟出錯誤
    func setPermissions(_ permissions: Int, of folder: URL) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: permissions],
            ofItemAtPath: folder.path(percentEncoded: false)
        )
    }
}
