//
//  SourceScanCache.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import os

/// 依原始碼內容保留處理結果，讓多個守門測試掃描同一份檔案時只處理一次
///
/// 只能用在結果完全由原始碼內容決定的處理
struct SourceScanCache<Value: Sendable>: Sendable {

    // MARK: - Properties

    /// 以完整原始碼為鍵的處理結果
    private let results = OSAllocatedUnfairLock<[String: Value]>(initialState: [:])
}

// MARK: - Internal Method

extension SourceScanCache {

    /// 取得原始碼的處理結果，第一次遇到這份內容時才處理
    ///
    /// - Parameters:
    ///   - source: 原始碼內容
    ///   - transform: 處理原始碼的方法
    /// - Returns: 處理結果
    func value(for source: String, transform: (String) -> Value) -> Value {
        if let result = results.withLock({ $0[source] }) {
            return result
        }
        let result = transform(source)
        results.withLock { $0[source] = result }
        return result
    }
}
