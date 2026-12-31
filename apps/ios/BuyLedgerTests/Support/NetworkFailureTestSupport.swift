//
//  NetworkFailureTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities

@testable import BuyLedger

/// 網路失敗分類的測試案例與比對
enum NetworkFailureTestSupport {

}

// MARK: - Nested Types

extension NetworkFailureTestSupport {

    /// 一種底層錯誤與預期的類別
    struct Case: Sendable {

        /// 底層 Service 丟出的錯誤
        let error: APIError

        /// 預期類別的文字寫法
        let label: String
    }
}

// MARK: - Internal Method

extension NetworkFailureTestSupport {

    /// 建立每一種 `APIError` 與共用程式碼應收到的類別
    ///
    /// - Returns: 給 `@Test(arguments:)` 使用的案例
    static func makeCases() -> [Case] {
        [
            Case(
                error: .transport(underlying: TestErrors.makeUnderlyingError(message: "連線失敗")),
                label: "transport"
            ),
            Case(error: .http(statusCode: 503), label: "http(503)"),
            Case(
                error: .decoding(underlying: TestErrors.makeUnderlyingError(message: "欄位缺漏")),
                label: "decoding"
            ),
            Case(error: .apiError(code: "unsupported-code"), label: "api(unsupported-code)"),
            Case(error: .quotaExceeded, label: "quotaExceeded"),
            Case(error: .invalidKey, label: "invalidKey"),
            Case(error: .permissionDenied, label: "permissionDenied"),
            Case(error: .appVerificationFailed(underlying: nil), label: "appVerificationFailed"),
        ]
    }

    /// 把共用的失敗類別寫成可以比對的文字
    ///
    /// - Parameter failure: 共用的失敗類別
    /// - Returns: 類別名稱，帶狀態碼或代碼時附在括號內
    static func label(of failure: any SharedCapabilities.NetworkFailure) -> String {
        switch failure.sealedType() {
        case .transport:
            return "transport"

        case .http(let http):
            return "http(\(http.value.statusCode))"

        case .decoding:
            return "decoding"

        case .api(let api):
            return "api(\(api.value.code))"

        case .quotaExceeded:
            return "quotaExceeded"

        case .invalidKey:
            return "invalidKey"

        case .permissionDenied:
            return "permissionDenied"

        case .appVerificationFailed:
            return "appVerificationFailed"

        case .unclassified:
            return "unclassified"
        }
    }
}
