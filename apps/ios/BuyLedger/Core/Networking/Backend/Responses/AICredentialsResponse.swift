//
//  AICredentialsResponse.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// `POST /v1/ai-credentials` 的回應；App 不使用的欄位不解碼，缺少時也不算失敗
struct AICredentialsResponse: Decodable, Sendable {

    // MARK: - Properties

    /// 憑證種類的原文，可能是這個版本不認得的
    let credentialType: String

    /// 加密後的憑證，以 `AICredentialKeyPair` 解開
    let sealedKey: Data

    /// 幾秒後不可以再使用，從送出請求的時刻起算
    let expiresAfter: Int64
}
