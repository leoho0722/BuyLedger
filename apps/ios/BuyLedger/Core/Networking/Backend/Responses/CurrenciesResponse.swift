//
//  CurrenciesResponse.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// `GET /v1/currencies` 的回應；快取的有效時間從 App 取得清單時起算，所以不解碼 `updatedAt`
struct CurrenciesResponse: Decodable, Sendable {

    // MARK: - Properties

    /// 可用的幣別代碼
    let codes: [String]
}
