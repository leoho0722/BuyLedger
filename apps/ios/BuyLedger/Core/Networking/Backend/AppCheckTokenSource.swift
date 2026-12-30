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
        self.init(
            token: { kind throws(APIError) in
                let outcome = await Self.firstOutcome(
                    of: kind,
                    clock: clock,
                    requestToken: requestToken
                )
                let logger = Logger(
                    subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger",
                    category: "Networking"
                )
                switch outcome {
                case .answered(.success(let token)):
                    return token

                case .answered(.failure(let error)):
                    let reason = Self.diagnosis(of: error as NSError)
                    logger.error("取得 App Check token 失敗：\(reason, privacy: .public)")
                    throw Self.apiError(for: error)

                case .timedOut:
                    logger.error("取得 App Check token 逾時")
                    throw .transport(underlying: Self.timeoutError())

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
                completion(.failure(Self.notConfiguredError()))
                return
            }

            let handler: @Sendable (AppCheckToken?, (any Error)?) -> Void = { token, error in
                completion(Self.answer(token: token, error: error))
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
}

private extension AppCheckTokenSource {

    /// 等待 token 的結果
    enum Outcome: Sendable {

        /// App Check 在時間內答覆
        /// - Parameter answer: App Check 的答覆
        case answered(Answer)

        /// 超過等待上限
        case timedOut

        /// 呼叫端被取消
        case cancelled
    }
}

// MARK: - Internal Method

extension AppCheckTokenSource {

    /// 列出錯誤與它的底層錯誤，供診斷紀錄使用
    ///
    /// - Parameter error: App Check 回報的錯誤
    /// - Returns: 由外到內的錯誤網域與代碼，伺服器拒絕時加上 HTTP 狀態碼
    /// - Note: App Check 把狀態碼、網址與回應內容寫在同一段原因說明，只取狀態碼
    static func diagnosis(of error: NSError) -> String {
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
}

// MARK: - Private Method

private extension AppCheckTokenSource {

    /// 等待 App Check 的答覆、等待上限與取消三者中最先發生的一個
    ///
    /// - Parameters:
    ///   - kind: 要取得哪一種 token
    ///   - clock: 計算等待上限的時鐘
    ///   - requestToken: 開始取得 token
    /// - Returns: 最先發生的結果；之後才到的答覆不處理
    static func firstOutcome(
        of kind: AppCheckTokenKind,
        clock: any Clock<Duration>,
        requestToken: RequestToken
    ) async -> Outcome {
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

    /// 把 App Check 的回呼參數轉成答覆
    ///
    /// - Parameters:
    ///   - token: 取得的 token；失敗時為 `nil`
    ///   - error: 失敗的原因；成功時為 `nil`
    /// - Returns: token 的內容或失敗的原因
    static func answer(token: AppCheckToken?, error: (any Error)?) -> Answer {
        if let token {
            return .success(token.token)
        }
        guard let error else {
            return .failure(
                NSError(
                    domain: "com.leoho.BuyLedger.networking",
                    code: 5,
                    userInfo: [NSLocalizedDescriptionKey: "App Check 沒有回傳 token 與錯誤。"]
                )
            )
        }
        return .failure(error as NSError)
    }

    /// 依 App Check 失敗的原因決定網路層的分類
    ///
    /// - Parameter error: App Check 回報的錯誤
    /// - Returns: 連不上伺服器時是 `.transport(underlying:)`，其他原因是
    ///   `.appVerificationFailed(underlying:)`
    static func apiError(for error: any Error & Sendable) -> APIError {
        let underlying = error as NSError
        guard underlying.domain == AppCheckErrorDomain,
              underlying.code == AppCheckErrorCode.serverUnreachable.rawValue else {
            return .appVerificationFailed(underlying: underlying)
        }
        return .transport(underlying: underlying)
    }

    /// 建立 Firebase 沒有初始化時的錯誤
    ///
    /// - Returns: 診斷碼 3 的 `NSError`
    static func notConfiguredError() -> NSError {
        NSError(
            domain: "com.leoho.BuyLedger.networking",
            code: 3,
            userInfo: [NSLocalizedDescriptionKey: "Firebase 尚未初始化，無法取得 App Check token。"]
        )
    }

    /// 建立等待 App Check 逾時的錯誤
    ///
    /// - Returns: 診斷碼 4 的 `NSError`
    static func timeoutError() -> NSError {
        NSError(
            domain: "com.leoho.BuyLedger.networking",
            code: 4,
            userInfo: [NSLocalizedDescriptionKey: "取得 App Check token 逾時。"]
        )
    }
}
