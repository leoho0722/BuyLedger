//
//  HTTPClient.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/2.
//

import Foundation

// MARK: - Protocol

/// HTTP 傳輸介面；狀態碼的意義由呼叫端判斷
protocol HTTPClientProtocol: Sendable {

    /// 取得完整傳輸回應，不跟隨轉址
    ///
    /// - Parameter request: 要送出的 `URLRequest`
    /// - Returns: 任何狀態碼 (包含轉址) 的回應內容與 HTTP 回應資訊 (狀態碼、標頭)
    /// - Throws: 傳輸失敗或回應無法轉為 `HTTPURLResponse` 時丟出 `.transport(underlying:)`
    func data(for request: URLRequest) async throws(APIError) -> (Data, HTTPURLResponse)
}

// MARK: - Implementation

/// 使用注入的 `URLSession` 送出網路請求，並把傳輸失敗轉成 `APIError`
struct HTTPClient {

    // MARK: - Properties

    /// 實際送出網路請求的 `URLSession`，由 `init` 注入
    private let session: URLSession

    /// 拒絕轉址，請求標頭不會送到其他主機
    private let redirectRefusingDelegate = RedirectRefusingDelegate()

    // MARK: - Init

    /// 建立使用指定 `URLSession` 的 `HTTPClient`
    ///
    /// - Parameter session: 執行網路請求的 `URLSession`
    init(session: URLSession) {
        self.session = session
    }
}

// MARK: - HTTPClientProtocol

extension HTTPClient: HTTPClientProtocol {

    /// 以注入的 `URLSession` 取得回應並轉換傳輸錯誤
    ///
    /// - Parameter request: 直接交給 `URLSession` 執行的請求
    /// - Returns: `URLSession` 回傳的原始內容與 HTTP 回應資訊
    /// - Throws: `URLSession` 傳輸失敗時以 `NSError` 包裝為 `.transport(underlying:)`；
    ///   非 `HTTPURLResponse` 回應以診斷碼 1 的 `NSError` 包裝為 `.transport(underlying:)`
    func data(for request: URLRequest) async throws(APIError) -> (Data, HTTPURLResponse) {
        let result: (Data, URLResponse)
        do {
            result = try await session.data(for: request, delegate: redirectRefusingDelegate)
        } catch {
            throw .transport(underlying: error as NSError)
        }

        let (data, response) = result
        guard let httpResponse = response as? HTTPURLResponse else {
            throw Self.responseTypeMismatchError()
        }
        return (data, httpResponse)
    }
}

// MARK: - Private Method

private extension HTTPClient {

    /// 建立回應不是 `HTTPURLResponse` 時要丟出的錯誤
    ///
    /// - Returns: 底層為診斷碼 1 的 `NSError` 的 `.transport(underlying:)`
    static func responseTypeMismatchError() -> APIError {
        .transport(
            underlying: NSError(
                domain: "com.leoho.BuyLedger.networking",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "回應不是 HTTPURLResponse。"]
            )
        )
    }
}
