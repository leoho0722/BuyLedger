//
//  BLUITestCredentialIssuer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/31.
//

#if DEBUG

import CryptoKit
import Foundation

/// 和後端一樣發放加密憑證的替身，UI 測試與單元測試共用
struct BLUITestCredentialIssuer {

    // MARK: - Properties

    /// 要發放的假憑證
    let credential: String

    /// 憑證種類
    let type: String
}

// MARK: - Nested Types

private extension BLUITestCredentialIssuer {

    /// 後端讀到的憑證請求
    struct Request: Decodable {

        /// 供應商代碼
        let provider: String

        /// 加密憑證使用的公鑰
        let publicKey: Data
    }

    /// 後端回覆的憑證，欄位名稱和契約相同
    struct Response: Encodable {

        /// 供應商代碼
        let provider: String

        /// 憑證種類
        let credentialType: String

        /// 加密後的憑證，寫成 JSON 時是 Base64
        let sealedKey: Data

        /// 幾秒後不可以再使用
        let expiresAfter: Int
    }
}

// MARK: - Internal Method

extension BLUITestCredentialIssuer {

    /// 以請求的公鑰加密憑證，組成後端格式的回覆
    ///
    /// - Parameter body: 憑證請求的內容
    /// - Returns: 可以使用 3,540 秒的憑證
    /// - Throws: 讀不懂請求或無法加密時丟出 `.decoding(underlying:)`
    func makeResponse(to body: Data) throws(APIError) -> BackendResponse {
        do {
            let request = try JSONDecoder().decode(Request.self, from: body)
            let provider = request.provider
            let context = "buyledger/v1/ai-credentials/\(provider)"
            var sender = try HPKE.Sender(
                recipientKey: Curve25519.KeyAgreement.PublicKey(
                    rawRepresentation: request.publicKey
                ),
                ciphersuite: HPKE.Ciphersuite(
                    kem: .Curve25519_HKDF_SHA256,
                    kdf: .HKDF_SHA256,
                    aead: .AES_GCM_256
                ),
                info: Data(context.utf8)
            )
            let ciphertext = try sender.seal(Data(credential.utf8))
            let response = Response(
                provider: provider,
                credentialType: type,
                sealedKey: sender.encapsulatedKey + ciphertext,
                expiresAfter: 3_540
            )
            return BackendResponse(statusCode: 200, body: try JSONEncoder().encode(response))
        } catch {
            throw .decoding(underlying: error as NSError)
        }
    }
}

#endif
