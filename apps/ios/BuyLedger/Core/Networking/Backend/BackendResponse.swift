//
//  BackendResponse.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// 後端或 API Gateway 的答覆，不論狀態碼是不是 2xx
struct BackendResponse: Sendable {

    // MARK: - Properties

    /// HTTP 狀態碼，處理答覆時先看它：API Gateway 自己回的內容沒有後端的錯誤格式
    let statusCode: Int

    /// 回應內容
    let body: Data
}
