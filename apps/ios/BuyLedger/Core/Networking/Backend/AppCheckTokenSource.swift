//
//  AppCheckTokenSource.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import FirebaseAppCheck
import FirebaseCore
import Foundation
import OSLog

/// 取得 App Check token 的可替換介面，只給 `BackendClient` 使用
struct AppCheckTokenSource: Sendable {

    // MARK: - Properties

    /// 取得一個 token；呼叫端被取消時立刻返回
    ///
    /// - Parameter kind: 要取得哪一種 token
    /// - Returns: 放進請求標頭的 token
    /// - Throws: 連不上 App Check、逾時或呼叫端被取消時丟出 `.transport(underlying:)`；
    ///   其他原因給不出 token 時丟出 `.appVerificationFailed(underlying:)`
    var token: FetchToken
}

// MARK: - Init

extension AppCheckTokenSource {

    /// 建立有等待上限的實作
    ///
    /// - Parameters:
    ///   - clock: 計算等待上限的時鐘
    ///   - requestToken: 開始取得 token，完成時呼叫一次傳入的 closure；開始之後不能取消
    init(clock: any Clock<Duration>, requestToken: @escaping RequestToken) {
        let race = TokenRequestRace(clock: clock, requestToken: requestToken)
        self.init(
            token: { kind throws(APIError) in
                let outcome = await race.firstOutcome(for: kind)
                let logger = Logger(
                    subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger",
                    category: "Networking"
                )
                switch outcome {
                case .answered(.success(let token)):
                    return token

                case .answered(.failure(let error)):
                    let failure = Failure(error: error as NSError)
                    logger.error(
                        "取得 App Check token 失敗：\(failure.diagnosis, privacy: .public)"
                    )
                    throw failure.apiError

                case .timedOut:
                    logger.error("取得 App Check token 逾時")
                    throw .transport(underlying: SourceError.timedOut.nsError)

                case .cancelled:
                    throw .transport(underlying: CancellationError() as NSError)
                }
            }
        )
    }

    /// 建立正式 App 的實作；Firebase 沒有初始化時回報 App 驗證失敗，不呼叫 App Check
    ///
    /// - Parameter clock: 計算等待上限的時鐘
    init(clock: any Clock<Duration>) {
        self.init(clock: clock) { kind, completion in
            // 沒有初始化時 `AppCheck.appCheck()` 會丟出 Swift 接不住的例外
            guard let app = FirebaseApp.app(), let appCheck = AppCheck.appCheck(app: app) else {
                completion(.failure(SourceError.notConfigured.nsError))
                return
            }

            let handler: @Sendable (AppCheckToken?, (any Error)?) -> Void = { token, error in
                completion(Answer(token: token, error: error))
            }
            switch kind {
            case .cached:
                appCheck.token(forcingRefresh: false, completion: handler)

            case .renewed:
                appCheck.token(forcingRefresh: true, completion: handler)

            case .limitedUse:
                appCheck.limitedUseToken(completion: handler)
            }
        }
    }
}

// MARK: - Nested Types

extension AppCheckTokenSource {

    /// `token` 的函式型別
    typealias FetchToken = @Sendable (
        _ kind: AppCheckTokenKind
    ) async throws(APIError) -> String

    /// App Check 的答覆
    typealias Answer = Result<String, any Error & Sendable>

    /// 向 App Check 要求 token 的函式型別
    typealias RequestToken = @Sendable (
        _ kind: AppCheckTokenKind,
        _ completion: @escaping @Sendable (Answer) -> Void
    ) -> Void

    /// App Check 回報的失敗
    struct Failure: Sendable {

        /// App Check 回報的錯誤
        let error: NSError

        /// 錯誤與它的底層錯誤，供診斷紀錄使用；由外到內列出錯誤網域與代碼，伺服器拒絕時加上 HTTP 狀態碼
        ///
        /// - Note: App Check 把狀態碼、網址與回應內容寫在同一段原因說明，只取狀態碼
        var diagnosis: String {
            sequence(first: error) { $0.userInfo[NSUnderlyingErrorKey] as? NSError }
                .map { error in
                    let reason = error.userInfo[NSLocalizedFailureReasonErrorKey] as? String ?? ""
                    guard let match = reason.firstMatch(of: /HTTP status code: (\d{3})/) else {
                        return "\(error.domain) \(error.code)"
                    }
                    return "\(error.domain) \(error.code) (HTTP \(match.1))"
                }
                .joined(separator: " → ")
        }

        /// 網路層的分類：連不上伺服器時是 `.transport(underlying:)`，其他原因是
        /// `.appVerificationFailed(underlying:)`
        var apiError: APIError {
            guard error.domain == AppCheckErrorDomain,
                  error.code == AppCheckErrorCode.serverUnreachable.rawValue else {
                return .appVerificationFailed(underlying: error)
            }
            return .transport(underlying: error)
        }
    }
}

private extension AppCheckTokenSource {

    /// 要求 token 的結果
    enum Outcome: Sendable {

        /// App Check 在時間內答覆
        /// - Parameter answer: App Check 的答覆
        case answered(Answer)

        /// 超過等待上限
        case timedOut

        /// 呼叫端被取消
        case cancelled
    }

    /// 不是 App Check 回報的失敗，原始值是診斷碼
    enum SourceError: Int {

        /// Firebase 沒有初始化
        case notConfigured = 3

        /// 等待 App Check 逾時
        case timedOut = 4

        /// App Check 沒有回傳 token 與錯誤
        case missingAnswer = 5

        /// 交給網路層的錯誤
        var nsError: NSError {
            let message = switch self {
            case .notConfigured:
                "Firebase 尚未初始化，無法取得 App Check token。"

            case .timedOut:
                "取得 App Check token 逾時。"

            case .missingAnswer:
                "App Check 沒有回傳 token 與錯誤。"
            }
            return NSError(
                domain: "com.leoho.BuyLedger.networking",
                code: rawValue,
                userInfo: [NSLocalizedDescriptionKey: message]
            )
        }
    }

    /// 要求一個 token，由答覆、等待上限與取消三者中最先發生的一個決定結果
    struct TokenRequestRace: Sendable {

        /// 計算等待上限的時鐘
        let clock: any Clock<Duration>

        /// 開始取得 token
        let requestToken: RequestToken

        /// 要求一個 token，並等到最先發生的結果
        ///
        /// - Parameter kind: 要取得哪一種 token
        /// - Returns: 最先發生的結果；之後才到的答覆不處理
        func firstOutcome(for kind: AppCheckTokenKind) async -> Outcome {
            guard !Task.isCancelled else {
                return .cancelled
            }

            let (answers, continuation) = AsyncStream.makeStream(of: Answer.self)
            requestToken(kind) { answer in
                continuation.yield(answer)
                continuation.finish()
            }

            return await withTaskGroup(of: Outcome.self) { group in
                group.addTask {
                    for await answer in answers {
                        return .answered(answer)
                    }
                    return .cancelled
                }
                group.addTask {
                    do {
                        try await clock.sleep(for: .seconds(15))
                        return .timedOut
                    } catch {
                        return .cancelled
                    }
                }
                let outcome = await group.next() ?? .cancelled
                group.cancelAll()
                return outcome
            }
        }
    }
}

private extension AppCheckTokenSource.Answer {

    /// 以 App Check 的回呼參數建立
    ///
    /// - Parameters:
    ///   - token: 取得的 token；失敗時為 `nil`
    ///   - error: 失敗的原因；成功時為 `nil`
    init(token: AppCheckToken?, error: (any Error)?) {
        if let token {
            self = .success(token.token)
        } else {
            self = .failure(
                error.map { $0 as NSError } ?? AppCheckTokenSource.SourceError.missingAnswer.nsError
            )
        }
    }
}
