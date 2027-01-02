//
//  AICredentialKeyPairTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import CryptoKit
import Foundation
import Testing

@testable import BuyLedger

/// `AICredentialKeyPair` 的單元測試，以 App 與後端共用的加密樣本驗證
struct AICredentialKeyPairTests {

    // spectra-scenario: api-key-handling / Opening the shared sample
    /// 驗證由樣本的私鑰導出的公鑰和樣本相同，也解得出樣本寫明的憑證
    ///
    /// - Throws: 讀不到樣本或解不開時丟出錯誤
    @Test
    func open_加密樣本_公鑰與憑證都和樣本相同() throws {
        // Given
        let sample = try BackendContractSampleReader().readSealedCredential()
        let keyPair = try sample.makeKeyPair()

        // When
        let credential = try keyPair.open(sample.sealedKey, providerID: "anthropic")

        // Then
        #expect(keyPair.publicKey.base64EncodedString() == sample.publicKey)
        #expect(credential == sample.plaintext)
        #expect(sample.info == "buyledger/v1/ai-credentials/anthropic")
    }

    /// 驗證換一把私鑰或換供應商時都解不開
    ///
    /// - Throws: 讀不到樣本時丟出錯誤
    @Test
    func open_私鑰或供應商不同_解析失敗() throws {
        // Given
        let sample = try BackendContractSampleReader().readSealedCredential()
        let keyPair = try sample.makeKeyPair()

        // When
        let kinds = [
            failureKind { () throws(APIError) in
                try AICredentialKeyPair().open(sample.sealedKey, providerID: "anthropic")
            },
            failureKind { () throws(APIError) in
                try keyPair.open(sample.sealedKey, providerID: "example-provider")
            },
        ]

        // Then
        #expect(kinds == [.decoding, .decoding])
    }

    /// 驗證內容不完整時是解析失敗，不會因為長度不足讓 App 終止
    ///
    /// - Parameter length: 收到的長度；封裝金鑰是 32 bytes，之後的密文至少有 16 bytes 的驗證標籤
    /// - Throws: 讀不到樣本時丟出錯誤
    @Test(arguments: [0, 1, 31, 32, 33, 47, 48, 60])
    func open_內容不完整_解析失敗(length: Int) throws {
        // Given
        let sample = try BackendContractSampleReader().readSealedCredential()
        let keyPair = try sample.makeKeyPair()

        // When
        let kind = failureKind { () throws(APIError) in
            try keyPair.open(sample.sealedKey.prefix(length), providerID: "anthropic")
        }

        // Then
        #expect(kind == .decoding)
    }

    /// 驗證解得開但內容不是文字時是解析失敗，不會交出被替換過的憑證
    ///
    /// - Throws: 無法加密時丟出錯誤
    @Test
    func open_內容不是文字_解析失敗() throws {
        // Given
        let keyPair = AICredentialKeyPair()
        var sender = try HPKE.Sender(
            recipientKey: Curve25519.KeyAgreement.PublicKey(rawRepresentation: keyPair.publicKey),
            ciphersuite: HPKE.Ciphersuite(
                kem: .Curve25519_HKDF_SHA256,
                kdf: .HKDF_SHA256,
                aead: .AES_GCM_256
            ),
            info: Data("buyledger/v1/ai-credentials/anthropic".utf8)
        )
        let ciphertext = try sender.seal(Data([0x61, 0xFF, 0x62]))

        // When
        let kind = failureKind { () throws(APIError) in
            try keyPair.open(sender.encapsulatedKey + ciphertext, providerID: "anthropic")
        }

        // Then
        #expect(kind == .decoding)
    }
}

// MARK: - Private Method

private extension AICredentialKeyPairTests {

    /// 執行預期會失敗的操作並取得失敗的類別
    ///
    /// - Parameter operation: 要執行的操作
    /// - Returns: 失敗的類別；沒有失敗時為 `nil`
    func failureKind(
        of operation: () throws(APIError) -> String
    ) -> ParityNetworkFailure.Kind? {
        do {
            _ = try operation()
            return nil
        } catch {
            return ParityNetworkFailure(error).kind
        }
    }
}
