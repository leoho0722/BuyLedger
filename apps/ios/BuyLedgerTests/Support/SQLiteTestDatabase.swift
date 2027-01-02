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
        try withConnection { database in
            try #require(sqlite3_exec(database, statement, nil, nil, nil) == SQLITE_OK)
        }
    }

    /// 讀出查詢結果第一列第一欄的整數
    ///
    /// - Parameter query: 至少有一列結果的查詢
    /// - Returns: 查詢的結果
    /// - Throws: 開啟或查詢失敗時由 `#require` 丟出
    func readInteger(_ query: String) throws -> Int {
        try withConnection { database in
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            try #require(sqlite3_prepare_v2(database, query, -1, &statement, nil) == SQLITE_OK)
            try #require(sqlite3_step(statement) == SQLITE_ROW)
            return Int(sqlite3_column_int64(statement, 0))
        }
    }

    /// 把帳本改回第 1 版：加上第 1 版才有的兩張表，其他內容不變
    ///
    /// - Throws: 開啟或執行失敗時由 `#require` 丟出
    func convertToFirstVersion() throws {
        try execute(
            """
            CREATE TABLE MigrationMeta (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL);
            CREATE TABLE MigrationIssue (
                id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                createdAt INTEGER NOT NULL,
                code TEXT NOT NULL,
                entity TEXT NOT NULL,
                reference TEXT NOT NULL,
                detail TEXT NOT NULL
            );
            INSERT INTO MigrationMeta VALUES ('importCompletedAt', '1');
            INSERT INTO MigrationIssue(createdAt, code, entity, reference, detail)
            VALUES (1, 'code', 'order', 'A0001', '');
            PRAGMA user_version = 1;
            """
        )
    }
}

// MARK: - Private Method

private extension SQLiteTestDatabase {

    /// 開啟一個可以讀寫的連線，用完就關閉
    ///
    /// - Parameter body: 使用連線的操作
    /// - Returns: `body` 的結果
    /// - Throws: 開啟失敗時由 `#require` 丟出，或 `body` 丟出的錯誤
    func withConnection<Value>(_ body: (OpaquePointer?) throws -> Value) throws -> Value {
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
        return try body(database)
    }
}
