//
//  BackendClient+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import CryptoKit
import Foundation

@testable import BuyLedger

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
    ///   - publicKeys: 依序記錄收到的公鑰
    /// - Returns: 不連線的用戶端
    static func issuing(
        _ credential: String,
        recording publicKeys: LockedValue<[Data]> = LockedValue([])
    ) -> Self {
        Self(
            respond: { route throws(APIError) in
                do {
                    let request = try JSONDecoder().decode(
                        CredentialRequest.self,
                        from: route.body ?? Data()
                    )
                    publicKeys.withValue { $0.append(request.publicKey) }
                    var sender = try HPKE.Sender(
                        recipientKey: Curve25519.KeyAgreement.PublicKey(
                            rawRepresentation: request.publicKey
                        ),
                        ciphersuite: HPKE.Ciphersuite(
                            kem: .Curve25519_HKDF_SHA256,
                            kdf: .HKDF_SHA256,
                            aead: .AES_GCM_256
                        ),
                        info: Data("buyledger/v1/ai-credentials/\(request.provider)".utf8)
                    )
                    let ciphertext = try sender.seal(Data(credential.utf8))
                    let sealedKey = (sender.encapsulatedKey + ciphertext).base64EncodedString()
                    return BackendResponse(
                        statusCode: 200,
                        body: Data(
                            #"""
                            {"provider":"\#(request.provider)","credentialType":"api_key",\#
                            "sealedKey":"\#(sealedKey)","expiresAfter":3540}
                            """#.utf8
                        )
                    )
                } catch {
                    throw .decoding(underlying: error as NSError)
                }
            }
        )
    }
}

// MARK: - Nested Types

private extension BackendClient {

    /// 後端讀到的憑證請求
    struct CredentialRequest: Decodable {

        /// 供應商代碼
        let provider: String

        /// 加密憑證使用的公鑰
        let publicKey: Data
    }
}
