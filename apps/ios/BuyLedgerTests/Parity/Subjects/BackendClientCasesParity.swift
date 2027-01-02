//
//  BackendClientCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

@testable import BuyLedger

/// 後端請求的案例表：每一列是取 token 的結果與後端的答覆，結果是送出的次數與失敗的類別
struct BackendClientCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "backend-client-cases"

    /// 輸入是後端的答覆原文，不是公式資料，所以不檢查公式的輸入規則
    let appliesInputRules = false
}

// MARK: - Nested Types

extension BackendClientCasesParity {

    /// 案例輸入
    struct Input: Codable {

        /// 呼叫的路由
        var route: Route

        /// 依序取 token 的結果
        var tokens: [TokenOutcome]

        /// 依序收到的答覆；缺值代表連線中斷
        var responses: [ParityHTTPResponse?]
    }

    /// 案例使用的路由
    enum Route: String, Codable {

        /// 匯率，和幣別清單的行為相同
        case exchangeRates

        /// AI 摘要的憑證
        case aiCredentials
    }

    /// App Check 對一次要求的答覆
    enum TokenOutcome: String, Codable {

        /// 取得 token
        case token

        /// 連不上 App Check 的伺服器
        case serverUnreachable

        /// 裝置不支援驗證
        case attestationNotSupported
    }

    /// 要求的 token 種類
    enum TokenKind: String, Codable {

        /// 可以重複使用，沒過期時不換新
        case cached

        /// 可以重複使用，一律換新
        case renewed

        /// 有效時間較短，每次都是新的
        case limitedUse
    }

    /// 案例結果
    struct Expected: Codable {

        /// 依序要求的 token 種類
        var tokenRequests: [TokenKind]

        /// 送到後端的請求次數
        var requestCount: Int

        /// 呼叫端收到的內容標記；失敗時為缺值
        @ExplicitNull var marker: String?

        /// 失敗的類別；成功時為缺值
        @ExplicitNull var failure: ParityNetworkFailure?
    }

    /// 案例使用的回應內容
    private struct MarkedBody: Decodable {

        /// 用來分辨收到哪一次答覆的標記
        let marker: String
    }
}

// MARK: - ParitySubjectProtocol

extension BackendClientCasesParity: ParitySubjectProtocol {

    /// 先是送出與重試的規則，再是答覆內容的分類
    var cases: [ParityCase<Input>] {
        attemptCases + answerCases
    }

    /// 以現行的 `BackendClient` 執行案例
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 要求的 token、送出的次數與結果
    /// - Throws: 回應無法建立時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) async throws(ParityFixtureError) -> Expected {
        let httpClient = MockHTTPClient()
        do {
            httpClient.queuedDataResults = try input.responses.map(dataResult(of:))
        } catch {
            throw .invalidInput(reason: "\(error)")
        }
        let configurationStore = MockAppConfigurationStore()
        configurationStore.stringResult = [
            BackendClient.ConfigurationKey.host.rawValue: "backend.example.invalid"
        ]
        let tokenRequests = LockedValue<[TokenKind]>([])
        let outcomes = input.tokens
        let client = BackendClient(
            httpClient: httpClient,
            configurationStore: configurationStore,
            tokenSource: AppCheckTokenSource(clock: ManualClock()) { request, completion in
                let index = tokenRequests.withValue { requests in
                    requests.append(kind(of: request))
                    return requests.count - 1
                }
                completion(answer(outcomes.indices.contains(index) ? outcomes[index] : nil))
            }
        )

        do throws(APIError) {
            let body = try await client.value(MarkedBody.self, from: route(input.route))
            return Expected(
                tokenRequests: tokenRequests.value,
                requestCount: httpClient.dataCallCount,
                marker: body.marker,
                failure: nil
            )
        } catch {
            return Expected(
                tokenRequests: tokenRequests.value,
                requestCount: httpClient.dataCallCount,
                marker: nil,
                failure: ParityNetworkFailure(error)
            )
        }
    }
}

// MARK: - Private Method

private extension BackendClientCasesParity {

    /// 送出幾次與要求哪一種 token
    var attemptCases: [ParityCase<Input>] {
        [
            request("success", responses: [marked("first")]),
            request(
                "status 401, then success with a renewed token",
                tokens: [.token, .token],
                responses: [unauthorized, marked("second")]
            ),
            request(
                "status 401 for both tokens",
                tokens: [.token, .token],
                responses: [unauthorized, unauthorized]
            ),
            request(
                "status 401, then status 503",
                tokens: [.token, .token],
                responses: [unauthorized, unavailable]
            ),
            request(
                "status 401, then App Check cannot be reached",
                tokens: [.token, .serverUnreachable],
                responses: [unauthorized]
            ),
            request("status 503", responses: [unavailable]),
            request("connection lost", responses: [nil]),
            request("App Check cannot be reached", tokens: [.serverUnreachable], responses: []),
            request("attestation not supported", tokens: [.attestationNotSupported], responses: []),
            request("credential", route: .aiCredentials, responses: [marked("first")]),
            request(
                "credential, status 401, then success with another limited-use token",
                route: .aiCredentials,
                tokens: [.token, .token],
                responses: [unauthorized, marked("second")]
            ),
        ]
    }

    /// 依狀態碼與內容分類的答覆
    var answerCases: [ParityCase<Input>] {
        [
            request(
                "status 429 of the API gateway",
                responses: [
                    ParityHTTPResponse(statusCode: 429, body: #"{"message":"Too Many Requests"}"#)
                ]
            ),
            request(
                "status 503 with an unknown error code",
                responses: [
                    ParityHTTPResponse(
                        statusCode: 503,
                        body: #"{"error":{"code":"added_later","message":"Added later."}}"#
                    )
                ]
            ),
            request(
                "status 200 with another shape",
                responses: [ParityHTTPResponse(body: #"{"unexpected":true}"#)]
            ),
            request(
                "status 200 that is not json",
                responses: [ParityHTTPResponse(body: "<html></html>")]
            ),
        ]
    }

    /// 後端沒有接受 token 的答覆
    var unauthorized: ParityHTTPResponse {
        ParityHTTPResponse(
            statusCode: 401,
            body: #"{"error":{"code":"app_check_invalid","message":"Rejected."}}"#
        )
    }

    /// 後端暫時不能用的答覆，沒有內容
    var unavailable: ParityHTTPResponse {
        ParityHTTPResponse(statusCode: 503, body: "")
    }

    /// 建立一個案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - route: 呼叫的路由
    ///   - tokens: 依序取 token 的結果
    ///   - responses: 依序收到的答覆，`nil` 代表連線中斷
    /// - Returns: 後端請求的案例
    func request(
        _ name: String,
        route: Route = .exchangeRates,
        tokens: [TokenOutcome] = [.token],
        responses: [ParityHTTPResponse?]
    ) -> ParityCase<Input> {
        ParityCase(name: name, input: Input(route: route, tokens: tokens, responses: responses))
    }

    /// 建立帶標記的成功答覆
    ///
    /// - Parameter marker: 內容標記
    /// - Returns: HTTP 200 的答覆
    func marked(_ marker: String) -> ParityHTTPResponse {
        ParityHTTPResponse(body: #"{"marker":"\#(marker)"}"#)
    }

    /// 把案例的路由換成正式的路由
    ///
    /// - Parameter route: 案例的路由
    /// - Returns: `BackendClient` 使用的路由
    func route(_ route: Route) -> BackendRoute {
        switch route {
        case .exchangeRates:
            return .exchangeRates(base: .twd)

        case .aiCredentials:
            return .aiCredentials(body: Data("{}".utf8))
        }
    }

    /// 把要求的 token 寫成案例表的名稱
    ///
    /// - Parameter request: 要求的 token
    /// - Returns: 案例表的 token 種類
    func kind(of request: AppCheckTokenKind) -> TokenKind {
        switch request {
        case .cached:
            return .cached

        case .renewed:
            return .renewed

        case .limitedUse:
            return .limitedUse
        }
    }

    /// 把案例的結果換成 App Check 的答覆
    ///
    /// - Parameter outcome: 案例的結果；案例沒有準備時為 `nil`
    /// - Returns: 假的 token 或 App Check 的錯誤
    func answer(_ outcome: TokenOutcome?) -> AppCheckTokenSource.Answer {
        switch outcome {
        case .token:
            return .success("test-token")

        case .serverUnreachable:
            return .failure(AppCheckTestSupport().makeError(code: .serverUnreachable))

        case .attestationNotSupported:
            return .failure(AppCheckTestSupport().makeError(code: .unsupported))

        case nil:
            return .failure(TestErrors().makeUnderlyingError(message: "案例沒有準備這一次的 token"))
        }
    }

    /// 把案例的答覆換成 HTTP client 的結果
    ///
    /// - Parameter response: 案例的答覆，`nil` 代表連線中斷
    /// - Returns: HTTP client 要回傳的結果
    /// - Throws: 無法建立 `HTTPURLResponse` 時丟出錯誤
    func dataResult(
        of response: ParityHTTPResponse?
    ) throws -> Result<(Data, HTTPURLResponse), APIError> {
        guard let response else {
            return .failure(
                .transport(underlying: TestErrors().makeUnderlyingError(message: "連線中斷"))
            )
        }
        return .success(
            try BackendClientTestSupport().makeHTTPResponse(
                body: Data(response.body.utf8),
                statusCode: response.statusCode
            )
        )
    }
}
