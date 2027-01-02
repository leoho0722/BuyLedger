//
//  PersistenceError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/8/4.
//

/// 讀取或寫入本機資料失敗時的錯誤，保留底層錯誤供診斷
enum PersistenceError: Error, Sendable {

    /// 讀取資料失敗
    ///
    /// - Parameter underlying: 讀取操作原本拋出的錯誤
    case fetchFailed(underlying: any Error & Sendable)

    /// 寫入資料失敗
    ///
    /// - Parameter underlying: 寫入操作原本拋出的錯誤
    case saveFailed(underlying: any Error & Sendable)
}
