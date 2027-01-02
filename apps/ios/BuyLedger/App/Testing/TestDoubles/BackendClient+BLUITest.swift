//
//  BackendClient+BLUITest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

#if DEBUG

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
        let stubs = BLUITestStubs()
        let transportError = APIError.transport(
            underlying: NSError(
                domain: "com.leoho.BuyLedger.ui-test",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "UI 測試的後端替身沒有這項內容。"]
            )
        )
        self.init(
            fetchResponse: { route throws(APIError) in
                switch route {
                case .currencies:
                    return BackendResponse(currencyCodes: stubs.twdBasedRates.keys)

                case .aiModels:
                    if let loadFailure = configuration.loadFailure,
                       loadFailure.target == .aiModels,
                       !loadFailure.isFirstReadOnly || firstModelsReadGate.consumeFailure() {
                        throw transportError
                    }
                    return BackendResponse(statusCode: 200, body: Data(stubs.aiModels.utf8))

                case .aiCredentials(let body):
                    credentialRequests.increment()
                    return try BLUITestCredentialIssuer(
                        credential: stubs.aiCredential,
                        type: "access_token"
                    )
                    .makeResponse(to: body)

                case .exchangeRates:
                    throw transportError
                }
            }
        )
    }
}

private extension BackendResponse {

    /// 建立後端格式的幣別清單
    ///
    /// - Parameter codes: 清單的幣別
    init(currencyCodes codes: some Sequence<CurrencyCode>) {
        let list = codes
            .map { "\"\($0.rawValue)\"" }
            .sorted()
            .joined(separator: ",")
        self.init(
            statusCode: 200,
            body: Data("{\"updatedAt\":0,\"codes\":[\(list)]}".utf8)
        )
    }
}

#endif
