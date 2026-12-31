//
//  ParityHTTPResponse.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

/// 平台案例表輸入裡的一個 HTTP 回應
struct ParityHTTPResponse: Codable {

    // MARK: - Properties

    /// HTTP 狀態碼，沒有指定時是 200
    var statusCode: Int = 200

    /// 回應內容的原文
    var body: String
}
