//
//  BLUITestErrorFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

#if DEBUG

import Foundation

/// UI 測試注入用的錯誤工廠
enum BLUITestErrorFactory {}

// MARK: - Internal Method

extension BLUITestErrorFactory {

    /// 產生指定資料來源的持久化讀取失敗
    ///
    /// - Parameter source: 失敗的資料來源
    /// - Returns: 帶資料來源訊息的 `.fetchFailed(underlying:)`
    static func persistenceLoadFailed(source: BLUITestLoadSource) -> PersistenceError {
        .fetchFailed(
            underlying: NSError(
                domain: "com.leoho.BuyLedger.ui-test",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "UI 測試注入的載入失敗 (\(source.rawValue))"]
            )
        )
    }
}

#endif
