//
//  BackendClient+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

@testable import BuyLedger

// MARK: - Nested Types

private extension BackendClient {

    /// 憑證請求中測試要記錄的欄位
    struct PublicKeyRequest: Decodable {

        /// 加密憑證使用的公鑰
        let publicKey: Data
    }
}

// MARK: - Computed Properties

extension BackendClient {

    /// 沒有指定任何操作，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            respond: UnsetOperation(name: "BackendClient.respond").returning(
                BackendResponse(statusCode: 500, body: Data())
            )
        )
    }
}

// MARK: - Internal Method

extension BackendClient {

    /// 建立和後端一樣以請求的公鑰加密憑證的替身，只回答憑證的請求
    ///
    /// - Parameters:
    ///   - credential: 要發放的假憑證
    ///   - type: 憑證種類
    ///   - publicKeys: 依序記錄收到的公鑰
    /// - Returns: 不連線的用戶端
    static func issuing(
        _ credential: String,
        type: String = "api_key",
        recording publicKeys: LockedValue<[Data]> = LockedValue([])
    ) -> Self {
        Self(
            respond: { route throws(APIError) in
                let body = route.body ?? Data()
                do {
                    let request = try JSONDecoder().decode(PublicKeyRequest.self, from: body)
                    publicKeys.withValue { $0.append(request.publicKey) }
                } catch {
                    throw .decoding(underlying: error as NSError)
                }
                return try Self.makeCredentialResponse(to: body, credential: credential, type: type)
            }
        )
    }
}
