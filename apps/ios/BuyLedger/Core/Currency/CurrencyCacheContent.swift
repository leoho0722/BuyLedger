//
//  CurrencyCacheContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 支援幣別快取的內容
struct CurrencyCacheContent: Equatable, Sendable {

    // MARK: - Properties

    /// 幣別代碼 (如 TWD、USD)，沒有排序
    let codes: [String]

    /// 最後更新的時間，沒有快取時為 `nil`
    let updatedAt: Date?
}
