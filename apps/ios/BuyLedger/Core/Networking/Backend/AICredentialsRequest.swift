//
//  AICredentialsRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// `POST /v1/ai-credentials` 的請求內容
struct AICredentialsRequest: Encodable, Sendable {

    // MARK: - Properties

    /// 供應商代碼
    let provider: String

    /// 這一次請求的公鑰，寫成 JSON 時是 Base64
    let publicKey: Data
}
