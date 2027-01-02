//
//  SharedLedgerError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData

/// 讀寫共用資料庫失敗的原因；只有代碼，不含使用者輸入的內容
enum SharedLedgerError: Error, Equatable, Sendable {

    /// 讀寫失敗，沒有寫入任何資料
    ///
    /// - Parameter diagnosticCode: 供診斷的代碼
    case failed(diagnosticCode: String)

    /// 等待途中被取消，不能確定有沒有寫入
    case interrupted

    // MARK: - Init

    /// 以共用模組回報的失敗建立
    ///
    /// - Parameter failure: 共用模組回報的失敗
    init(_ failure: SharedData.LedgerFailure) {
        self = .failed(diagnosticCode: failure.diagnosticCode)
    }
}
