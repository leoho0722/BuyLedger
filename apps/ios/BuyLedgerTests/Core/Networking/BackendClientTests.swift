//
//  BackendClientTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `BackendClient` 的單元測試，涵蓋請求的組成、主機名稱的檢查與取消；重試與錯誤分類由案例表涵蓋
@Suite(.timeLimit(.hangLimit))
struct BackendClientTests {

    // spectra-scenario: backend-client-access / Loading exchange rates
    // spectra-scenario: api-key-handling / A backend request carries its token in a header
    // spectra-scenario: api-key-handling / No request path embeds a credential
    /// 驗證匯率請求的網址、方法、標頭與逾時，token 只出現在標頭
    ///
    /// - Throws: 建立測試回應失敗，或沒有送出請求時丟出錯誤
    @Test
    func fetchResponse_匯率_送出一個帶token標頭的請求() async throws {
        // Given
        let httpClient = try makeHTTPClient(statusCodes: [200])
        let client = BackendClientTestSupport().makeClient(httpClient: httpClient)

        // When
        _ = try await client.fetchResponse(.exchangeRates(base: .twd))

        // Then
        let request = try #require(httpClient.dataReceivedArguments.first)
        #expect(httpClient.dataCallCount == 1)
        #expect(
            request.url?.absoluteString
                == "https://backend.example.invalid/v1/exchange-rates/TWD"
        )
        #expect(request.httpMethod == "GET")
        #expect(request.timeoutInterval == 15)
        #expect(request.httpBody == nil)
        #expect(
            request.allHTTPHeaderFields == ["X-Firebase-AppCheck": AppCheckTestSupport().token]
        )
    }

    /// 驗證模型選單的網址與方法，沒有請求內容
    ///
    /// - Throws: 建立測試回應失敗，或沒有送出請求時丟出錯誤
    @Test
    func fetchResponse_模型選單_以GET送出() async throws {
        // Given
        let httpClient = try makeHTTPClient(statusCodes: [200])
        let client = BackendClientTestSupport().makeClient(httpClient: httpClient)

        // When
        _ = try await client.fetchResponse(.aiModels)

        // Then
        let request = try #require(httpClient.dataReceivedArguments.first)
        #expect(request.url?.absoluteString == "https://backend.example.invalid/v1/ai-models")
        #expect(request.httpMethod == "GET")
        #expect(request.httpBody == nil)
    }

    // spectra-scenario: network-error-handling / Request assembly preserves caller inputs
    /// 驗證憑證請求以 POST 送出 JSON 內容，網址、標頭與逾時和其他路由相同
    ///
    /// - Throws: 建立測試回應失敗，或沒有送出請求時丟出錯誤
    @Test
    func fetchResponse_AI憑證_送出JSON內容() async throws {
        // Given
        let httpClient = try makeHTTPClient(statusCodes: [200])
        let client = BackendClientTestSupport().makeClient(httpClient: httpClient)
        let body = Data(#"{"provider":"anthropic"}"#.utf8)

        // When
        _ = try await client.fetchResponse(.aiCredentials(body: body))

        // Then
        let request = try #require(httpClient.dataReceivedArguments.first)
        #expect(
            request.url?.absoluteString
                == "https://backend.example.invalid/v1/ai-credentials"
        )
        #expect(request.httpMethod == "POST")
        #expect(request.timeoutInterval == 15)
        #expect(request.httpBody == body)
        #expect(
            request.allHTTPHeaderFields == [
                "Content-Type": "application/json",
                "X-Firebase-AppCheck": AppCheckTestSupport().token,
            ]
        )
    }

    // spectra-scenario: backend-client-access / Requesting an AI credential
    /// 驗證憑證使用有效時間較短的 token，其他路由使用一般的 token
    ///
    /// - Throws: 建立測試回應或請求失敗時丟出錯誤
    @Test
    func fetchResponse_憑證與其他路由_使用不同的token() async throws {
        // Given
        let requests = LockedValue<[AppCheckTokenKind]>([])
        let client = BackendClientTestSupport().makeClient(
            httpClient: try makeHTTPClient(statusCodes: [200, 200, 200, 200]),
            tokenSource: AppCheckTestSupport().makeTokenSource(recording: requests)
        )

        // When
        _ = try await client.fetchResponse(.aiCredentials(body: Data()))
        _ = try await client.fetchResponse(.exchangeRates(base: .twd))
        _ = try await client.fetchResponse(.currencies)
        _ = try await client.fetchResponse(.aiModels)

        // Then
        #expect(requests.value == [.limitedUse, .cached, .cached, .cached])
    }

    // spectra-scenario: backend-client-access / The backend rejects an old token
    /// 驗證第一次回 401 時，憑證再取一個有效時間較短的 token，其他路由要求換新
    ///
    /// - Throws: 建立測試回應或請求失敗時丟出錯誤
    @Test
    func fetchResponse_第一次回401_依路由再取token() async throws {
        // Given
        let requests = LockedValue<[AppCheckTokenKind]>([])
        let client = BackendClientTestSupport().makeClient(
            httpClient: try makeHTTPClient(statusCodes: [401, 200, 401, 200, 401, 200, 401, 200]),
            tokenSource: AppCheckTestSupport().makeTokenSource(recording: requests)
        )

        // When
        _ = try await client.fetchResponse(.aiCredentials(body: Data()))
        _ = try await client.fetchResponse(.exchangeRates(base: .twd))
        _ = try await client.fetchResponse(.currencies)
        _ = try await client.fetchResponse(.aiModels)

        // Then
        #expect(
            requests.value == [
                .limitedUse, .limitedUse, .cached, .renewed, .cached, .renewed, .cached, .renewed,
            ]
        )
    }

    /// 驗證可以使用含數字、連字號與大寫的主機名稱，雲端服務給的名稱會用到這些字元
    ///
    /// - Parameter host: 設定的主機名稱
    /// - Throws: 建立測試回應或請求失敗時丟出錯誤
    @Test(arguments: [
        "abc123.execute-api.ap-northeast-1.amazonaws.com", "Backend-2.example.invalid", "localhost",
    ])
    func fetchResponse_主機名稱正確_送到設定的主機(host: String) async throws {
        // Given
        let httpClient = try makeHTTPClient(statusCodes: [200])
        let client = BackendClientTestSupport().makeClient(host: host, httpClient: httpClient)

        // When
        _ = try await client.fetchResponse(.currencies)

        // Then
        let request = try #require(httpClient.dataReceivedArguments.first)
        #expect(request.url?.absoluteString == "https://\(host)/v1/currencies")
    }

    // spectra-scenario: backend-client-access / A fresh clone without a configured host
    // spectra-scenario: network-error-handling / An invalid backend host is rejected without showing it
    /// 驗證主機名稱沒有設定、含不允許的字元或 punycode 解不開時，不取 token 也不送出請求，錯誤文字不含設定值
    ///
    /// - Parameter host: 設定的主機名稱
    /// - Throws: 沒有丟出錯誤時由 `#require` 丟出測試斷言錯誤
    @Test(arguments: [
        nil, "", " ", "backend example.invalid", "backend.example.invalid/path",
        "backend.example.invalid\n", "user@backend.example.invalid", "backend.example.invalid:443",
        "https://backend.example.invalid", "backend..example", "$(BACKEND_HOST)",
        "xn--a",
    ])
    func fetchResponse_主機名稱不正確_不送出請求(host: String?) async throws {
        // Given
        let httpClient = try makeHTTPClient(statusCodes: [200])
        let requests = LockedValue<[AppCheckTokenKind]>([])
        let client = BackendClientTestSupport().makeClient(
            host: host,
            httpClient: httpClient,
            tokenSource: AppCheckTestSupport().makeTokenSource(recording: requests)
        )

        // When
        let failure = await failure { () async throws(APIError) in
            _ = try await client.fetchResponse(.currencies)
        }

        // Then
        let error = try #require(failure)
        #expect(ParityNetworkFailure(error).kind == .transport)
        #expect(httpClient.dataCallCount == 0)
        #expect(requests.value.isEmpty)
        if let host, !host.trimmingCharacters(in: .whitespaces).isEmpty {
            #expect(!String(reflecting: error).contains(host))
        }
    }

    // spectra-scenario: backend-client-access / The screen closes between the two attempts
    /// 驗證換 token 的期間呼叫端被取消時立刻返回，不送出第二次請求
    ///
    /// - Throws: 建立測試回應失敗，或沒有丟出錯誤時丟出錯誤
    @Test
    func fetchResponse_換token時取消_不送出第二次請求() async throws {
        // Given
        let httpClient = try makeHTTPClient(statusCodes: [401, 200])
        let isRenewing = Signal()
        let client = BackendClientTestSupport().makeClient(
            httpClient: httpClient,
            tokenSource: AppCheckTokenSource(clock: ManualClock()) { request, completion in
                guard request == .renewed else {
                    completion(.success(AppCheckTestSupport().token))
                    return
                }
                // 不呼叫 completion，代表 App Check 一直沒有答覆
                isRenewing.send()
            }
        )
        let task = Task {
            await failure { () async throws(APIError) in
                _ = try await client.fetchResponse(.currencies)
            }
        }
        await isRenewing.wait()

        // When
        task.cancel()
        let failure = await task.value

        // Then
        let error = try #require(failure)
        #expect(ParityNetworkFailure(error).kind == .transport)
        #expect(httpClient.dataCallCount == 1)
    }

    // spectra-scenario: backend-client-access / The screen closes between the two attempts
    /// 驗證拿到 token 時呼叫端已經取消，就不送出接下來的請求
    ///
    /// - Parameter scenario: 取消發生在哪一次取 token，與預期送出的次數
    /// - Throws: 建立測試回應失敗，或沒有丟出錯誤時丟出錯誤
    @Test(arguments: [
        CancellationScenario(cancelledRequest: .cached, expectedRequestCount: 0),
        CancellationScenario(cancelledRequest: .renewed, expectedRequestCount: 1),
    ])
    func fetchResponse_拿到token時已經取消_不再送出(scenario: CancellationScenario) async throws {
        // Given
        let httpClient = try makeHTTPClient(statusCodes: [401, 200])
        let client = BackendClientTestSupport().makeClient(
            httpClient: httpClient,
            tokenSource: AppCheckTokenSource(
                token: { request throws(APIError) in
                    if request == scenario.cancelledRequest {
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                    return AppCheckTestSupport().token
                }
            )
        )

        // When
        let failure = await Task {
            await failure { () async throws(APIError) in
                _ = try await client.fetchResponse(.currencies)
            }
        }
        .value

        // Then
        let error = try #require(failure)
        #expect(ParityNetworkFailure(error).kind == .transport)
        #expect(httpClient.dataCallCount == scenario.expectedRequestCount)
    }

    // spectra-scenario: backend-client-access / A later backend answers with a new error code
    /// 驗證不認得的錯誤代碼和沒有內容的答覆得到相同的結果
    ///
    /// - Throws: 讀取樣本、建立測試回應失敗，或沒有丟出錯誤時丟出錯誤
    @Test
    func data_不認得的錯誤代碼_和沒有內容相同() async throws {
        // Given
        let sample = try Data(
            contentsOf: TestPaths().backendContract.appending(path: "error-unknown-code.json")
        )
        var statusCodes: [Int?] = []

        // When
        for body in [sample, Data()] {
            let httpClient = MockHTTPClient()
            httpClient.dataResult = .success(
                try BackendClientTestSupport().makeHTTPResponse(body: body, statusCode: 503)
            )
            let client = BackendClientTestSupport().makeClient(httpClient: httpClient)
            let failure = await failure { () async throws(APIError) in
                _ = try await client.data(from: .currencies)
            }
            statusCodes.append(ParityNetworkFailure(try #require(failure)).statusCode)
        }

        // Then
        #expect(statusCodes == [503, 503])
    }

    // spectra-scenario: network-error-handling / No error path reproduces a key
    /// 驗證每一種失敗的類別，錯誤文字都不含送出的 token
    ///
    /// - Parameter scenario: 失敗的情境
    /// - Throws: 建立測試回應失敗，或沒有丟出錯誤時丟出錯誤
    @Test(arguments: FailureScenario.all)
    func value_各種失敗_錯誤不含token(scenario: FailureScenario) async throws {
        // Given
        let httpClient = try BackendClientTestSupport().makeHTTPClient(
            respondingWith: scenario.response
        )
        let client = BackendClientTestSupport().makeClient(httpClient: httpClient)

        // When
        let failure = await failure { () async throws(APIError) in
            _ = try await client.value([String].self, from: .currencies)
        }

        // Then
        let error = try #require(failure)
        #expect(!httpClient.dataReceivedArguments.isEmpty)
        #expect(ParityNetworkFailure(error).kind == scenario.expectedKind)
        #expect(!String(reflecting: error).contains(AppCheckTestSupport().token))
    }

    /// 驗證傳輸失敗時原樣交出底層的錯誤，網域、代碼與說明都不變
    ///
    /// - Throws: 沒有丟出錯誤或沒有底層錯誤時丟出錯誤
    @Test
    func fetchResponse_傳輸失敗_保留底層的錯誤() async throws {
        // Given
        let expected = TestErrors().makeUnderlyingError(message: "連線中斷")
        let httpClient = MockHTTPClient()
        httpClient.dataResult = .failure(.transport(underlying: expected))
        let client = BackendClientTestSupport().makeClient(httpClient: httpClient)

        // When
        let failure = await failure { () async throws(APIError) in
            _ = try await client.fetchResponse(.currencies)
        }

        // Then
        let error = try #require(failure)
        #expect(ParityNetworkFailure(error).kind == .transport)
        let underlying = try #require(error.underlyingError)
        #expect(underlying.domain == expected.domain)
        #expect(underlying.code == expected.code)
        #expect(underlying.localizedDescription == expected.localizedDescription)
    }

    // spectra-scenario: network-error-handling / An app verification failure keeps the App Check error
    /// 驗證後端拒絕換新的 token 時沒有底層錯誤，診斷時才分得出不是 App Check 給不出 token
    ///
    /// - Throws: 建立測試回應失敗，或沒有丟出錯誤時丟出錯誤
    @Test
    func fetchResponse_兩次都是401_沒有底層錯誤() async throws {
        // Given
        let client = BackendClientTestSupport().makeClient(
            httpClient: try BackendClientTestSupport().makeHTTPClient(
                respondingWith: FailureScenario.rejectedTwice.response
            )
        )

        // When
        let failure = await failure { () async throws(APIError) in
            _ = try await client.fetchResponse(.currencies)
        }

        // Then
        let error = try #require(failure)
        #expect(ParityNetworkFailure(error).kind == .appVerification)
        #expect(error.underlyingError == nil)
    }

    // spectra-scenario: network-error-handling / A decoding failure keeps the decoding error
    /// 驗證內容不符時帶著解碼器回報的錯誤
    ///
    /// - Throws: 建立測試回應失敗，或沒有丟出錯誤時丟出錯誤
    @Test
    func value_內容不符_帶著解碼的錯誤() async throws {
        // Given
        let client = BackendClientTestSupport().makeClient(
            httpClient: try BackendClientTestSupport().makeHTTPClient(
                respondingWith: FailureScenario.unexpectedContent.response
            )
        )
        let expected = try #require(
            #expect(throws: DecodingError.self) {
                try JSONDecoder().decode([String].self, from: Data("{}".utf8))
            }
        ) as NSError

        // When
        let failure = await failure { () async throws(APIError) in
            _ = try await client.value([String].self, from: .currencies)
        }

        // Then
        let error = try #require(failure)
        let underlying = try #require(error.underlyingError)
        #expect(underlying.domain == expected.domain)
        #expect(underlying.code == expected.code)
        #expect(underlying.localizedDescription == expected.localizedDescription)
    }
}

// MARK: - Nested Types

extension BackendClientTests {

    /// 呼叫端在取得 token 時被取消的情境
    struct CancellationScenario: Sendable {

        /// 取得哪一種 token 時取消
        let cancelledRequest: AppCheckTokenKind

        /// 預期送出的請求次數
        let expectedRequestCount: Int
    }

    /// 送出請求之後失敗的情境
    struct FailureScenario: CustomTestStringConvertible, Sendable {

        /// 狀態碼 200，內容不是預期的格式
        static let unexpectedContent = Self(
            testDescription: "狀態碼 200，內容不是預期的格式",
            response: ParityHTTPResponse(statusCode: 200, body: "{}"),
            expectedKind: .decoding
        )

        /// 換新 token 之後仍回 401
        static let rejectedTwice = Self(
            testDescription: "換新 token 之後仍回 401",
            response: ParityHTTPResponse(statusCode: 401, body: ""),
            expectedKind: .appVerification
        )

        /// 所有要驗證的失敗情境
        static let all: [FailureScenario] = [
            Self(testDescription: "連線中斷", response: nil, expectedKind: .transport),
            Self(
                testDescription: "後端暫時不能用 (狀態碼 503)",
                response: ParityHTTPResponse(statusCode: 503, body: ""),
                expectedKind: .http
            ),
            unexpectedContent,
            rejectedTwice,
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 後端的回應，`nil` 代表傳輸失敗
        let response: ParityHTTPResponse?

        /// 預期的失敗類別
        let expectedKind: ParityNetworkFailure.Kind
    }
}

// MARK: - Private Method

private extension BackendClientTests {

    /// 建立依序以指定的狀態碼作答的 HTTP client
    ///
    /// - Parameter statusCodes: 依序回傳的狀態碼，內容都是空的
    /// - Returns: 已設定答覆的 HTTP client
    /// - Throws: 回應無法建立時由 `#require` 丟出測試斷言錯誤
    func makeHTTPClient(statusCodes: [Int]) throws -> MockHTTPClient {
        let httpClient = MockHTTPClient()
        httpClient.queuedDataResults = try statusCodes.map { statusCode in
            .success(
                try BackendClientTestSupport().makeHTTPResponse(
                    body: Data(),
                    statusCode: statusCode
                )
            )
        }
        return httpClient
    }

    /// 執行操作並取得它丟出的錯誤
    ///
    /// - Parameter operation: 預期會失敗的操作
    /// - Returns: 丟出的錯誤；沒有失敗時為 `nil`
    func failure(
        of operation: @Sendable () async throws(APIError) -> Void
    ) async -> APIError? {
        do {
            try await operation()
            return nil
        } catch {
            return error
        }
    }
}
