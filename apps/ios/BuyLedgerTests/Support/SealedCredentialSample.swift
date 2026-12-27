//
//  SealedCredentialSample.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import CryptoKit
import Foundation

@testable import BuyLedger

/// `shared/backend-contract/sealed-key.json` 的內容：測試用的金鑰對與以它加密的假憑證
struct SealedCredentialSample: Decodable, Sendable {

    // MARK: - Properties

    /// 解開憑證的私鑰
    let privateKey: Data

    /// 私鑰對應的公鑰，請求使用的 Base64 寫法
    let publicKey: String

    /// 加密時使用的 `info`
    let info: String

    /// 加密後的憑證
    let sealedKey: Data

    /// 憑證的內容
    let plaintext: String
}

// MARK: - Internal Method

extension SealedCredentialSample {

    /// 讀取樣本
    ///
    /// - Returns: 樣本的內容
    /// - Throws: 讀不到檔案或內容不符時丟出錯誤
    static func load() throws -> SealedCredentialSample {
        try JSONDecoder().decode(
            SealedCredentialSample.self,
            from: BackendClientTestSupport.contractSample("sealed-key.json")
        )
    }

    /// 以樣本的私鑰建立金鑰對
    ///
    /// - Returns: 解得開樣本的金鑰對
    /// - Throws: 私鑰的長度不對時丟出錯誤
    func makeKeyPair() throws -> AICredentialKeyPair {
        AICredentialKeyPair(
            privateKey: try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: privateKey)
        )
    }
}
