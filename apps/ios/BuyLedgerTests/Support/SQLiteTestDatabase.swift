//
//  SQLiteTestDatabase.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SQLite3
import Testing

/// 不經受測程式，直接用 SQLite 讀寫測試的資料庫檔案
struct SQLiteTestDatabase {

    // MARK: - Properties

    /// 資料庫檔案
    private let url: URL

    // MARK: - Init

    /// 指定讀寫的對象
    ///
    /// - Parameter url: 資料庫檔案
    init(url: URL) {
        self.url = url
    }
}

// MARK: - Internal Method

extension SQLiteTestDatabase {

    /// 執行一個寫入的指令
    ///
    /// - Parameter statement: 要執行的 SQL 指令
    /// - Throws: 開啟或執行失敗時由 `#require` 丟出
    func execute(_ statement: String) throws {
        var database: OpaquePointer?
        defer { sqlite3_close_v2(database) }
        let openCode = sqlite3_open_v2(
            url.path(percentEncoded: false),
            &database,
            SQLITE_OPEN_READWRITE,
            nil
        )
        try #require(openCode == SQLITE_OK)
        // 受測程式可能正在背景寫入同一個檔案，沒有設定等待時間時會立刻失敗
        sqlite3_busy_timeout(database, 5_000)
        try #require(sqlite3_exec(database, statement, nil, nil, nil) == SQLITE_OK)
    }
}
