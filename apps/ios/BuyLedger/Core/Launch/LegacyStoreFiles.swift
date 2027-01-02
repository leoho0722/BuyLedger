//
//  LegacyStoreFiles.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation
import OSLog

/// 舊版 App 留在 Application Support 的檔案清單；只比對第一層的名稱，其他檔案都不算
struct LegacyStoreFiles: Sendable {

    // MARK: - Properties

    /// 放這些檔案的目錄，正式 App 是 Application Support
    let rootDirectory: URL

    /// 刪除一個檔案或整個目錄
    private let removeItem: RemoveItem

    /// 記下刪除失敗，內容不含路徑與錯誤的訊息
    private let logWarning: LogWarning

    /// 名稱固定的檔案
    private let fileNames: Set = [
        "BuyLedger.store",
        "BuyLedger.store-wal",
        "BuyLedger.store-shm",
        "default.store",
        "default.store-wal",
        "default.store-shm",
        "BuyLedger-migration-state.json",
        "BuyLedger-migration-sequence.json",
    ]

    /// 名稱固定的目錄
    private let directoryNames: Set = [
        ".BuyLedger_SUPPORT",
        ".default_SUPPORT",
        "MigrationBackups",
    ]

    // MARK: - Init

    /// 指定要比對的目錄
    ///
    /// - Parameters:
    ///   - rootDirectory: 放這些檔案的目錄
    ///   - removeItem: 刪除一個檔案或整個目錄
    ///   - logWarning: 記下刪除失敗
    init(
        rootDirectory: URL,
        removeItem: @escaping RemoveItem = { try FileManager.default.removeItem(at: $0) },
        logWarning: @escaping LogWarning = {
            AppLogger.persistence.error("\($0, privacy: .public)")
        }
    ) {
        self.rootDirectory = rootDirectory
        self.removeItem = removeItem
        self.logWarning = logWarning
    }
}

// MARK: - Nested Types

extension LegacyStoreFiles {

    /// 刪除一個檔案或整個目錄
    typealias RemoveItem = @Sendable (URL) throws -> Void

    /// 記下一則警告
    typealias LogWarning = @Sendable (String) -> Void
}

// MARK: - Computed Properties

extension LegacyStoreFiles {

    /// 是否可能有清單上的檔案；列不出目錄的內容時當成有，才不會誤認成第一次使用
    var mayExist: Bool {
        do {
            return try !findItems().isEmpty
        } catch {
            return true
        }
    }
}

// MARK: - Internal Method

extension LegacyStoreFiles {

    /// 尋找清單上的檔案與目錄
    ///
    /// - Returns: 依名稱排序的項目；目錄還不存在時是空的
    /// - Throws: 列不出目錄的內容，或讀不到項目的種類時丟出錯誤
    func findItems() throws -> [URL] {
        let items: [URL]
        do {
            items = try FileManager.default.contentsOfDirectory(
                at: rootDirectory,
                includingPropertiesForKeys: [.isDirectoryKey]
            )
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
        return try items
            .filter { item in
                let isDirectory = try item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory
                return isListed(item.lastPathComponent, isDirectory: isDirectory ?? false)
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// 刪除清單上的檔案與目錄；某一項失敗時記下原因並繼續，下次啟動會再試
    func removeItems() {
        do {
            for item in try findItems() {
                remove(item)
            }
        } catch {
            logWarning("列不出舊版留下的檔案：\(describe(error))")
        }
    }
}

// MARK: - Private Method

private extension LegacyStoreFiles {

    /// 刪除一項，失敗時只記下原因
    ///
    /// - Parameter item: 清單上的檔案或目錄
    func remove(_ item: URL) {
        do {
            try removeItem(item)
        } catch {
            logWarning("沒有刪除舊版留下的檔案：\(describe(error))")
        }
    }

    /// 錯誤的種類，不含可能帶有路徑的訊息
    ///
    /// - Parameter error: 存取檔案的錯誤
    /// - Returns: 錯誤的 `domain` 與 `code`
    func describe(_ error: any Error) -> String {
        let error = error as NSError
        return "\(error.domain) \(error.code)"
    }

    /// 名稱與種類是否都和清單相符
    ///
    /// - Parameters:
    ///   - name: 項目的名稱
    ///   - isDirectory: 項目是不是目錄
    /// - Returns: 在清單上時為 `true`
    func isListed(_ name: String, isDirectory: Bool) -> Bool {
        if isDirectory {
            directoryNames.contains(name)
                || name.hasPrefix("BuyLedger-shared-retired-")
                || name.wholeMatch(of: /Recovered-[1-9][0-9]*/) != nil
        } else {
            fileNames.contains(name)
                || name.hasPrefix("BuyLedger-migration-state-unreadable-") && name.hasSuffix(".json")
        }
    }
}
