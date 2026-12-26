//
//  APIError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/2.
//

import Foundation

/// BuyLedger 在發送網路請求時可能遇到的錯誤分類
///
/// 失敗直接交給呼叫端，不自動重試；唯一的例外是後端回 401 時，`BackendClient` 換新 App Check token
/// 再送一次
enum APIError: Error, Sendable {

    /// 網路層錯誤 (DNS 失敗、timeout 等)
    /// - Parameter underlying: 網路層原本拋出的錯誤
    case transport(underlying: any Error & Sendable)

    /// 取回 HTTP 回應但 status code 不在預期範圍
    /// - Parameter statusCode: HTTP 回應的 status code
    case http(statusCode: Int)

    /// 解碼失敗 (schema 不符或欄位缺漏)
    /// - Parameter underlying: 解碼操作原本拋出的錯誤
    case decoding(underlying: any Error & Sendable)

    /// 後端無法確認請求來自沒有被改過的 App
    /// - Parameter underlying: App Check 給不出 token 的原因；換新 token 後後端仍拒絕時為 `nil`
    case appVerificationFailed(underlying: (any Error & Sendable)?)

    /// 服務回報的業務錯誤
    /// - Parameter code: 服務回報的業務錯誤代碼
    case apiError(code: String)

    /// API 配額耗盡
    case quotaExceeded

    /// 找不到 API key 或 key 無效
    case invalidKey

    /// API key 有效，但沒有使用這項服務的權限
    case permissionDenied
}
