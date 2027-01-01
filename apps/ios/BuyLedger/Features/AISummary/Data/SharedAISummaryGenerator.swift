//
//  SharedAISummaryGenerator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime
import OSLog

/// 以 `AISummaryService` 提供共用程式碼的 AI 摘要；時間上限與截斷由共用程式碼處理
final class SharedAISummaryGenerator: KotlinBase, SharedCapabilities.AISummaryGenerator {

    // MARK: - Properties

    /// 取用 AI 摘要服務
    private let makeService: MakeService

    // MARK: - Init

    /// 指定取用 AI 摘要服務的方式，建立時不取用
    ///
    /// - Parameter makeService: 每次產生摘要時取用 AI 摘要服務
    init(makeService: @escaping MakeService) {
        self.makeService = makeService
        super.init()
    }

    // MARK: - Internal Method

    /// 產生摘要，文字片段經 `emitter` 送出
    ///
    /// - Parameters:
    ///   - request: 摘要請求
    ///   - emitter: 接收片段的物件
    /// - Returns: 整體結果
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func generate(
        request: SharedCapabilities.AISummaryRequest,
        emitter: any SharedCapabilities.AISummaryEmitter
    ) async throws -> any SharedCapabilities.AISummaryResult {
        let providerID = request.providerId
        guard let provider = AISummaryProvider(rawValue: providerID) else {
            AppLogger.inference.error("AI 總結無法啟動：認不得的供應商 \(providerID, privacy: .public)")
            return SharedCapabilities.AISummaryResult.Failed(
                failure: SharedCapabilities.NetworkFailure.Unclassified.shared
            )
        }

        let stream = makeService().streamSummary(
            request.prompt,
            provider,
            request.model,
            credential(from: request.credential)
        )
        do {
            for try await chunk in stream {
                emitter.emit(chunk: chunk)
            }
        } catch {
            try Task.checkCancellation()
            guard let apiError = error as? APIError else {
                return SharedCapabilities.AISummaryResult.Failed(
                    failure: SharedCapabilities.NetworkFailure.Unclassified.shared
                )
            }
            return SharedCapabilities.AISummaryResult.Failed(failure: apiError.sharedNetworkFailure)
        }
        // 取消時串流正常結束，不能當成完整的摘要
        try Task.checkCancellation()
        return SharedCapabilities.AISummaryResult.Completed.shared
    }

    /// 這個平台能不能產生摘要
    ///
    /// - Returns: 固定為 `true`，和有沒有憑證無關
    func isAvailable() -> Bool {
        true
    }
}

// MARK: - Nested Types

extension SharedAISummaryGenerator {

    /// 取用 AI 摘要服務
    ///
    /// - Returns: 目前使用的 AI 摘要服務
    typealias MakeService = @Sendable () -> AISummaryService
}

// MARK: - Private Method

private extension SharedAISummaryGenerator {

    /// 把共用程式碼的憑證轉成 `AISummaryService` 使用的憑證
    ///
    /// - Parameter credential: 共用程式碼決定使用的憑證
    /// - Returns: 種類與內容相同的憑證
    func credential(from credential: SharedCapabilities.AICredential) -> AISummaryCredential {
        let secret = credential.secret.reveal()
        switch credential.type {
        case .ACCESS_TOKEN:
            return .accessToken(secret)

        case .API_KEY:
            return .apiKey(secret)
        }
    }
}
