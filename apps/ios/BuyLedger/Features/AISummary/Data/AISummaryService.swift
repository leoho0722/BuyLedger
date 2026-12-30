//
//  AISummaryService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/27.
//

import Foundation
import LKAIKit
import OSLog

/// AI 摘要的串流入口；`init()` 建立正式 App 使用的實作
struct AISummaryService: Sendable {

    // MARK: - Properties

    /// 呼叫指定供應商串流回傳摘要文字；每次收到一段文字就回傳一次
    ///
    /// - Parameters:
    ///   - prompt: 已組好的商品明細總結指令
    ///   - provider: 產生摘要的 AI 供應商
    ///   - model: 供應商的模型名稱
    ///   - credential: 送給供應商的憑證
    /// - Returns: 文字片段的串流，依序接起來就是完整摘要
    /// - Note: 迭代摘要串流時，憑證無效會丟出 `.invalidKey`；憑證有效但沒有權限會丟出
    ///   `.permissionDenied`；傳輸失敗會丟出 `.transport(underlying:)`；其他錯誤依 LKAIKit 的錯誤種類轉成 `APIError`；
    ///   呼叫被取消時正常結束，不丟出錯誤
    /// - Note: Service 內建立的 `Task` 只為把 LKAIKit 串流接到回傳的 `AsyncThrowingStream`，
    ///   生命週期只由 `onTermination` 取消，不另外保存
    var streamSummary: StreamSummary
}

// MARK: - Init

extension AISummaryService {

    /// 建立正式 App 使用的實作，連線設定是 `sessionConfiguration`
    init() {
        self.init(sessionConfiguration: Self.sessionConfiguration)
    }

    /// 建立正式實作，經 LKAIKit 呼叫供應商串流摘要；不跟隨轉址
    ///
    /// - Parameter sessionConfiguration: 送出請求的連線設定
    init(sessionConfiguration: URLSessionConfiguration) {
        let streamer = SummaryStreamer(
            urlSession: URLSession(
                configuration: sessionConfiguration,
                delegate: RedirectRefusingDelegate(),
                delegateQueue: nil
            )
        )
        self.init(
            streamSummary: { prompt, provider, model, credential in
                streamer.streamSummary(
                    prompt: prompt,
                    provider: provider,
                    model: model,
                    credential: credential
                )
            }
        )
    }
}

// MARK: - Nested Types

extension AISummaryService {

    /// `streamSummary` 的函式型別
    typealias StreamSummary = @Sendable (
        _ prompt: String,
        _ provider: AISummaryProvider,
        _ model: String,
        _ credential: AISummaryCredential
    ) -> AsyncThrowingStream<String, any Error>

    /// 以同一個連線向供應商串流摘要
    private struct SummaryStreamer: Sendable {

        /// 送出請求的 `URLSession`
        let urlSession: URLSession

        /// 送出摘要請求，把供應商的回覆接到回傳的串流
        ///
        /// - Parameters:
        ///   - prompt: 已組好的商品明細總結指令
        ///   - provider: 產生摘要的 AI 供應商
        ///   - model: 供應商的模型名稱
        ///   - credential: 送給供應商的憑證
        /// - Returns: 文字片段的串流，依序接起來就是完整摘要
        func streamSummary(
            prompt: String,
            provider: AISummaryProvider,
            model: String,
            credential: AISummaryCredential
        ) -> AsyncThrowingStream<String, any Error> {
            let client = makeClient(for: provider, credential: credential)

            // maxOutputTokens 是 Anthropic 必填；選單中每個模型的 thinking 都計入此上限，
            // 實際長度由 30 秒整體上限決定
            let request = LKAIChatRequest(
                model: model,
                messages: [LKAIMessage(role: .user, text: prompt)],
                maxOutputTokens: 16_000
            )

            return AsyncThrowingStream<String, any Error> { continuation in
                let task = Task {
                    await relay(client.stream(request), to: continuation)
                }

                continuation.onTermination = { _ in
                    task.cancel()
                }
            }
        }

        /// 建立供應商的用戶端，憑證依種類放進不同的請求標頭
        ///
        /// - Parameters:
        ///   - provider: 產生摘要的 AI 供應商
        ///   - credential: 送給供應商的憑證
        /// - Returns: 供應商的用戶端
        private func makeClient(
            for provider: AISummaryProvider,
            credential: AISummaryCredential
        ) -> any LKAIChatClientProtocol {
            // 新增供應商時在這裡加對應的 case
            // 拒答備援維持預設的 `.disabled`：備援會改用選單以外、使用者沒有選擇的模型
            switch provider {
            case .anthropic:
                switch credential {
                case .accessToken(let token):
                    return LKAnthropicClient(accessToken: token, urlSession: urlSession)

                case .apiKey(let key):
                    return LKAnthropicClient(apiKey: key, urlSession: urlSession)
                }
            }
        }

        /// 把 LKAIKit 的串流事件轉成摘要文字片段，依序交給 `continuation` 並在結束或失敗時收尾
        ///
        /// - Parameters:
        ///   - stream: LKAIKit 回傳的對話事件串流
        ///   - continuation: 摘要文字串流的 continuation
        /// - Note: 收到結束事件即結束；結束原因不是完成時只記錄原因到診斷紀錄，不記錄內容
        /// - Note: 失敗先記錄錯誤的種類，再依 `apiError(from:)` 轉成 `APIError`；
        ///   呼叫被取消 (如 sheet 關閉) 視為正常結束
        private func relay(
            _ stream: LKAIChatStream,
            to continuation: AsyncThrowingStream<String, any Error>.Continuation
        ) async {
            // 一般 `do` 推不出 `LKAIError`，`catch` 會拿到 `any Error`，所以明確標註 typed throws
            do throws(LKAIError) {
                for try await event in stream {
                    switch event {
                    case .textDelta(let text):
                        if !text.isEmpty {
                            continuation.yield(text)
                        }

                    case .finished(let completion):
                        if completion.finishReason != .completed {
                            let reason = String(describing: completion.finishReason)
                            AppLogger.inference.warning("AI 摘要未完整結束：\(reason, privacy: .public)")
                        }
                        continuation.finish()
                        return

                    @unknown default:
                        break
                    }
                }
                continuation.finish()
            } catch {
                logFailure(of: error)
                if let mappedError = apiError(from: error) {
                    continuation.finish(throwing: mappedError)
                } else {
                    continuation.finish()
                }
            }
        }

        /// 記錄串流失敗的種類，不記錄供應商的說明、提示內容或模型回覆
        ///
        /// - Parameter error: LKAIKit 丟出的錯誤
        /// - Note: `.transport` 只記 `URLError` 的代碼，`URLError` 的描述含完整請求網址
        /// - Note: `.invalidRequest`、`.refused` 與 `.invalidResponse` 帶的文字可能引用使用者內容或網址，
        ///   只記種類名稱
        /// - Note: 呼叫被取消不是失敗，不記錄
        private func logFailure(of error: LKAIError) {
            let logger = AppLogger.inference
            switch error {
            case .cancelled:
                break

            case .invalidAPIKey:
                logger.error("AI 摘要串流失敗：invalidAPIKey")

            case .permissionDenied:
                logger.error("AI 摘要串流失敗：permissionDenied")

            case .rateLimited:
                logger.error("AI 摘要串流失敗：rateLimited")

            case .quotaExceeded:
                logger.error("AI 摘要串流失敗：quotaExceeded")

            case .serviceUnavailable:
                logger.error("AI 摘要串流失敗：serviceUnavailable")

            case .invalidRequest:
                logger.error("AI 摘要串流失敗：invalidRequest")

            case .refused:
                logger.error("AI 摘要串流失敗：refused")

            case .transport(let underlying):
                logger.error(
                    "AI 摘要串流失敗：transport，URLError 代碼 \(underlying.code.rawValue, privacy: .public)"
                )

            case .invalidResponse:
                logger.error("AI 摘要串流失敗：invalidResponse")

            @unknown default:
                logger.error("AI 摘要串流失敗：unknown")
            }
        }

        /// 把 LKAIKit 的錯誤轉成 App 的 `APIError`
        ///
        /// - Parameter error: LKAIKit 丟出的錯誤
        /// - Returns: 對應的 `APIError`；呼叫被取消時為 `nil`，由呼叫端視為正常結束
        private func apiError(from error: LKAIError) -> APIError? {
            switch error {
            case .invalidAPIKey:
                .invalidKey

            case .permissionDenied:
                .permissionDenied

            case .quotaExceeded:
                .quotaExceeded

            case .rateLimited:
                .http(statusCode: 429)

            case .serviceUnavailable(let statusCode, _):
                .http(statusCode: statusCode)

            case .invalidRequest:
                .apiError(code: "invalid_request")

            case .refused:
                .apiError(code: "refused")

            case .transport(let urlError):
                .transport(underlying: urlError as NSError)

            case .invalidResponse:
                .decoding(underlying: error as NSError)

            case .cancelled:
                nil

            @unknown default:
                .apiError(code: "unknown")
            }
        }
    }
}

// MARK: - Computed Properties

extension AISummaryService {

    /// 正式 App 的連線設定：不使用快取，摘要內容與 cookie 都不寫入磁碟
    ///
    /// - Note: 為什麼是 `static`：`init()` 建立 `URLSession` 時還沒有實例可用
    static var sessionConfiguration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        return configuration
    }
}

#if DEBUG

extension AISummaryService {

    /// Preview 使用固定的 Markdown 摘要
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "AISummaryService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            streamSummary: { _, _, _, _ in
                AsyncThrowingStream<String, any Error> { continuation in
                    let chunks = [
                        "## 商品明細總結\n\n",
                        "本批訂單共涵蓋多個品項，以下為重點觀察：\n\n",
                        "- **熱門品項**：藍牙耳機 x3、保溫瓶 x2\n",
                        "- **類別分佈**：以 3C 配件為主\n",
                        "- **金額區間**：單價集中在 NT$300–1,200\n",
                    ]
                    for chunk in chunks {
                        continuation.yield(chunk)
                    }
                    continuation.finish()
                }
            }
        )
    }
}

#endif
