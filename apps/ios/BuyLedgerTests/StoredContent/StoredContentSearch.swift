//
//  StoredContentSearch.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Security

/// 在 App 保存內容的地方搜尋一段文字，確認它沒有被寫下來
struct StoredContentSearch {

    // MARK: - Properties

    /// 要搜尋的文字
    let text: String

    /// 標準 UserDefaults 以外也要搜尋的 suite
    var suiteNames: [String] = []
}

// MARK: - Nested Types

extension StoredContentSearch {

    /// 找到文字的地方
    enum Location: Hashable {

        /// Keychain 項目
        case keychain

        /// UserDefaults 的鍵或值
        case userDefaults

        /// App 容器內的檔案
        ///
        /// - Parameter name: 檔案名稱
        case file(name: String)
    }

    /// 搜尋無法完成的原因
    enum SearchError: Error {

        /// 讀不到 Keychain
        ///
        /// - Parameter status: Keychain 回報的狀態碼
        case keychainUnavailable(status: OSStatus)

        /// 無法列出容器內的檔案
        case containerUnavailable
    }
}

// MARK: - Internal Method

extension StoredContentSearch {

    /// 搜尋 Keychain、UserDefaults 與 App 容器內的每一個檔案
    ///
    /// - Returns: 找到文字的地方；沒有找到時是空的
    /// - Throws: 有任何一處無法搜尋時丟出錯誤，不當成沒有找到
    func locations() throws -> Set<Location> {
        var locations = try filesContainingText()
        if try isInKeychain() {
            locations.insert(.keychain)
        }
        let suites = suiteNames.compactMap(UserDefaults.init(suiteName:))
        let defaults = [UserDefaults.standard] + suites
        if defaults.contains(where: { contains($0.dictionaryRepresentation()) }) {
            locations.insert(.userDefaults)
        }
        return locations
    }
}

// MARK: - Private Method

private extension StoredContentSearch {

    /// 檢查一個值是否含有要搜尋的文字
    ///
    /// - Parameter value: 屬性清單的值、Keychain 的屬性或檔案內容
    /// - Returns: 是否含有文字
    func contains(_ value: Any) -> Bool {
        switch value {
        case let data as Data:
            return data.range(of: Data(text.utf8)) != nil

        case let values as [Any]:
            return values.contains(where: contains)

        case let values as [String: Any]:
            return values.keys.contains { $0.contains(text) }
                || values.values.contains(where: contains)

        default:
            return String(describing: value).contains(text)
        }
    }

    /// 檢查 App 讀得到的 Keychain 項目
    ///
    /// - Returns: 有沒有項目的屬性或內容含有文字
    /// - Throws: 讀不到 Keychain 時丟出 `SearchError.keychainUnavailable(status:)`
    func isInKeychain() throws -> Bool {
        for itemClass in [kSecClassGenericPassword, kSecClassInternetPassword, kSecClassKey] {
            let items = try copyMatching([
                kSecClass: itemClass,
                kSecAttrSynchronizable: kSecAttrSynchronizableAny,
                kSecMatchLimit: kSecMatchLimitAll,
                kSecReturnAttributes: true,
                kSecReturnPersistentRef: true,
            ]) as? [[String: Any]] ?? []
            for item in items {
                if contains(item) {
                    return true
                }
                // 一次取回全部項目時不能同時要求內容，逐項讀取
                guard let reference = item[kSecValuePersistentRef as String] else {
                    continue
                }
                let content = try copyMatching([
                    kSecValuePersistentRef: reference,
                    kSecReturnData: true,
                ])
                if let content, contains(content) {
                    return true
                }
            }
        }
        return false
    }

    /// 查詢 Keychain
    ///
    /// - Parameter query: 查詢條件
    /// - Returns: 查詢結果；沒有符合的項目時為 `nil`
    /// - Throws: 讀不到 Keychain 時丟出 `SearchError.keychainUnavailable(status:)`
    func copyMatching(_ query: [CFString: Any]) throws -> Any? {
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            return result

        case errSecItemNotFound:
            return nil

        default:
            throw SearchError.keychainUnavailable(status: status)
        }
    }

    /// 檢查 App 容器內的每一個檔案
    ///
    /// - Returns: 含有文字的檔案
    /// - Throws: 列不出資料夾或讀不到檔案時丟出錯誤
    func filesContainingText() throws -> Set<Location> {
        var listingError: (any Error)?
        let files = FileManager.default.enumerator(
            at: URL(filePath: NSHomeDirectory(), directoryHint: .isDirectory),
            includingPropertiesForKeys: [.isRegularFileKey]
        ) { _, error in
            // 沒有指定處理方式時會略過列不出的資料夾，裡面的檔案就沒有檢查到
            if isMissingFile(error) {
                return true
            }
            listingError = error
            return false
        }
        guard let files else {
            throw SearchError.containerUnavailable
        }
        var locations: Set<Location> = []
        for case let file as URL in files {
            do {
                if try containsText(in: file) {
                    locations.insert(.file(name: file.lastPathComponent))
                }
            } catch where isMissingFile(error) {
                continue // 列出之後才被系統移除，已經不在裝置上
            }
        }
        if let listingError {
            throw listingError
        }
        return locations
    }

    /// 檢查一個檔案的內容；資料夾與其他特殊檔案沒有內容可以檢查
    ///
    /// - Parameter file: 檔案的位置
    /// - Returns: 內容是否含有文字
    /// - Throws: 讀不到檔案時丟出錯誤
    func containsText(in file: URL) throws -> Bool {
        guard try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            return false
        }
        return contains(try Data(contentsOf: file, options: .mappedIfSafe))
    }

    /// 檢查錯誤是不是檔案已經不存在
    ///
    /// - Parameter error: 列出或讀取檔案時的錯誤
    /// - Returns: 是否為檔案不存在
    func isMissingFile(_ error: any Error) -> Bool {
        let code = (error as? CocoaError)?.code
        return code == .fileReadNoSuchFile || code == .fileNoSuchFile
    }
}
