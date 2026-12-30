//
//  AISummaryViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `AISummaryViewState` 的單元測試，涵蓋共用狀態的對映與每一種失敗顯示的文字
struct AISummaryViewStateTests {

    /// 驗證還沒有收到文字與陸續收到文字時都是產生中，文字原樣保留
    ///
    /// - Parameter text: 到目前為止收到的文字
    @Test("產生中的摘要原樣保留收到的文字", arguments: ["", "# 標題\n- 項目 A", "\n  "])
    func init_產生中_保留收到的文字(text: String) {
        // Given
        let state = makeState(
            text: text,
            phase: SharedPresentation.aisummary.AiSummaryPhase.Streaming.shared
        )

        // When
        let viewState = AISummaryViewState(state)

        // Then
        #expect(viewState == AISummaryViewState(summaryText: text, phase: .streaming))
        #expect(!viewState.isFinished)
        #expect(viewState.truncationMessage == nil)
    }

    /// 驗證完整的摘要是已完成，沒有截斷說明
    @Test("完整的摘要沒有截斷說明")
    func init_完整的摘要_沒有截斷說明() {
        // Given
        let state = makeState(
            text: "# 標題",
            phase: SharedPresentation.aisummary.AiSummaryPhase.Finished(isTruncated: false)
        )

        // When
        let viewState = AISummaryViewState(state)

        // Then
        #expect(viewState.summaryText == "# 標題")
        #expect(viewState.isFinished)
        #expect(viewState.truncationMessage == nil)
    }

    // spectra-scenario: shared-presentation-store / An AI summary times out with partial text
    /// 驗證到達時間上限的摘要保留已收到的文字，算是已完成，並附上截斷說明
    @Test("到達時間上限的摘要保留文字並附上截斷說明")
    func init_到達時間上限_保留文字並附上截斷說明() {
        // Given
        let state = makeState(
            text: "第一段\n慢速段\n",
            phase: SharedPresentation.aisummary.AiSummaryPhase.Finished(isTruncated: true)
        )

        // When
        let viewState = AISummaryViewState(state)

        // Then
        #expect(viewState.summaryText == "第一段\n慢速段\n")
        #expect(viewState.isFinished)
        #expect(viewState.truncationMessage == "ai.summary.message.aiSummaryTimeLimitReached")
    }

    // spectra-scenario: network-error-handling / User-facing text is unaffected by the wrapped error
    /// 驗證每一種失敗類別都對映成對應的文字 (key 與中英文字)，已收到的文字保留；只有不再提供時沒有重試
    ///
    /// - Parameter scenario: 失敗類別與預期的訊息
    /// - Throws: 對映結果不是失敗時由 `#require` 丟出測試失敗
    @Test("每一種失敗類別顯示對應的文字", arguments: FailureScenario.allCases)
    func init_各種失敗類別_對映成對應的文字(scenario: FailureScenario) throws {
        // Given
        let state = makeState(
            text: "部分內容",
            phase: SharedPresentation.aisummary.AiSummaryPhase.Failed(
                reason: makeFailure(for: scenario)
            )
        )

        // When
        let viewState = AISummaryViewState(state)

        // Then
        let (message, canRetry) = try #require(failure(of: viewState))
        #expect(message.key == scenario.expectedKey)
        #expect(AppLanguage.traditionalChinese.resolve(message) == scenario.expectedChineseText)
        #expect(AppLanguage.english.resolve(message) == scenario.expectedEnglishText)
        #expect(canRetry == scenario.expectedCanRetry)
        #expect(viewState.summaryText == "部分內容")
        #expect(!viewState.isFinished)
        #expect(viewState.truncationMessage == nil)
    }
}

// MARK: - Nested Types

extension AISummaryViewStateTests {

    /// 產生摘要失敗的類別與預期顯示的文字
    enum FailureScenario: CaseIterable, Sendable {

        /// 後端不再對這個版本的 App 提供
        case notOffered

        /// 使用者自己的金鑰被拒絕
        case ownKeyRejected

        /// 憑證無效
        case invalidKey

        /// 憑證有效但沒有權限
        case permissionDenied

        /// 後端無法確認請求來自沒有被改過的 App
        case appVerificationFailed

        /// API 配額耗盡
        case quotaExceeded

        /// 被限流 (狀態碼 429)
        case rateLimited

        /// 服務暫時無法使用 (狀態碼 529)
        case serviceUnavailable

        /// 連線失敗
        case transport

        /// 回應內容無法解讀
        case invalidResponse

        /// 請求內容有問題 (錯誤代碼 `invalid_request`)
        case invalidRequest

        /// 模型拒答 (錯誤代碼 `refused`)
        case refused

        /// 結束時沒有任何可顯示的內容
        case emptySummary

        /// 不是供應商、後端或網路回報的失敗
        case unclassified
    }
}

private extension AISummaryViewStateTests.FailureScenario {

    /// 預期訊息在 String Catalog 的 key
    var expectedKey: String {
        switch self {
        case .notOffered:
            "ai.summary.message.summariesUnavailable"

        case .ownKeyRejected:
            "ai.summary.message.ownKeyRejected"

        case .invalidKey, .permissionDenied:
            "ai.summary.message.aiServiceAuthenticationFailed"

        case .appVerificationFailed:
            "ai.summary.message.appVerificationFailed"

        case .quotaExceeded:
            "ai.summary.message.apiQuotaHas"

        case .rateLimited, .serviceUnavailable:
            "ai.summary.message.serverErrorStatusCode"

        case .transport:
            "ai.summary.message.connectionProblemOccurred"

        case .invalidResponse:
            "ai.summary.message.responseParseFailed"

        case .invalidRequest, .refused:
            "ai.summary.message.serviceErrorCode"

        case .emptySummary, .unclassified:
            "ai.summary.message.summaryFailedTry"
        }
    }

    /// 預期的正體中文訊息
    var expectedChineseText: String {
        switch self {
        case .notOffered:
            "目前無法使用總結功能。"

        case .ownKeyRejected:
            "AI 服務驗證失敗，你的 API 金鑰沒有被接受。請到「更多」分頁的「設定」更換或清除金鑰。"

        case .invalidKey, .permissionDenied:
            "AI 服務驗證失敗，目前無法使用總結功能。"

        case .appVerificationFailed:
            "無法完成 App 驗證，目前無法使用總結功能。"

        case .quotaExceeded:
            "API 配額已用罄，請稍後再試。"

        case .rateLimited:
            "伺服器回應錯誤 (429)，目前無法完成總結。"

        case .serviceUnavailable:
            "伺服器回應錯誤 (529)，目前無法完成總結。"

        case .transport:
            "連線發生問題，請檢查網路後再試。"

        case .invalidResponse:
            "回應格式無法解析，請稍後再試。"

        case .invalidRequest:
            "服務發生錯誤 (invalid_request)，請稍後再試。"

        case .refused:
            "服務發生錯誤 (refused)，請稍後再試。"

        case .emptySummary, .unclassified:
            "總結失敗，請稍後再試。"
        }
    }

    /// 預期的英文訊息
    var expectedEnglishText: String {
        switch self {
        case .notOffered:
            "Summaries are unavailable right now."

        case .ownKeyRejected:
            """
            AI service authentication failed because your own API key wasn’t accepted. \
            Replace or remove the key in Settings on the More tab.
            """

        case .invalidKey, .permissionDenied:
            "AI service authentication failed; summaries are unavailable right now."

        case .appVerificationFailed:
            "The app could not be verified; summaries are unavailable right now."

        case .quotaExceeded:
            "The API quota has been exhausted. Try again later."

        case .rateLimited:
            "The server returned an error (429), so the summary could not be completed."

        case .serviceUnavailable:
            "The server returned an error (529), so the summary could not be completed."

        case .transport:
            "A connection problem occurred. Check your network and try again."

        case .invalidResponse:
            "The response could not be parsed. Try again later."

        case .invalidRequest:
            "The service returned an error (invalid_request). Try again later."

        case .refused:
            "The service returned an error (refused). Try again later."

        case .emptySummary, .unclassified:
            "The summary failed. Try again later."
        }
    }

    /// 預期是否提供重試
    var expectedCanRetry: Bool {
        self != .notOffered
    }
}

// MARK: - Private Method

private extension AISummaryViewStateTests {

    /// 建立共用模組的 AI 摘要狀態
    ///
    /// - Parameters:
    ///   - text: 到目前為止收到的文字
    ///   - phase: 產生摘要的階段
    /// - Returns: 共用模組的 AI 摘要狀態
    func makeState(
        text: String,
        phase: any SharedPresentation.aisummary.AiSummaryPhase
    ) -> SharedPresentation.aisummary.AiSummaryState {
        SharedPresentation.aisummary.AiSummaryState(summaryText: text, phase: phase)
    }

    /// 建立情境對應的共用模組失敗原因
    ///
    /// - Parameter scenario: 失敗的類別
    /// - Returns: 共用模組的失敗原因
    func makeFailure(
        for scenario: FailureScenario
    ) -> any SharedPresentation.aisummary.AiSummaryFailure {
        switch scenario {
        case .notOffered:
            return SharedPresentation.aisummary.AiSummaryFailure.NotOffered.shared

        case .ownKeyRejected:
            return SharedPresentation.aisummary.AiSummaryFailure.OwnKeyRejected.shared

        case .invalidKey:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.InvalidKey.shared)

        case .permissionDenied:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.PermissionDenied.shared)

        case .appVerificationFailed:
            return makeServiceFailure(
                SharedCapabilities.NetworkFailure.AppVerificationFailed.shared
            )

        case .quotaExceeded:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.QuotaExceeded.shared)

        case .rateLimited:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.Http(statusCode: 429))

        case .serviceUnavailable:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.Http(statusCode: 529))

        case .transport:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.Transport.shared)

        case .invalidResponse:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.Decoding.shared)

        case .invalidRequest:
            return makeServiceFailure(
                SharedCapabilities.NetworkFailure.Api(code: "invalid_request")
            )

        case .refused:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.Api(code: "refused"))

        case .emptySummary:
            return SharedPresentation.aisummary.AiSummaryFailure.EmptySummary.shared

        case .unclassified:
            return makeServiceFailure(SharedCapabilities.NetworkFailure.Unclassified.shared)
        }
    }

    /// 把 AI 服務的失敗包成共用模組的失敗原因
    ///
    /// - Parameter failure: AI 服務的失敗類別
    /// - Returns: 共用模組的失敗原因
    func makeServiceFailure(
        _ failure: any SharedCapabilities.NetworkFailure
    ) -> any SharedPresentation.aisummary.AiSummaryFailure {
        SharedPresentation.aisummary.AiSummaryFailure.Service(failure: failure)
    }

    /// 取出失敗畫面顯示的內容
    ///
    /// - Parameter viewState: 畫面顯示的值
    /// - Returns: 失敗的文字與是否提供重試，沒有失敗時是 `nil`
    func failure(
        of viewState: AISummaryViewState
    ) -> (message: LocalizedStringResource, canRetry: Bool)? {
        guard case .failed(let message, let canRetry) = viewState.phase else {
            return nil
        }
        return (message, canRetry)
    }
}
