//
//  CurrencyCacheProtocol.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 支援幣別的本機快取
protocol CurrencyCacheProtocol: Sendable {

    /// 讀取整份快取
    ///
    /// - Returns: 幣別代碼與更新時間
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func fetch() async throws(PersistenceError) -> CurrencyCacheContent

    /// 取代整份快取，失敗時保留原本的內容
    ///
    /// - Parameters:
    ///   - codes: 幣別代碼
    ///   - updatedAt: 更新的時間
    /// - Throws: 寫入失敗時丟出 `.fetchFailed(underlying:)` 或 `.saveFailed(underlying:)`
    func replaceAll(_ codes: [String], updatedAt: Date) async throws(PersistenceError)
}
