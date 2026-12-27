//
//  BackendResponseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `BackendResponse` 的單元測試，以後端契約的錯誤樣本驗證
struct BackendResponseTests {

    // spectra-scenario: backend-client-access / The published contract changes
    /// 驗證契約的錯誤樣本和多了欄位的未來版，讀出相同的錯誤代碼
    ///
    /// - Parameters:
    ///   - file: 樣本的檔名
    ///   - code: 預期的錯誤代碼
    /// - Throws: 讀取樣本失敗時丟出錯誤
    @Test(
        "錯誤樣本和未來版讀出相同的錯誤代碼",
        arguments: [
            ("error.json", "rates_unavailable"),
            ("error-unknown-code.json", "example_future_code"),
        ]
    )
    func errorCode_錯誤樣本與未來版_讀出相同的代碼(file: String, code: String) throws {
        // Given
        let files = [file, "future/\(file)"]

        // When
        let codes = try files.map {
            BackendResponse(
                statusCode: 503,
                body: try BackendClientTestSupport.contractSample($0)
            ).errorCode
        }

        // Then
        #expect(codes == [code, code])
    }

    /// 驗證只有 2xx 交出內容，其他狀態碼都是失敗並帶著原本的狀態碼
    ///
    /// - Parameters:
    ///   - statusCode: 收到的狀態碼
    ///   - failedStatusCode: 預期失敗帶著的狀態碼；預期成功時為 `nil`
    @Test(
        "只有 2xx 交出內容",
        arguments: [
            (199, 199), (200, nil), (201, nil), (299, nil), (300, 300), (399, 399),
        ] as [(Int, Int?)]
    )
    func successBody_狀態碼在範圍前後_只有2xx成功(statusCode: Int, failedStatusCode: Int?) {
        // Given
        let response = BackendResponse(statusCode: statusCode, body: Data("內容".utf8))
        var body: Data?
        var failure: ParityNetworkFailure?

        // When
        do {
            body = try response.successBody()
        } catch {
            failure = ParityNetworkFailure(error)
        }

        // Then
        #expect(failure?.statusCode == failedStatusCode)
        #expect(body == (failedStatusCode == nil ? Data("內容".utf8) : nil))
    }
}
