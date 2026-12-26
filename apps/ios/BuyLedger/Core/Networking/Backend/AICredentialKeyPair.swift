//
//  AICredentialKeyPair.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import CryptoKit
import Foundation

/// 一次憑證請求使用的 X25519 金鑰對；私鑰只留在記憶體，每次請求都產生新的
///
/// 加密方式由 `shared/backend-contract/README.md` 定義
struct AICredentialKeyPair: Sendable {

    // MARK: - Properties

    /// 解開憑證的私鑰
    private let privateKey: Curve25519.KeyAgreement.PrivateKey

    // MARK: - Init

    /// 建立金鑰對
    ///
    /// - Parameter privateKey: 解開憑證的私鑰，預設產生新的
    init(privateKey: Curve25519.KeyAgreement.PrivateKey = Curve25519.KeyAgreement.PrivateKey()) {
        self.privateKey = privateKey
    }
}

// MARK: - Computed Properties

extension AICredentialKeyPair {

    /// 交給後端加密憑證的公鑰，32 bytes
    var publicKey: Data {
        privateKey.publicKey.rawRepresentation
    }
}

// MARK: - Internal Method

extension AICredentialKeyPair {

    /// 解開後端以這組公鑰加密的憑證
    ///
    /// - Parameters:
    ///   - sealedCredential: 32 bytes 封裝金鑰接密文
    ///   - providerID: 請求的供應商代碼，和加密時不同就解不開
    /// - Returns: 憑證的內容
    /// - Throws: 長度不足、被改過、不是以這組公鑰加密或內容不是文字時丟出 `.decoding(underlying:)`
    func open(_ sealedCredential: Data, providerID: String) throws(APIError) -> String {
        let context = "buyledger/v1/ai-credentials/\(providerID)"
        let encapsulatedKeyLength = 32
        let plaintext: Data
        do {
            // 以 prefix 與 dropFirst 分段：內容太短時不會越界，由 CryptoKit 回報錯誤
            var recipient = try HPKE.Recipient(
                privateKey: privateKey,
                ciphersuite: HPKE.Ciphersuite(
                    kem: .Curve25519_HKDF_SHA256,
                    kdf: .HKDF_SHA256,
                    aead: .AES_GCM_256
                ),
                info: Data(context.utf8),
                encapsulatedKey: Data(sealedCredential.prefix(encapsulatedKeyLength))
            )
            plaintext = try recipient.open(
                Data(sealedCredential.dropFirst(encapsulatedKeyLength))
            )
        } catch {
            throw .decoding(underlying: error as NSError)
        }
        guard let credential = String(data: plaintext, encoding: .utf8) else {
            throw .decoding(
                underlying: NSError(
                    domain: "com.leoho.BuyLedger.networking",
                    code: 7,
                    userInfo: [NSLocalizedDescriptionKey: "解開的憑證不是文字。"]
                )
            )
        }
        return credential
    }
}
