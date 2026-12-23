//
//  SQLiteConnection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SQLite3

/// 一條直接操作資料庫檔案的 SQLite 連線，不再使用時自動關閉
final class SQLiteConnection {

    // MARK: - Properties

    /// SQLite 的連線指標
    private let handle: OpaquePointer

    // MARK: - Init

    /// 開啟指定的資料庫檔案，檔案被鎖住時最多等 5 秒
    ///
    /// - Parameters:
    ///   - url: 資料庫檔案
    ///   - flags: `sqlite3_open_v2` 的開啟方式
    /// - Throws: 打不開時丟 `.databaseOpenFailed`
    init(url: URL, flags: Int32) throws(MigrationBackupError) {
        var pointer: OpaquePointer?
        let code = sqlite3_open_v2(
            url.path(percentEncoded: false),
            &pointer,
            flags,
            nil
        )
        guard code == SQLITE_OK, let handle = pointer else {
            let message = String(cString: sqlite3_errmsg(pointer))
            sqlite3_close_v2(pointer)
            throw .databaseOpenFailed(fileName: url.lastPathComponent, code: code, message: message)
        }

        sqlite3_busy_timeout(handle, 5_000)
        self.handle = handle
    }

    /// 關閉連線
    deinit {
        sqlite3_close_v2(handle)
    }
}

// MARK: - Internal Method

extension SQLiteConnection {

    /// 以 SQLite 線上備份把這個資料庫的內容複製過去，含還在 `-wal` 的部分
    ///
    /// - Parameter destination: 接收內容的連線
    /// - Throws: 複製沒有完成時丟 `.databaseCopyFailed`
    /// - Note: 資料庫忙碌或被鎖住時最多再試 3 次
    func copy(to destination: SQLiteConnection) throws(MigrationBackupError) {
        let pendingBackup = sqlite3_backup_init(
            destination.handle,
            "main",
            handle,
            "main"
        )
        guard let backup = pendingBackup else {
            throw .databaseCopyFailed(
                code: sqlite3_errcode(destination.handle),
                message: destination.errorMessage
            )
        }

        var remainingRetries = 3
        var code = sqlite3_backup_step(backup, -1)
        while (code == SQLITE_BUSY || code == SQLITE_LOCKED) && remainingRetries > 0 {
            sqlite3_sleep(100)
            remainingRetries -= 1
            code = sqlite3_backup_step(backup, -1)
        }

        let finishCode = sqlite3_backup_finish(backup)
        guard code == SQLITE_DONE, finishCode == SQLITE_OK else {
            let failureCode = code == SQLITE_DONE ? finishCode : code
            throw .databaseCopyFailed(
                code: failureCode,
                message: String(cString: sqlite3_errstr(failureCode))
            )
        }
    }

    /// 改用回滾日誌，讓資料庫只剩一個檔案，關閉後不留 `-wal` 與 `-shm`
    ///
    /// - Throws: 改不了時丟 `.journalModeUnchanged`，查詢失敗時丟 `.databaseQueryFailed`
    /// - Note: Apple 平台的 SQLite 預設在關閉後保留 `-wal`，所以要先關掉這個設定
    func useRollbackJournal() throws(MigrationBackupError) {
        var persistsWriteAheadLog: Int32 = 0
        let code = sqlite3_file_control(
            handle,
            "main",
            SQLITE_FCNTL_PERSIST_WAL,
            &persistsWriteAheadLog
        )
        guard code == SQLITE_OK,
              try firstColumnValues(of: "PRAGMA journal_mode = DELETE") == ["delete"] else {
            throw .journalModeUnchanged
        }
    }

    /// 檢查資料庫是否完整
    ///
    /// - Returns: `PRAGMA integrity_check` 的結果只有一列 `ok` 時為 `true`
    /// - Throws: 查詢失敗時丟 `.databaseQueryFailed`
    func passesIntegrityCheck() throws(MigrationBackupError) -> Bool {
        try firstColumnValues(of: "PRAGMA integrity_check") == ["ok"]
    }
}

// MARK: - Private Method

private extension SQLiteConnection {

    /// 這條連線最近一次失敗的 SQLite 訊息
    var errorMessage: String {
        String(cString: sqlite3_errmsg(handle))
    }

    /// 執行查詢並讀出每一列第一欄的文字
    ///
    /// - Parameter sql: 要執行的單一敘述
    /// - Returns: 依結果順序排列的文字，空值以空字串表示
    /// - Throws: 敘述無法執行時丟 `.databaseQueryFailed`
    func firstColumnValues(of sql: String) throws(MigrationBackupError) -> [String] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        let prepareCode = sqlite3_prepare_v2(
            handle,
            sql,
            -1,
            &statement,
            nil
        )
        guard prepareCode == SQLITE_OK else {
            throw .databaseQueryFailed(code: prepareCode, message: errorMessage)
        }

        var values: [String] = []
        var stepCode = sqlite3_step(statement)
        while stepCode == SQLITE_ROW {
            let text: UnsafePointer<UInt8>? = sqlite3_column_text(statement, 0)
            values.append(text.map { String(cString: $0) } ?? "")
            stepCode = sqlite3_step(statement)
        }
        guard stepCode == SQLITE_DONE else {
            throw .databaseQueryFailed(code: stepCode, message: errorMessage)
        }
        return values
    }
}
