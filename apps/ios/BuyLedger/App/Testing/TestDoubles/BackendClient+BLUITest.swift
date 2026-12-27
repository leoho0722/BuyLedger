//
//  BackendClient+BLUITest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

#if DEBUG

import CryptoKit
import Foundation

// MARK: - Init

extension BackendClient {

    /// 建立 UI 測試使用、不連線的後端，以後端的格式回傳固定的幣別清單、模型選單與假憑證
    ///
    /// - Parameters:
    ///   - configuration: UI 測試設定
    ///   - credentialRequests: 記下收到幾次憑證請求
    /// - Note: 匯率由匯率服務的替身提供，這裡直接失敗
    init(
        configuration: BLUITestConfiguration,
        credentialRequests: BLUITestCredentialRequestCounter
    ) {
        let firstModelsReadGate = BLUITestFirstReadGate()
        self.init(
            respond: { route throws(APIError) in
                switch route {
                case .currencies:
                    return Self.makeCurrenciesResponse()

                case .aiModels:
                    guard !Self.shouldFailModels(
                        configuration.loadFailure,
                        firstReadGate: firstModelsReadGate
                    ) else {
                        throw Self.makeTransportError()
                    }
                    return BackendResponse(statusCode: 200, body: Data(BLUITestStubs.aiModels.utf8))

                case .aiCredentials(let body):
                    credentialRequests.increment()
                    return try Self.makeCredentialResponse(
                        to: body,
                        credential: BLUITestStubs.aiCredential,
                        type: "access_token"
                    )

                case .exchangeRates:
                    throw Self.makeTransportError()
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

    /// 後端回覆的憑證，欄位名稱和契約相同
    struct CredentialResponse: Encodable {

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

extension BackendClient {

    /// 和後端一樣以請求的公鑰加密憑證，單元測試的替身也使用它
    ///
    /// - Parameters:
    ///   - body: 憑證請求的內容
    ///   - credential: 要發放的假憑證
    ///   - type: 憑證種類
    /// - Returns: 可以使用 3,540 秒的憑證
    /// - Throws: 讀不懂請求或無法加密時丟出 `.decoding(underlying:)`
    /// - Note: 為什麼是 `static`：呼叫點在 `respond` 的 closure 內，沒有實例可用
    static func makeCredentialResponse(
        to body: Data,
        credential: String,
        type: String
    ) throws(APIError) -> BackendResponse {
        do {
            let request = try JSONDecoder().decode(CredentialRequest.self, from: body)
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
            let response = CredentialResponse(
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

// MARK: - Private Method

private extension BackendClient {

    /// 建立固定匯率表的全部幣別
    ///
    /// - Returns: 後端格式的幣別清單
    /// - Note: 為什麼是 `static`：呼叫點在 `respond` 的 closure 內，沒有實例可用
    static func makeCurrenciesResponse() -> BackendResponse {
        let codes = BLUITestStubs.twdBasedRates.keys
            .map { "\"\($0.rawValue)\"" }
            .sorted()
            .joined(separator: ",")
        return BackendResponse(
            statusCode: 200,
            body: Data("{\"updatedAt\":0,\"codes\":[\(codes)]}".utf8)
        )
    }

    /// 判斷這次取得模型選單要不要失敗
    ///
    /// - Parameters:
    ///   - loadFailure: 要模擬的載入失敗情境
    ///   - firstReadGate: 只讓第一次讀取失敗的旗標
    /// - Returns: 這次是否失敗
    /// - Note: 為什麼是 `static`：呼叫點在 `respond` 的 closure 內，沒有實例可用
    static func shouldFailModels(
        _ loadFailure: BLUITestLoadFailure,
        firstReadGate: BLUITestFirstReadGate
    ) -> Bool {
        switch loadFailure {
        case .aiModels:
            true

        case .aiModelsFirstReadOnly:
            firstReadGate.consumeFailure()

        case .none, .orders, .ordersFirstReadOnly, .ordersDelayed, .campaigns, .lookups,
                .exchangeRatesDelayed:
            false
        }
    }

    /// 建立連線失敗的錯誤
    ///
    /// - Returns: 傳輸失敗
    /// - Note: 為什麼是 `static`：呼叫點在 `respond` 的 closure 內，沒有實例可用
    static func makeTransportError() -> APIError {
        .transport(
            underlying: NSError(
                domain: "com.leoho.BuyLedger.ui-test",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "UI 測試的後端替身沒有這項內容。"]
            )
        )
    }
}

#endif
