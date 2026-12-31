//
//  ModelContext+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/31.
//

import Foundation
import SwiftData

// MARK: - Internal Method

extension ModelContext {

    /// 執行一次讀取，把失敗包成持久化錯誤
    ///
    /// - Parameter operation: 使用這個 `ModelContext` 的讀取
    /// - Returns: 讀取的結果
    /// - Throws: `operation` 失敗時丟出 `.fetchFailed(underlying:)`，底層是轉成 `NSError` 的原始錯誤
    func mapFetch<Value>(
        _ operation: (ModelContext) throws(any Error) -> Value
    ) throws(PersistenceError) -> Value {
        do {
            return try operation(self)
        } catch {
            throw .fetchFailed(underlying: error as NSError)
        }
    }
}
