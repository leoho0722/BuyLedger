//
//  BackendClient+BLUITest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

#if DEBUG

import Foundation

// MARK: - Computed Properties

extension BackendClient {

    /// UI 測試使用，以後端的格式回傳固定的幣別清單，其他請求都直接失敗
    static var blUITestValue: Self {
        Self(
            respond: { route throws(APIError) in
                switch route {
                case .currencies:
                    let codes = BLUITestStubs.twdBasedRates.keys
                        .map { "\"\($0.rawValue)\"" }
                        .sorted()
                        .joined(separator: ",")
                    return BackendResponse(
                        statusCode: 200,
                        body: Data("{\"updatedAt\":0,\"codes\":[\(codes)]}".utf8)
                    )

                case .exchangeRates, .aiModels, .aiCredentials:
                    throw .transport(
                        underlying: NSError(
                            domain: "com.leoho.BuyLedger.ui-test",
                            code: 1,
                            userInfo: [NSLocalizedDescriptionKey: "UI 測試的後端替身不支援這個請求。"]
                        )
                    )
                }
            }
        )
    }
}

#endif
