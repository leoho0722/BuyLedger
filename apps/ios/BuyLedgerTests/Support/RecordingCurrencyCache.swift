//
//  RecordingCurrencyCache.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

/// 內容只留在記憶體的幣別快取，測試由 `content` 檢查寫入的幣別與時間
final class RecordingCurrencyCache: Sendable {

    // MARK: - Properties

    /// 由鎖保護的內容，一開始沒有幣別也沒有更新時間
    private let storedContent = LockedValue(CurrencyCacheContent(codes: [], updatedAt: nil))
}

// MARK: - Computed Properties

extension RecordingCurrencyCache {

    /// 目前的內容
    var content: CurrencyCacheContent {
        storedContent.value
    }
}

// MARK: - CurrencyCacheProtocol

extension RecordingCurrencyCache: CurrencyCacheProtocol {

    /// 讀取整份快取
    ///
    /// - Returns: 目前的內容
    func fetch() async throws(PersistenceError) -> CurrencyCacheContent {
        content
    }

    /// 取代整份快取
    ///
    /// - Parameters:
    ///   - codes: 幣別代碼
    ///   - updatedAt: 更新的時間
    func replaceAll(_ codes: [String], updatedAt: Date) async throws(PersistenceError) {
        storedContent.setValue(CurrencyCacheContent(codes: codes, updatedAt: updatedAt))
    }
}
