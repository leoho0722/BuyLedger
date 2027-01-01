//
//  AISummaryFailureCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import BuyLedgerSharedCapabilities
import Foundation

@testable import BuyLedger

/// AI 摘要的案例表：AI 供應商的回應交出的片段，以及失敗的分類
struct AISummaryFailureCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "ai-summary-failure-cases"

    /// 輸入是供應商的回應原文，不是公式資料，所以不檢查公式的輸入規則
    let appliesInputRules = false
}

// MARK: - Nested Types

extension AISummaryFailureCasesParity {

    /// 案例輸入
    struct Input: Codable {

        /// 供應商的回應；缺值代表連線中斷
        @ExplicitNull var response: ParityHTTPResponse?
    }

    /// 案例結果
    struct Expected: Codable {

        /// 依序交出的片段；失敗時是失敗之前已經收到的片段
        var chunks: [String]

        /// 失敗的類別；完成時為缺值
        @ExplicitNull var failure: ParityNetworkFailure?
    }

    /// 測試使用的 SSE 事件
    typealias SSEEvent = AISummaryServiceTestSupport.SSEEvent
}

// MARK: - ParitySubjectProtocol

extension AISummaryFailureCasesParity: ParitySubjectProtocol {

    /// 先是狀態碼是 200 的串流，再是串流途中的錯誤事件，最後是其他狀態碼與連線中斷
    var cases: [ParityCase<Input>] {
        streamCases + streamErrorCases + credentialStatusCases + requestStatusCases
            + serviceStatusCases
    }

    /// 以交給共用程式碼的 `SharedAISummaryGenerator` 讀取案例的回應
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 交出的片段與失敗的類別
    /// - Throws: 產生摘要被取消時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) async throws(ParityFixtureError) -> Expected {
        let credential = "fake-credential-for-ai-summary-cases"
        if let response = input.response {
            MockChatURLProtocol.setStub(
                credential: credential,
                statusCode: response.statusCode,
                body: Data(response.body.utf8)
            )
        } else {
            MockChatURLProtocol.setStub(
                credential: credential,
                failure: MockChatURLProtocol.StubFailure(
                    domain: NSURLErrorDomain,
                    code: NSURLErrorNetworkConnectionLost
                )
            )
        }
        let generator = SharedAISummaryGenerator { AISummaryServiceTestSupport().makeService() }
        let emitter = RecordingAISummaryEmitter()
        let request = SharedCapabilities.AISummaryRequest(
            prompt: "example prompt",
            providerId: "anthropic",
            model: "example-model",
            credential: SharedCapabilities.AICredential(
                type: .ACCESS_TOKEN,
                secret: SharedCapabilities.SecretText(value: credential)
            )
        )
        do {
            let result = try await generator.generate(request: request, emitter: emitter)
            return Expected(chunks: emitter.received, failure: failure(of: result))
        } catch {
            throw .invalidInput(reason: "\(error)")
        }
    }
}

// MARK: - Private Method

private extension AISummaryFailureCasesParity {

    /// 狀態碼是 200，沒有錯誤事件的回應
    var streamCases: [ParityCase<Input>] {
        [
            makeCase(
                "stream: complete answer",
                response: stream(
                    AISummaryServiceTestSupport().makeAnswerEvents(texts: ["First ", "second"])
                )
            ),
            makeCase(
                "stream: answer that reached the output limit",
                response: stream(
                    AISummaryServiceTestSupport().makeAnswerEvents(
                        texts: ["First"],
                        stopReason: "max_tokens"
                    )
                )
            ),
            makeCase(
                "stream: refusal after the first text",
                response: stream(
                    AISummaryServiceTestSupport().makeAnswerEvents(
                        texts: ["First"],
                        stopReason: "refusal"
                    )
                )
            ),
            makeCase(
                "stream: ends before the answer is complete",
                response: stream([.messageStart, .textBlockStart, .textDelta("First")])
            ),
            makeCase(
                "stream: event that is not JSON",
                response: stream([
                    .messageStart,
                    .custom(name: "content_block_delta", data: "First"),
                ])
            ),
            makeCase("status 200 without events", response: ParityHTTPResponse(body: "First")),
        ]
    }

    /// 串流已經開始，之後收到錯誤事件；事件沒有狀態碼
    var streamErrorCases: [ParityCase<Input>] {
        [
            makeStreamErrorCase(type: "authentication_error"),
            makeStreamErrorCase(type: "permission_error"),
            makeStreamErrorCase(type: "billing_error"),
            makeStreamErrorCase(type: "rate_limit_error"),
            makeStreamErrorCase(type: "invalid_request_error"),
            makeStreamErrorCase(type: "api_error"),
            makeStreamErrorCase(type: "timeout_error"),
            makeStreamErrorCase(type: "overloaded_error"),
            makeStreamErrorCase(type: "example_future_error"),
        ]
    }

    /// 供應商不接受憑證或憑證沒有權限
    var credentialStatusCases: [ParityCase<Input>] {
        [
            makeCase(
                "status 401: the token has expired",
                response: providerError(statusCode: 401, type: "authentication_error")
            ),
            makeCase(
                "status 401 that is not JSON",
                response: ParityHTTPResponse(statusCode: 401, body: "Unauthorized")
            ),
            makeCase(
                "status 403: the backend paused issuing",
                response: providerError(statusCode: 403, type: "permission_error")
            ),
            makeCase(
                "status 403 that is not JSON",
                response: ParityHTTPResponse(statusCode: 403, body: "Forbidden")
            ),
        ]
    }

    /// 供應商不接受請求，或用量達到上限
    var requestStatusCases: [ParityCase<Input>] {
        [
            makeCase(
                "status 400: the spend limit of the workspace is reached",
                response: providerError(
                    statusCode: 400,
                    type: "invalid_request_error",
                    message: "You have reached your specified workspace API usage limits."
                )
            ),
            makeCase(
                "status 400: another invalid request",
                response: providerError(statusCode: 400, type: "invalid_request_error")
            ),
            makeCase(
                "status 400 that is not JSON",
                response: ParityHTTPResponse(statusCode: 400, body: "Bad Request")
            ),
            makeCase(
                "status 402: billing",
                response: providerError(statusCode: 402, type: "billing_error")
            ),
            makeCase(
                "status 404: the model does not exist",
                response: providerError(statusCode: 404, type: "not_found_error")
            ),
            makeCase(
                "status 413: the request is too large",
                response: providerError(statusCode: 413, type: "request_too_large")
            ),
            makeCase(
                "status 429: rate limited",
                response: providerError(statusCode: 429, type: "rate_limit_error")
            ),
            makeCase(
                "status 429: the spend limit of the organization is reached",
                response: providerError(
                    statusCode: 429,
                    type: "rate_limit_error",
                    addedField: #","details":{"error_code":"enforced_spend_limit_reached"}"#
                )
            ),
            makeCase(
                "status 429 that is not JSON",
                response: ParityHTTPResponse(statusCode: 429, body: "Too Many Requests")
            ),
        ]
    }

    /// 供應商無法服務，以及連線中斷
    var serviceStatusCases: [ParityCase<Input>] {
        [
            makeCase(
                "status 500: internal error",
                response: providerError(statusCode: 500, type: "api_error")
            ),
            makeCase(
                "status 503 that is not JSON",
                response: ParityHTTPResponse(statusCode: 503, body: "Service Unavailable")
            ),
            makeCase(
                "status 503 with an error type that the app does not know",
                response: providerError(statusCode: 503, type: "example_future_error")
            ),
            makeCase(
                "status 504: timeout",
                response: providerError(statusCode: 504, type: "timeout_error")
            ),
            makeCase(
                "status 529: overloaded",
                response: providerError(statusCode: 529, type: "overloaded_error")
            ),
            makeCase("no connection", response: nil),
        ]
    }

    /// 建立一個案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - response: 供應商的回應，`nil` 代表連線中斷
    /// - Returns: 以這個回應產生摘要的案例
    func makeCase(_ name: String, response: ParityHTTPResponse?) -> ParityCase<Input> {
        ParityCase(name: name, input: Input(response: response))
    }

    /// 建立送出第一段文字之後收到錯誤事件的案例
    ///
    /// - Parameter type: 供應商的錯誤類型
    /// - Returns: 串流途中失敗的案例
    func makeStreamErrorCase(type: String) -> ParityCase<Input> {
        makeCase(
            "stream: error event \(type) after the first text",
            response: stream([
                .messageStart,
                .textBlockStart,
                .textDelta("First"),
                .custom(name: "error", data: errorBody(type: type)),
            ])
        )
    }

    /// 建立 HTTP 200 的串流回應
    ///
    /// - Parameter events: 依序排列的 SSE 事件
    /// - Returns: 內容是這些事件的回應
    func stream(_ events: [SSEEvent]) -> ParityHTTPResponse {
        let body = AISummaryServiceTestSupport().makeSSEBody(events)
        return ParityHTTPResponse(body: String(decoding: body, as: UTF8.self))
    }

    /// 建立供應商回報錯誤的回應
    ///
    /// - Parameters:
    ///   - statusCode: HTTP 狀態碼
    ///   - type: 供應商的錯誤類型
    ///   - message: 供應商的錯誤訊息
    ///   - addedField: 接在訊息之後的欄位，包含前面的逗號
    /// - Returns: 供應商格式的錯誤回應
    func providerError(
        statusCode: Int,
        type: String,
        message: String = "Example.",
        addedField: String = ""
    ) -> ParityHTTPResponse {
        ParityHTTPResponse(
            statusCode: statusCode,
            body: errorBody(type: type, message: message, addedField: addedField)
        )
    }

    /// 建立供應商的錯誤內容，錯誤回應與串流的錯誤事件使用相同的格式
    ///
    /// - Parameters:
    ///   - type: 供應商的錯誤類型
    ///   - message: 供應商的錯誤訊息
    ///   - addedField: 接在訊息之後的欄位，包含前面的逗號
    /// - Returns: 錯誤內容的 JSON 原文
    func errorBody(
        type: String,
        message: String = "Example.",
        addedField: String = ""
    ) -> String {
        #"{"type":"error","error":{"type":"\#(type)","message":"\#(message)"\#(addedField)}}"#
    }

    /// 取出產生摘要的失敗類別
    ///
    /// - Parameter result: 平台能力交回的結果
    /// - Returns: 失敗的類別；完成時為 `nil`
    func failure(of result: any SharedCapabilities.AISummaryResult) -> ParityNetworkFailure? {
        switch result.sealedType() {
        case .completed:
            return nil

        case .failed(let failed):
            return ParityNetworkFailure(failed.value.failure)
        }
    }
}
