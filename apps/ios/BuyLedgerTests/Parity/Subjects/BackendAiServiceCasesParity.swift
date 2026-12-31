//
//  BackendAiServiceCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerSharedCapabilities
import Foundation

@testable import BuyLedger

/// AI 憑證與模型選單的案例表：後端的回應讀成的憑證與選單，以及失敗的分類
struct BackendAiServiceCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "backend-ai-service-cases"

    /// 輸入是後端的回應原文，不是公式資料，所以不檢查公式的輸入規則
    let appliesInputRules = false

    /// 契約樣本裡以樣本的公鑰加密的假憑證
    private let sealedKey =
        "AIJBbgVMaZvTB05H0p0MH7UoRadbMgNfoX1u1B/2LEjaudqG7w+T1Wj7h/LbWzU5ylEy0lESl9TsOsY5fiEt061nYFlpvbedCSvz3fc="
}

// MARK: - Nested Types

extension BackendAiServiceCasesParity {

    /// 案例執行的操作
    enum Operation: String, Codable {

        /// 取得憑證
        case issueCredential

        /// 取得模型選單
        case fetchModelMenu
    }

    /// 結果的種類
    enum Outcome: String, Codable {

        /// 取得憑證
        case issued

        /// 後端不再提供
        case notOffered

        /// 取得選單
        case menu

        /// 失敗
        case failed
    }

    /// 案例輸入
    struct Input: Codable {

        /// 執行的操作
        var operation: Operation

        /// 請求憑證的供應商；取得選單時為缺值
        @ExplicitNull var providerId: String?

        /// 後端對每個請求的回應；缺值代表連線中斷
        @ExplicitNull var response: ParityHTTPResponse?
    }

    /// 解開的憑證
    struct Credential: Codable {

        /// 憑證種類的原文
        var type: String

        /// 憑證的內容，是契約樣本裡假的文字
        var secret: String

        /// 幾秒後不可以再使用
        var expiresAfterSeconds: Int64
    }

    /// 選單的一個模型
    struct Model: Codable {

        /// 模型代碼
        var id: String

        /// 顯示名稱
        var name: String
    }

    /// 選單的一個供應商
    struct Provider: Codable {

        /// 供應商代碼
        var id: String

        /// 預設的模型代碼
        var defaultModel: String

        /// 可以選擇的模型
        var models: [Model]
    }

    /// 案例結果
    struct Expected: Codable {

        /// 結果的種類
        var outcome: Outcome

        /// 取得的憑證；其他結果為缺值
        @ExplicitNull var credential: Credential?

        /// 回應中的全部供應商，包含 App 不支援的；其他結果為缺值
        @ExplicitNull var providers: [Provider]?

        /// 失敗的類別；其他結果為缺值
        @ExplicitNull var failure: ParityNetworkFailure?
    }
}

// MARK: - ParitySubjectProtocol

extension BackendAiServiceCasesParity: ParitySubjectProtocol {

    /// 先是取得憑證的回應，再是模型選單的回應
    var cases: [ParityCase<Input>] {
        credentialCases + credentialStatusCases + unreadableCredentialCases + menuCases
    }

    /// 以交給共用程式碼的 `SharedBackendAiProvider` 讀取案例的回應，憑證以樣本的私鑰解開
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 憑證、選單或失敗的類別
    /// - Throws: 回應或樣本無法建立時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) async throws(ParityFixtureError) -> Expected {
        do {
            let httpClient = try BackendClientTestSupport().makeHTTPClient(
                respondingWith: input.response
            )
            let client = BackendClientTestSupport().makeClient(httpClient: httpClient)
            let keyPair = try BackendContractSampleReader().readSealedCredential().makeKeyPair()
            let provider = SharedBackendAiProvider(
                makeClient: { client },
                makeKeyPair: { keyPair }
            )
            switch input.operation {
            case .issueCredential:
                let result = try await provider.issueCredential(providerId: input.providerId ?? "")
                return expected(from: result)

            case .fetchModelMenu:
                return expected(from: try await provider.fetchModelMenu())
            }
        } catch {
            throw .invalidInput(reason: "\(error)")
        }
    }
}

// MARK: - Private Method

private extension BackendAiServiceCasesParity {

    /// 解得開的憑證
    var credentialCases: [ParityCase<Input>] {
        [
            issue("access token", response: credential()),
            issue("API key", response: credential(type: "api_key", expiresAfter: 86_400)),
            issue(
                "type that the app does not know",
                response: credential(type: "example_future_type")
            ),
            issue(
                "field that the app does not know",
                response: credential(addedField: #","futureField":1"#)
            ),
        ]
    }

    /// 由狀態碼決定的結果
    var credentialStatusCases: [ParityCase<Input>] {
        [
            issue(
                "status 400 with the code of an unsupported provider",
                response: serviceError(statusCode: 400, code: "unsupported_provider")
            ),
            issue(
                "status 400 with another code",
                response: serviceError(statusCode: 400, code: "invalid_request")
            ),
            issue(
                "status 400 that the backend did not write",
                response: ParityHTTPResponse(statusCode: 400, body: #"{"message":"Bad Request"}"#)
            ),
            issue(
                "status 400 that is not JSON",
                response: ParityHTTPResponse(statusCode: 400, body: "unsupported_provider")
            ),
            issue(
                "every request answered with status 401",
                response: serviceError(statusCode: 401, code: "app_check_invalid")
            ),
            issue(
                "status 503 with the code of an unsupported provider",
                response: serviceError(statusCode: 503, code: "unsupported_provider")
            ),
            issue(
                "status 503 without a credential",
                response: serviceError(statusCode: 503, code: "credential_unavailable")
            ),
            issue(
                "status 503 with a code that the app does not know",
                response: serviceError(statusCode: 503, code: "example_future_code")
            ),
            issue(
                "status 429 that the backend did not write",
                response: ParityHTTPResponse(
                    statusCode: 429,
                    body: #"{"message":"Too Many Requests"}"#
                )
            ),
            issue(
                "status 404 that is not JSON",
                response: ParityHTTPResponse(statusCode: 404, body: "unsupported_provider")
            ),
        ]
    }

    /// 狀態碼是 200，讀不懂或解不開的回應，以及連線中斷
    var unreadableCredentialCases: [ParityCase<Input>] {
        [
            issue(
                "status 200 with an error body",
                response: serviceError(statusCode: 200, code: "unsupported_provider")
            ),
            issue("status 200 that is not JSON", response: ParityHTTPResponse(body: "credential")),
            issue(
                "type is missing",
                response: ParityHTTPResponse(
                    body: #"""
                    {"provider":"anthropic","sealedKey":"\#(sealedKey)","expiresAfter":3540}
                    """#
                )
            ),
            issue("sealed content is not Base64", response: credential(sealedKey: "******")),
            issue(
                "sealed content is shorter than the encapsulated key",
                response: credential(sealedKey: "AAAA")
            ),
            issue(
                "sealed content was changed",
                response: credential(
                    sealedKey: sealedKey.replacing("H0p0MH7", with: "H0p0MB7")
                )
            ),
            issue(
                "sealed for another provider",
                provider: "example-provider",
                response: credential()
            ),
            issue("no connection", response: nil),
        ]
    }

    /// 模型選單的回應
    var menuCases: [ParityCase<Input>] {
        let supportedProvider = #"""
            {"id":"anthropic","defaultModel":"example-model-small","models":[\#
            {"id":"example-model-small","name":"Example Model Small"},\#
            {"id":"example-model-large","name":"Example Model Large"}]}
            """#
        let unsupportedProvider = #"""
            {"id":"example-provider","defaultModel":"example-model","models":[\#
            {"id":"example-model","name":"Example Model"}]}
            """#
        return [
            menu("one provider", response: providers([supportedProvider])),
            menu(
                "provider that the app does not support",
                response: providers([supportedProvider, unsupportedProvider])
            ),
            menu(
                "only a provider that the app does not support",
                response: providers([unsupportedProvider])
            ),
            menu(
                "default model is not the first one",
                response: providers([
                    supportedProvider.replacing(
                        #""defaultModel":"example-model-small""#,
                        with: #""defaultModel":"example-model-large""#
                    )
                ])
            ),
            menu(
                "default model is missing",
                response: providers([
                    supportedProvider.replacing(
                        #""defaultModel":"example-model-small","#,
                        with: ""
                    )
                ])
            ),
            menu("status 503", response: serviceError(statusCode: 503, code: "rates_unavailable")),
            menu("no connection", response: nil),
        ]
    }

    /// 建立取得憑證的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱，不含操作
    ///   - provider: 請求的供應商代碼
    ///   - response: 後端對每個請求的回應，`nil` 代表連線中斷
    /// - Returns: 取得憑證的案例
    func issue(
        _ name: String,
        provider: String = "anthropic",
        response: ParityHTTPResponse?
    ) -> ParityCase<Input> {
        ParityCase(
            name: "credential: \(name)",
            input: Input(operation: .issueCredential, providerId: provider, response: response)
        )
    }

    /// 建立取得模型選單的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱，不含操作
    ///   - response: 後端對每個請求的回應，`nil` 代表連線中斷
    /// - Returns: 取得模型選單的案例
    func menu(_ name: String, response: ParityHTTPResponse?) -> ParityCase<Input> {
        ParityCase(
            name: "menu: \(name)",
            input: Input(operation: .fetchModelMenu, providerId: nil, response: response)
        )
    }

    /// 建立憑證的成功回應
    ///
    /// - Parameters:
    ///   - type: 憑證種類
    ///   - sealedKey: 加密後的憑證，沒有指定時使用固定的憑證
    ///   - expiresAfter: 幾秒後不可以再使用
    ///   - addedField: 接在最後的欄位，包含前面的逗號
    /// - Returns: HTTP 200 的回應
    func credential(
        type: String = "access_token",
        sealedKey: String? = nil,
        expiresAfter: Int = 3540,
        addedField: String = ""
    ) -> ParityHTTPResponse {
        let sealedKey = sealedKey ?? self.sealedKey
        return ParityHTTPResponse(
            body: #"""
            {"provider":"anthropic","credentialType":"\#(type)","sealedKey":"\#(sealedKey)",\#
            "expiresAfter":\#(expiresAfter)\#(addedField)}
            """#
        )
    }

    /// 建立模型選單的成功回應
    ///
    /// - Parameter providers: 每個供應商的 JSON 原文
    /// - Returns: HTTP 200 的回應
    func providers(_ providers: [String]) -> ParityHTTPResponse {
        ParityHTTPResponse(body: #"{"providers":[\#(providers.joined(separator: ","))]}"#)
    }

    /// 建立後端回報錯誤的回應
    ///
    /// - Parameters:
    ///   - statusCode: HTTP 狀態碼
    ///   - code: 後端的錯誤代碼
    /// - Returns: 契約格式的錯誤回應
    func serviceError(statusCode: Int, code: String) -> ParityHTTPResponse {
        ParityHTTPResponse(
            statusCode: statusCode,
            body: #"{"error":{"code":"\#(code)","message":"Example."}}"#
        )
    }

    /// 把取得憑證的結果寫成案例表的欄位
    ///
    /// - Parameter result: 平台能力交回的結果
    /// - Returns: 案例結果
    func expected(from result: any SharedCapabilities.AiCredentialIssueResult) -> Expected {
        switch result.sealedType() {
        case .issued(let issued):
            let credential = issued.value.credential
            return Expected(
                outcome: .issued,
                credential: Credential(
                    type: credential.type,
                    secret: credential.secret.reveal(),
                    expiresAfterSeconds: credential.expiresAfterSeconds
                ),
                providers: nil,
                failure: nil
            )

        case .notOffered:
            return Expected(outcome: .notOffered, credential: nil, providers: nil, failure: nil)

        case .failed(let failed):
            return expected(from: failed.value.failure)
        }
    }

    /// 把取得模型選單的結果寫成案例表的欄位
    ///
    /// - Parameter result: 平台能力交回的結果
    /// - Returns: 案例結果
    func expected(from result: any SharedCapabilities.AiModelMenuResult) -> Expected {
        switch result.sealedType() {
        case .success(let success):
            return Expected(
                outcome: .menu,
                credential: nil,
                providers: success.value.providers.map { provider in
                    Provider(
                        id: provider.id,
                        defaultModel: provider.defaultModel,
                        models: provider.models.map { Model(id: $0.id, name: $0.name) }
                    )
                },
                failure: nil
            )

        case .failed(let failed):
            return expected(from: failed.value.failure)
        }
    }

    /// 把失敗寫成案例表的欄位
    ///
    /// - Parameter failure: 平台能力回報的失敗
    /// - Returns: 案例結果
    func expected(from failure: any SharedCapabilities.NetworkFailure) -> Expected {
        Expected(
            outcome: .failed,
            credential: nil,
            providers: nil,
            failure: ParityNetworkFailure(failure)
        )
    }
}
