//
//  MockURLProtocol.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/27.
//

import Foundation

/// 依授權標頭回傳固定 HTTP 回應或傳輸錯誤的 `URLProtocol` 替身
///
/// - Note: URL Loading System 在其他執行緒呼叫，可變狀態只有 `LockedValue` 保護的靜態回應表，故標記 `@unchecked Sendable`
final class MockURLProtocol: URLProtocol, @unchecked Sendable {

    // MARK: - Properties

    /// 依授權標頭索引、尚未被請求取用的結果
    private static let resultsState = LockedValue<[String: StubResult]>([:])
}

// MARK: - Nested Types

extension MockURLProtocol {

    /// 單次請求的結果
    enum StubResult: Sendable {

        /// 收到完整的回應
        ///
        /// - Parameters:
        ///   - statusCode: HTTP 狀態碼
        ///   - body: 回應內容
        case response(statusCode: Int, body: Data)

        /// 收到狀態碼 302 的回應，要求改向另一個網址請求
        ///
        /// - Parameter destination: 新的網址
        case redirect(to: URL)

        /// 收到回應之前傳輸失敗
        ///
        /// - Parameters:
        ///   - domain: 底層 `NSError` 的網域
        ///   - code: 底層 `NSError` 的代碼
        case failure(domain: String, code: Int)
    }
}

// MARK: - Internal Method

extension MockURLProtocol {

    /// 設定指定請求的結果，以授權標頭比對
    ///
    /// - Parameters:
    ///   - request: 之後會送出的請求；沒有授權標頭時不設定，送出時會失敗
    ///   - result: 固定的結果
    static func setStub(for request: URLRequest, result: StubResult) {
        guard let authorization = request.value(forHTTPHeaderField: "Authorization") else {
            return
        }
        resultsState.withValue { $0[authorization] = result }
    }
}

// MARK: - URLProtocol

extension MockURLProtocol {

    /// 接受所有請求，交由此 protocol 處理
    ///
    /// - Parameter request: `URLSession` 提供的請求
    /// - Returns: 固定回傳 `true`
    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    /// 原樣使用測試請求
    ///
    /// - Parameter request: `URLSession` 提供的請求
    /// - Returns: 未修改的請求
    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    /// 取出並移除授權標頭對應的結果並回報；找不到結果時回報錯誤
    override func startLoading() {
        let authorization = request.value(forHTTPHeaderField: "Authorization") ?? ""
        switch Self.resultsState.withValue({ $0.removeValue(forKey: authorization) }) {
        case .response(let statusCode, let body):
            guard let url = request.url,
                  let response = HTTPURLResponse(
                      url: url,
                      statusCode: statusCode,
                      httpVersion: "HTTP/1.1",
                      headerFields: nil
                  ) else {
                reportMissingResult()
                return
            }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)

        case .redirect(let destination):
            guard let url = request.url,
                  let response = HTTPURLResponse(
                      url: url,
                      statusCode: 302,
                      httpVersion: "HTTP/1.1",
                      headerFields: ["Location": destination.absoluteString]
                  ) else {
                reportMissingResult()
                return
            }
            var redirectedRequest = request
            redirectedRequest.url = destination
            client?.urlProtocol(
                self,
                wasRedirectedTo: redirectedRequest,
                redirectResponse: response
            )
            // 用戶端拒絕轉址時，系統改用這個回應結束請求
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocolDidFinishLoading(self)

        case .failure(let domain, let code):
            client?.urlProtocol(self, didFailWithError: NSError(domain: domain, code: code))

        case nil:
            reportMissingResult()
        }
    }

    /// 略過停止載入的處理，結果已於 `startLoading()` 中同步回報
    override func stopLoading() {
    }
}

// MARK: - Private Method

private extension MockURLProtocol {

    /// 回報沒有設定結果的錯誤
    func reportMissingResult() {
        client?.urlProtocol(
            self,
            didFailWithError: NSError(
                domain: "com.leoho.BuyLedgerTests.mock-url-protocol",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "找不到符合授權標頭的 URLProtocol 回應。"]
            )
        )
    }
}
