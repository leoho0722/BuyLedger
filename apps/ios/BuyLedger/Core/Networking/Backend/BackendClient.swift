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

    /// 後端主機名稱在 `Info.plist` 中的設定名稱
    static let hostConfigurationKey = "BACKEND_HOST"

    /// 送出一個請求並取得答覆
    ///
    /// - Parameter route: 要呼叫的路由
    /// - Returns: 401 以外的答覆，狀態碼不一定是 2xx
    /// - Throws: 主機名稱沒有設定或格式不對、傳輸失敗、連不上 App Check 或呼叫端被取消時丟出
    ///   `.transport(underlying:)`；拿不到 token，或換新 token 後仍回 401 時丟出
    ///   `.appVerificationFailed(underlying:)`
    var respond: Respond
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
        self.init(
            respond: { route throws(APIError) in
                let url = try Self.makeURL(
                    host: configurationStore.string(forKey: Self.hostConfigurationKey),
                    path: route.path
                )

                let firstToken = try await tokenSource.token(route.firstToken)
                let firstResponse = try await Self.send(
                    route,
                    to: url,
                    token: firstToken,
                    using: httpClient
                )
                guard firstResponse.statusCode == 401 else {
                    return firstResponse
                }

                // token 剛好過期或簽署的公鑰輪替時，換新就能通過
                let renewedToken = try await tokenSource.token(route.renewedToken)
                let secondResponse = try await Self.send(
                    route,
                    to: url,
                    token: renewedToken,
                    using: httpClient
                )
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

    /// `respond` 的函式型別
    typealias Respond = @Sendable (
        _ route: BackendRoute
    ) async throws(APIError) -> BackendResponse
}

#if DEBUG

// MARK: - Computed Properties

extension BackendClient {

    /// Preview 使用，每個請求都直接失敗，不連線
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "BackendClient.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            respond: { _ throws(APIError) in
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
    /// - Throws: 狀態碼不是 2xx 時丟出 `.http(statusCode:)`；其他失敗和 `respond` 相同
    func data(from route: BackendRoute) async throws(APIError) -> Data {
        let response = try await respond(route)
        guard 200...299 ~= response.statusCode else {
            throw .http(statusCode: response.statusCode)
        }
        return response.body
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
        let body = try await data(from: route)
        do {
            return try JSONDecoder().decode(type, from: body)
        } catch {
            throw .decoding(underlying: error as NSError)
        }
    }
}

// MARK: - Private Method

private extension BackendClient {

    /// 由設定的主機與固定的路徑組出網址
    ///
    /// - Parameters:
    ///   - host: 設定的主機名稱；沒有設定時為 `nil`
    ///   - path: 主機之後的路徑
    /// - Returns: HTTPS 網址
    /// - Throws: 主機名稱沒有設定、含不允許的字元或組不出網址時丟出 `.transport(underlying:)`，
    ///   訊息不含設定值
    static func makeURL(host: String?, path: String) throws(APIError) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.path = path
        guard let host, host.wholeMatch(of: /[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*/) != nil else {
            throw Self.invalidRequestError()
        }
        components.host = host
        guard let url = components.url else {
            throw Self.invalidRequestError()
        }
        return url
    }

    /// 送出一次請求
    ///
    /// - Parameters:
    ///   - route: 要呼叫的路由
    ///   - url: 完整的網址
    ///   - token: 放進標頭的 App Check token
    ///   - httpClient: 送出請求的 HTTP client
    /// - Returns: 任何狀態碼的答覆
    /// - Throws: 傳輸失敗或呼叫端已經被取消時丟出 `.transport(underlying:)`
    static func send(
        _ route: BackendRoute,
        to url: URL,
        token: String,
        using httpClient: any HTTPClientProtocol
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

    /// 建立組不出請求時的錯誤
    ///
    /// - Returns: 底層為診斷碼 6 的 `NSError` 的 `.transport(underlying:)`
    static func invalidRequestError() -> APIError {
        .transport(
            underlying: NSError(
                domain: "com.leoho.BuyLedger.networking",
                code: 6,
                userInfo: [NSLocalizedDescriptionKey: "後端主機名稱沒有設定或格式不對，無法建立請求。"]
            )
        )
    }
}
