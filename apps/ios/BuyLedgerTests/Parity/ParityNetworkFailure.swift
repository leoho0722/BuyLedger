//
//  ParityNetworkFailure.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities

@testable import BuyLedger

/// 平台案例表裡呼叫遠端服務失敗的類別，不含系統回報的原始錯誤
struct ParityNetworkFailure: Codable {

    // MARK: - Properties

    /// 失敗的類別
    var kind: Kind

    /// HTTP 狀態碼；只有狀態碼失敗有值
    @ExplicitNull var statusCode: Int?

    /// 服務的錯誤代碼；只有服務回報的業務錯誤有值
    @ExplicitNull var code: String?
}

// MARK: - Nested Types

extension ParityNetworkFailure {

    /// 失敗類別的名稱
    enum Kind: String, Codable {

        /// 連線或傳輸失敗
        case transport

        /// HTTP 狀態碼不是 2xx
        case http

        /// 回應的內容讀不懂
        case decoding

        /// 服務回報的業務錯誤
        case api

        /// 配額用盡
        case quotaExceeded

        /// 沒有憑證，或憑證無效、過期
        case invalidKey

        /// 憑證有效，但沒有使用服務的權限
        case permissionDenied

        /// 後端無法確認請求來自沒有被改過的 App
        case appVerification

        /// 不屬於以上任何一種
        case unclassified
    }
}

// MARK: - Init

extension ParityNetworkFailure {

    /// 由網路層的錯誤建立
    ///
    /// - Parameter error: 現行服務丟出的錯誤
    init(_ error: APIError) {
        switch error {
        case .transport:
            self.init(kind: .transport, statusCode: nil, code: nil)

        case .http(let statusCode):
            self.init(kind: .http, statusCode: statusCode, code: nil)

        case .decoding:
            self.init(kind: .decoding, statusCode: nil, code: nil)

        case .apiError(let code):
            self.init(kind: .api, statusCode: nil, code: code)

        case .quotaExceeded:
            self.init(kind: .quotaExceeded, statusCode: nil, code: nil)

        case .invalidKey:
            self.init(kind: .invalidKey, statusCode: nil, code: nil)

        case .permissionDenied:
            self.init(kind: .permissionDenied, statusCode: nil, code: nil)

        case .appVerificationFailed:
            self.init(kind: .appVerification, statusCode: nil, code: nil)
        }
    }

    /// 由平台能力交給共用程式碼的失敗類別建立
    ///
    /// - Parameter failure: 共用的失敗類別
    init(_ failure: any SharedCapabilities.NetworkFailure) {
        switch failure.sealedType() {
        case .transport:
            self.init(kind: .transport, statusCode: nil, code: nil)

        case .http(let http):
            self.init(kind: .http, statusCode: Int(http.value.statusCode), code: nil)

        case .decoding:
            self.init(kind: .decoding, statusCode: nil, code: nil)

        case .api(let api):
            self.init(kind: .api, statusCode: nil, code: api.value.code)

        case .quotaExceeded:
            self.init(kind: .quotaExceeded, statusCode: nil, code: nil)

        case .invalidKey:
            self.init(kind: .invalidKey, statusCode: nil, code: nil)

        case .permissionDenied:
            self.init(kind: .permissionDenied, statusCode: nil, code: nil)

        case .appVerificationFailed:
            self.init(kind: .appVerification, statusCode: nil, code: nil)

        case .unclassified:
            self.init(kind: .unclassified, statusCode: nil, code: nil)
        }
    }
}
