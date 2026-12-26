//
//  ParityHTTPResponse.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

/// 平台案例表輸入裡的一個 HTTP 回應
struct ParityHTTPResponse: Codable {

    // MARK: - Properties

    /// HTTP 狀態碼
    var statusCode: Int

    /// 回應內容的原文
    var body: String
}

// MARK: - Internal Method

extension ParityHTTPResponse {

    /// 建立 HTTP 200 的回應
    ///
    /// - Parameter body: 回應內容的原文
    /// - Returns: 狀態碼為 200 的回應
    static func success(_ body: String) -> ParityHTTPResponse {
        ParityHTTPResponse(statusCode: 200, body: body)
    }
}
