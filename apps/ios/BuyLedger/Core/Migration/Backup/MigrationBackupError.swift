//
//  MigrationBackupError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 寫冷備份或清理備份時發生的錯誤，不帶任何資料庫內容
enum MigrationBackupError: Error, Sendable {

    /// 建立備份資料夾失敗
    ///
    /// - Parameter underlying: 建立目錄時原本拋出的錯誤
    case directoryCreationFailed(underlying: any Error & Sendable)

    /// 讀不到備份資料夾的內容
    ///
    /// - Parameter underlying: 讀取目錄時原本拋出的錯誤
    case directoryReadFailed(underlying: any Error & Sendable)

    /// SQLite 打不開資料庫檔案
    ///
    /// - Parameters:
    ///   - fileName: 打不開的檔案名稱
    ///   - code: SQLite 的結果碼
    ///   - message: SQLite 的錯誤訊息
    case databaseOpenFailed(fileName: String, code: Int32, message: String)

    /// 資料庫沒有複製完
    ///
    /// - Parameters:
    ///   - code: SQLite 的結果碼
    ///   - message: SQLite 的錯誤訊息
    case databaseCopyFailed(code: Int32, message: String)

    /// 查詢備份失敗
    ///
    /// - Parameters:
    ///   - code: SQLite 的結果碼
    ///   - message: SQLite 的錯誤訊息
    case databaseQueryFailed(code: Int32, message: String)

    /// 備份無法收成單一檔案
    case journalModeUnchanged

    /// 備份沒有通過完整性檢查
    case integrityCheckFailed

    /// 關閉備份後仍留下附屬檔案
    ///
    /// - Parameter fileName: 留下的檔案名稱
    case sidecarFileRemaining(fileName: String)

    /// 無法確定內容已寫進儲存裝置
    ///
    /// - Parameters:
    ///   - fileName: 檔案或目錄名稱
    ///   - underlying: 寫入時原本拋出的錯誤
    case synchronizationFailed(fileName: String, underlying: any Error & Sendable)

    /// 暫存目錄改不成正式名稱
    ///
    /// - Parameters:
    ///   - fileName: 正式目錄名稱
    ///   - underlying: 改名時原本拋出的錯誤
    case renameFailed(fileName: String, underlying: any Error & Sendable)

    /// 刪不掉暫存備份
    ///
    /// - Parameters:
    ///   - fileName: 暫存目錄名稱
    ///   - underlying: 刪除時原本拋出的錯誤
    case removalFailed(fileName: String, underlying: any Error & Sendable)
}

// MARK: - LocalizedError

extension MigrationBackupError: LocalizedError {

    /// 顯示各種備份失敗的診斷訊息
    var errorDescription: String? {
        switch self {
        case .directoryCreationFailed(let underlying), .directoryReadFailed(let underlying):
            underlying.localizedDescription

        case .databaseOpenFailed(let fileName, let code, let message):
            "\(fileName): SQLite \(code) \(message)"

        case .databaseCopyFailed(let code, let message),
                .databaseQueryFailed(let code, let message):
            "SQLite \(code): \(message)"

        case .journalModeUnchanged:
            "The backup still uses write-ahead logging."

        case .integrityCheckFailed:
            "The backup did not pass the integrity check."

        case .sidecarFileRemaining(let fileName):
            "\(fileName): the file remains after closing the backup."

        case .synchronizationFailed(let fileName, let underlying),
                .renameFailed(let fileName, let underlying),
                .removalFailed(let fileName, let underlying):
            "\(fileName): \(underlying.localizedDescription)"
        }
    }
}
