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

    /// 以唯讀的方式查詢並讀出第一欄
    ///
    /// - Parameter query: 要執行的 SQL 查詢
    /// - Returns: 每一列第一欄的文字
    /// - Throws: 開啟或執行失敗時由 `#require` 丟出
    func firstColumnValues(of query: String) throws -> [String] {
        try run(query, flags: SQLITE_OPEN_READONLY)
    }

    /// 執行一個寫入的指令
    ///
    /// - Parameter statement: 要執行的 SQL 指令
    /// - Throws: 開啟或執行失敗時由 `#require` 丟出
    func execute(_ statement: String) throws {
        _ = try run(statement, flags: SQLITE_OPEN_READWRITE)
    }
}

// MARK: - Private Method

private extension SQLiteTestDatabase {

    /// 開啟資料庫執行一個指令，結束時關閉
    ///
    /// - Parameters:
    ///   - statement: 要執行的 SQL 指令
    ///   - flags: 開啟的方式
    /// - Returns: 每一列第一欄的文字，不是查詢時是空的
    /// - Throws: 開啟或執行失敗時由 `#require` 丟出
    func run(_ statement: String, flags: Int32) throws -> [String] {
        var database: OpaquePointer?
        defer { sqlite3_close_v2(database) }
        let openCode = sqlite3_open_v2(url.path(percentEncoded: false), &database, flags, nil)
        try #require(openCode == SQLITE_OK)
        // 受測程式可能正在背景寫入同一個檔案，沒有設定等待時間時會立刻失敗
        sqlite3_busy_timeout(database, 5_000)

        var pointer: OpaquePointer?
        defer { sqlite3_finalize(pointer) }
        let prepareCode = sqlite3_prepare_v2(database, statement, -1, &pointer, nil)
        try #require(prepareCode == SQLITE_OK)

        var values: [String] = []
        var stepCode = sqlite3_step(pointer)
        while stepCode == SQLITE_ROW {
            let text: UnsafePointer<UInt8>? = sqlite3_column_text(pointer, 0)
            values.append(text.map { String(cString: $0) } ?? "")
            stepCode = sqlite3_step(pointer)
        }
        try #require(stepCode == SQLITE_DONE)
        return values
    }
}
