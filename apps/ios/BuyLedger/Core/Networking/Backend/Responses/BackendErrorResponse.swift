//
//  BackendErrorResponse.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// 後端產生的錯誤；API Gateway 自己回的錯誤沒有這個格式
struct BackendErrorResponse: Decodable, Sendable {

    // MARK: - Properties

    /// 錯誤的內容
    let error: Content
}

// MARK: - Nested Types

extension BackendErrorResponse {

    /// 錯誤的內容；`message` 只供診斷，所以不解碼
    struct Content: Decodable, Sendable {

        /// 錯誤代碼，可能是這個版本不認得的
        let code: String
    }
}
