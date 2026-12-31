//
//  BackendClient.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// 呼叫 BuyLedger 後端的唯一出口：組出網址、附上 App Check token 並把失敗分類
///
/// 失敗直接交給呼叫端，不自動重試；唯一的例外是後端回 401 時，換新 token 再送一次
struct BackendClient: Sendable {

    // MARK: - Properties

    /// 送出一個請求並取得答覆
    ///
    /// - Parameter route: 要呼叫的路由
    /// - Returns: 401 以外的答覆，狀態碼不一定是 2xx
    /// - Throws: 主機名稱沒有設定或格式不對、傳輸失敗、連不上 App Check 或呼叫端被取消時丟出
    ///   `.transport(underlying:)`；拿不到 token，或換新 token 後仍回 401 時丟出
    ///   `.appVerificationFailed(underlying:)`
    var fetchResponse: FetchResponse
}

// MARK: - Init

extension BackendClient {

    /// 建立正式實作
    ///
    /// - Parameters:
    ///   - httpClient: 送出請求的 HTTP client
    ///   - configurationStore: 提供後端主機名稱的設定來源
    ///   - tokenSource: 取得 App Check token
    init(
        httpClient: any HTTPClientProtocol,
        configurationStore: any AppConfigurationStoreProtocol,
        tokenSource: AppCheckTokenSource
    ) {
        let urlBuilder = RouteURLBuilder(configurationStore: configurationStore)
        let sender = RequestSender(httpClient: httpClient)
        self.init(
            fetchResponse: { route throws(APIError) in
                let url = try urlBuilder.makeURL(for: route)

                let firstToken = try await tokenSource.token(route.firstTokenKind)
                let firstResponse = try await sender.send(route, to: url, token: firstToken)
                guard firstResponse.statusCode == 401 else {
                    return firstResponse
                }

                // token 剛好過期或簽署的公鑰輪替時，換新就能通過
                let renewedToken = try await tokenSource.token(route.retryTokenKind)
                let secondResponse = try await sender.send(route, to: url, token: renewedToken)
                guard secondResponse.statusCode != 401 else {
                    throw .appVerificationFailed(underlying: nil)
                }
                return secondResponse
            }
        )
    }
}

// MARK: - Nested Types

extension BackendClient {

    /// `fetchResponse` 的函式型別
    typealias FetchResponse = @Sendable (
        _ route: BackendRoute
    ) async throws(APIError) -> BackendResponse

    /// `BackendClient` 讀取的設定在 `Info.plist` 中的名稱
    enum ConfigurationKey: String {

        /// 後端主機名稱
        case host = "BACKEND_HOST"
    }

    /// 由設定的主機與路由的路徑組出網址
    private struct RouteURLBuilder: Sendable {

        /// 提供後端主機名稱的設定來源
        let configurationStore: any AppConfigurationStoreProtocol

        /// 組出呼叫一個路由的網址
        ///
        /// - Parameter route: 要呼叫的路由
        /// - Returns: HTTPS 網址
        /// - Throws: 主機名稱沒有設定、含不允許的字元或組不出網址時丟出 `.transport(underlying:)`，
        ///   訊息不含設定值
        func makeURL(for route: BackendRoute) throws(APIError) -> URL {
            var components = URLComponents()
            components.scheme = "https"
            components.host = validHost
            components.path = route.path
            guard components.host != nil, let url = components.url else {
                throw .transport(
                    underlying: NSError(
                        domain: "com.leoho.BuyLedger.networking",
                        code: 6,
                        userInfo: [
                            NSLocalizedDescriptionKey: "後端主機名稱沒有設定或格式不對，無法建立請求。",
                        ]
                    )
                )
            }
            return url
        }

        /// 設定的主機名稱；沒有設定或含不允許的字元時為 `nil`
        private var validHost: String? {
            let host = configurationStore.string(forKey: ConfigurationKey.host.rawValue)
            return host?.wholeMatch(of: /[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*/) == nil ? nil : host
        }
    }

    /// 以同一個 HTTP client 送出請求
    private struct RequestSender: Sendable {

        /// 送出請求的 HTTP client
        let httpClient: any HTTPClientProtocol

        /// 送出一次請求
        ///
        /// - Parameters:
        ///   - route: 要呼叫的路由
        ///   - url: 完整的網址
        ///   - token: 放進標頭的 App Check token
        /// - Returns: 任何狀態碼的答覆
        /// - Throws: 傳輸失敗或呼叫端已經被取消時丟出 `.transport(underlying:)`
        func send(
            _ route: BackendRoute,
            to url: URL,
            token: String
        ) async throws(APIError) -> BackendResponse {
            // 畫面已經關閉時不再送出，取 token 期間的取消也在這裡擋下
            guard !Task.isCancelled else {
                throw .transport(underlying: CancellationError() as NSError)
            }

            var headers = ["X-Firebase-AppCheck": token]
            if route.body != nil {
                headers["Content-Type"] = "application/json"
            }
            let request = URLRequestBuilder(url: url, timeout: 15)
                .method(route.method)
                .headers(headers)
                .body(route.body)
                .build()
            let (body, response) = try await httpClient.data(for: request)
            return BackendResponse(statusCode: response.statusCode, body: body)
        }
    }
}

#if DEBUG

// MARK: - Computed Properties

extension BackendClient {

    /// Preview 使用，每個請求都直接失敗，不連線
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "BackendClient.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            fetchResponse: { _ throws(APIError) in
                throw .transport(
                    underlying: NSError(
                        domain: "com.leoho.BuyLedger.networking",
                        code: 2,
                        userInfo: [NSLocalizedDescriptionKey: "Preview 不會呼叫後端。"]
                    )
                )
            }
        )
    }
}

#endif

// MARK: - Internal Method

extension BackendClient {

    /// 送出一個請求並取得 2xx 的內容
    ///
    /// - Parameter route: 要呼叫的路由
    /// - Returns: 回應內容
    /// - Throws: 狀態碼不是 2xx 時丟出 `.http(statusCode:)`；其他失敗和 `fetchResponse` 相同
    func data(from route: BackendRoute) async throws(APIError) -> Data {
        try await fetchResponse(route).successBody()
    }

    /// 送出一個請求並把 2xx 的內容解碼成指定的型別，不認得的欄位會略過
    ///
    /// - Parameters:
    ///   - type: 目標解碼型別
    ///   - route: 要呼叫的路由
    /// - Returns: 解碼後的值
    /// - Throws: 解碼失敗時丟出 `.decoding(underlying:)`；其他失敗和 `data(from:)` 相同
    func value<Value: Decodable>(
        _ type: Value.Type,
        from route: BackendRoute
    ) async throws(APIError) -> Value {
        try await fetchResponse(route).value(type)
    }
}
