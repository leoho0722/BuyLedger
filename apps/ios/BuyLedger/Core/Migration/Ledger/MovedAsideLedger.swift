//
//  MovedAsideLedger.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 移開保留的一份共用資料庫；狀態頁只需要時間，不帶檔案路徑
struct MovedAsideLedger: Equatable, Sendable {

    // MARK: - Properties

    /// 移開的時間，目錄名看不出時間時為 `nil`
    let movedAt: EpochMilliseconds?
}

// MARK: - Init

extension MovedAsideLedger {

    /// 由目錄名結尾的時間建立；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - directoryName: 移開後的目錄名
    ///   - prefix: 目錄名在時間之前的固定開頭
    init(directoryName: String, prefix: String) {
        let timestamp = String(directoryName.dropFirst(prefix.count))
        let strategy = Date.VerbatimFormatStyle.compactUTCTimestamp.parseStrategy
        let date = try? Date(timestamp, strategy: strategy) // 讀不懂時仍算一份，只是沒有時間
        self.init(movedAt: date.map { EpochMilliseconds($0) })
    }
}
