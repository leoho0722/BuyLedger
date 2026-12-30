//
//  MigrationStateStoreTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStateStore` 測試共用的暫存目錄、檔案讀寫與固定內容
enum MigrationStateStoreTestSupport {

    // MARK: - Properties

    /// 由版號 100 寫入、以 SwiftData 為主的狀態檔
    static let swiftDataStateJSON = """
        {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
        "everSharedPrimary": false}
        """

    /// 由版號 100 寫入、在 1000 切換到共用資料庫的狀態檔
    static let sharedStateJSON = """
        {"schemaVersion": 1, "primaryStore": "shared", "writerBuild": "100",
        "everSharedPrimary": true, "switchedAt": 1000}
        """
}

// MARK: - Nested Types

extension MigrationStateStoreTestSupport {

    /// 模擬寫檔失敗
    struct WriteFailure: Error {}
}

// MARK: - Internal Method

extension MigrationStateStoreTestSupport {

    /// 建立一個空的暫存目錄
    ///
    /// - Returns: 暫存目錄的位置
    /// - Throws: 目錄建立失敗時丟出底層檔案錯誤
    static func makeDirectory() throws -> URL {
        let directory = URL.temporaryDirectory
            .appending(path: "MigrationState-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }

    /// 刪除測試建立的暫存目錄
    ///
    /// - Parameter directory: 要刪除的目錄
    static func removeDirectory(_ directory: URL) {
        do {
            try FileManager.default.removeItem(at: directory)
        } catch {
            Issue.record("無法清除測試暫存目錄：\(error.localizedDescription)")
        }
    }

    /// 以指定目錄建立版號 200 的儲存
    ///
    /// - Parameter directory: 放狀態檔與序號檔的目錄
    /// - Returns: 讀取過該目錄的儲存
    static func makeStore(in directory: URL) -> MigrationStateStore {
        MigrationStateStore(directory: directory, writerBuild: "200")
    }

    /// 建立每次寫檔都失敗的儲存
    ///
    /// - Parameter directory: 放狀態檔與序號檔的目錄
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreWithFailingWriter(in directory: URL) -> MigrationStateStore {
        MigrationStateStore(directory: directory, writerBuild: "200") { _, _ in
            throw WriteFailure()
        }
    }

    /// 建立狀態檔可以改成寫不進去、序號檔照常寫入的儲存；換上新的狀態檔之前先寫的內容也寫不進去
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    ///   - isFailing: 狀態檔現在是否寫不進去
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreFailingStateWrite(
        in directory: URL,
        writerBuild: String,
        isFailing: @escaping @Sendable () -> Bool
    ) -> MigrationStateStore {
        let sequenceFileURL = Self.sequenceFileURL(in: directory)
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                guard url == sequenceFileURL || !isFailing() else {
                    throw WriteFailure()
                }
                try data.write(to: url, options: .atomic)
            }
        )
    }

    /// 讓狀態檔存在但讀不到：在它的位置建立同名的目錄
    ///
    /// - Parameter directory: 放狀態檔的目錄
    /// - Throws: 目錄建立失敗時丟出底層檔案錯誤
    static func makeStateFileUnreadable(in directory: URL) throws {
        try FileManager.default.createDirectory(
            at: stateFileURL(in: directory),
            withIntermediateDirectories: false
        )
    }

    /// 改變檔案或目錄的存取權限
    ///
    /// - Parameters:
    ///   - permissions: POSIX 權限
    ///   - url: 檔案或目錄的位置
    /// - Throws: 權限無法修改時丟出底層檔案錯誤
    static func setPermissions(_ permissions: Int, at url: URL) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: permissions],
            ofItemAtPath: url.path
        )
    }

    /// 寫出序號檔，內容和之前的版本寫的相同
    ///
    /// - Parameters:
    ///   - sequences: 要寫出的內容
    ///   - directory: 放序號檔的目錄
    /// - Throws: 編碼或寫檔失敗時丟出錯誤
    static func writeSequences(_ sequences: MigrationSequences, in directory: URL) throws {
        let fields: [MigrationSequences.CodingKeys: Any?] = [
            .writeIntent: sequences.writeIntent,
            .secondaryApplied: sequences.secondaryApplied,
            .unresolvedMismatch: sequences.unresolvedMismatch,
            .unfinishedLaunchCount: sequences.unfinishedLaunchCount,
            .keepsLedgerOnRebuild: sequences.keepsLedgerOnRebuild,
        ]
        var object: [String: Any] = [:]
        for (key, value) in fields {
            object[key.stringValue] = value
        }
        try JSONSerialization.data(withJSONObject: object)
            .write(to: sequenceFileURL(in: directory), options: .atomic)
    }

    /// 取得狀態檔的位置
    ///
    /// - Parameter directory: 放狀態檔的目錄
    /// - Returns: 狀態檔的位置
    static func stateFileURL(in directory: URL) -> URL {
        directory.appending(path: "BuyLedger-migration-state.json")
    }

    /// 取得序號檔的位置
    ///
    /// - Parameter directory: 放序號檔的目錄
    /// - Returns: 序號檔的位置
    static func sequenceFileURL(in directory: URL) -> URL {
        directory.appending(path: "BuyLedger-migration-sequence.json")
    }

    /// 讀出檔案內的 JSON 物件
    ///
    /// - Parameter url: 檔案位置
    /// - Returns: 檔案內的物件
    /// - Throws: 讀檔、解析失敗或內容不是物件時丟出錯誤
    static func readObject(at url: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        let object = try JSONSerialization.jsonObject(with: data)
        return try #require(object as? [String: Any])
    }
}
