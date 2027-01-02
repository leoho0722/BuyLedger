//
//  LegacyImportOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration

/// 一次匯入的結果，原始字串和共用模組記錄的代碼相同
enum LegacyImportOutcome: String, CaseIterable, Sendable {

    /// 完成，兩邊的內容相同
    case completed

    /// 共用資料庫打不開，也沒有建立
    case ledgerUnavailable

    /// 共用資料庫有只存在那裡的資料，拒絕清空
    case clearRefused

    /// 匯入前的掃描發現要由使用者處理的資料
    case anomaliesFound

    /// 沒有讀出全部的資料
    case exportFailed

    /// 有一張照片沒有放進照片目錄
    case photoFailed

    /// 有一個欄位的值讀不懂，或超出能保存的範圍
    case invalidValue

    /// 違反資料表的限制，例如編號或名稱重複
    case constraintViolation

    /// 寫入共用資料庫失敗
    case writeFailed

    /// 寫入之後讀不出來，無法比對
    case checksumUnavailable

    /// 寫入之後兩邊的內容不同
    case checksumMismatch

    // MARK: - Init

    /// 由共用模組回報的結果轉換
    ///
    /// - Parameter outcome: 共用模組回報的結果
    init(_ outcome: SharedMigration.ImportOutcome) {
        switch outcome {
        case .COMPLETED:
            self = .completed

        case .LEDGER_UNAVAILABLE:
            self = .ledgerUnavailable

        case .CLEAR_REFUSED:
            self = .clearRefused

        case .ANOMALIES_FOUND:
            self = .anomaliesFound

        case .EXPORT_FAILED:
            self = .exportFailed

        case .PHOTO_FAILED:
            self = .photoFailed

        case .INVALID_VALUE:
            self = .invalidValue

        case .CONSTRAINT_VIOLATION:
            self = .constraintViolation

        case .WRITE_FAILED:
            self = .writeFailed

        case .CHECKSUM_UNAVAILABLE:
            self = .checksumUnavailable

        case .CHECKSUM_MISMATCH:
            self = .checksumMismatch
        }
    }
}
