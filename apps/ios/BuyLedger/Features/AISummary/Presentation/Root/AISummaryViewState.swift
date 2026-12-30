//
//  AISummaryViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation

/// AI 摘要顯示的值，由共用模組的 AI 摘要狀態對映
struct AISummaryViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 到目前為止收到的摘要文字 (Markdown)
    let summaryText: String

    /// 產生摘要的階段
    let phase: Phase
}

// MARK: - Init

extension AISummaryViewState {

    /// 由共用模組的 AI 摘要狀態建立
    ///
    /// - Parameter state: 共用模組的 AI 摘要狀態
    init(_ state: SharedPresentation.aisummary.AiSummaryState) {
        summaryText = state.summaryText
        switch state.phase.sealedType() {
        case .streaming:
            phase = .streaming

        case .finished(let finished):
            phase = .finished(isTruncated: finished.value.isTruncated)

        case .failed(let failed):
            phase = .failed(
                message: Self.failureMessage(for: failed.value.reason),
                canRetry: failed.value.canRetry
            )
        }
    }
}

// MARK: - Nested Types

extension AISummaryViewState {

    /// 產生摘要的階段
    enum Phase: Equatable, Sendable {

        /// 正在產生，文字陸續送達
        case streaming

        /// 已產生完成
        ///
        /// - Parameter isTruncated: 是否因為到達時間上限而只有部分內容
        case finished(isTruncated: Bool)

        /// 產生失敗
        ///
        /// - Parameters:
        ///   - message: 顯示給使用者的失敗原因
        ///   - canRetry: 是否提供重試
        case failed(message: LocalizedStringResource, canRetry: Bool)
    }
}

// MARK: - Computed Properties

extension AISummaryViewState {

    /// 到達時間上限時的截斷說明，摘要完整或還沒有完成時是 `nil`
    var truncationMessage: LocalizedStringResource? {
        guard phase == .finished(isTruncated: true) else {
            return nil
        }
        return "ai.summary.message.aiSummaryTimeLimitReached"
    }

    /// 是否已產生完成，截斷的摘要也算完成
    var isFinished: Bool {
        guard case .finished = phase else {
            return false
        }
        return true
    }

    /// 摘要自己不再呈現 sheet 與 alert；摘要的 sheet 由訂單頁呈現，也由訂單頁回報
    var isPresentingModal: Bool {
        false
    }

    #if DEBUG

    /// Preview 使用的固定摘要
    static var sample: AISummaryViewState {
        AISummaryViewState(
            summaryText: "# 商品摘要\n\n- **藍牙耳機** x3\n- **保溫瓶** x2",
            phase: .finished(isTruncated: false)
        )
    }

    #endif
}

// MARK: - Private Method

private extension AISummaryViewState {

    /// 依失敗的類別決定顯示的文字，共用模組只提供類別
    ///
    /// - Parameter failure: 共用模組回報的失敗原因
    /// - Returns: 顯示給使用者的失敗原因
    static func failureMessage(
        for failure: any SharedPresentation.aisummary.AiSummaryFailure
    ) -> LocalizedStringResource {
        switch failure.sealedType() {
        case .notOffered:
            return "ai.summary.message.summariesUnavailable"

        case .ownKeyRejected:
            return "ai.summary.message.ownKeyRejected"

        case .service(let service):
            return serviceFailureMessage(for: service.value.failure)

        case .emptySummary:
            return "ai.summary.message.summaryFailedTry"
        }
    }

    /// 依 AI 服務失敗的類別決定顯示的文字
    ///
    /// - Parameter failure: AI 服務的失敗類別
    /// - Returns: 顯示給使用者的失敗原因
    static func serviceFailureMessage(
        for failure: any SharedCapabilities.NetworkFailure
    ) -> LocalizedStringResource {
        switch failure.sealedType() {
        case .invalidKey, .permissionDenied:
            return "ai.summary.message.aiServiceAuthenticationFailed"

        case .appVerificationFailed:
            return "ai.summary.message.appVerificationFailed"

        case .quotaExceeded:
            return "ai.summary.message.apiQuotaHas"

        case .http(let http):
            // 字串目錄以 `%lld` 收錄，插入的值要是 `Int`
            let statusCode = Int(http.value.statusCode)
            return LocalizedStringResource(
                "ai.summary.message.serverErrorStatusCode",
                defaultValue: "\(statusCode)"
            )

        case .transport:
            return "ai.summary.message.connectionProblemOccurred"

        case .decoding:
            return "ai.summary.message.responseParseFailed"

        case .api(let api):
            let code = api.value.code
            return LocalizedStringResource(
                "ai.summary.message.serviceErrorCode",
                defaultValue: "\(code)"
            )

        case .unclassified:
            return "ai.summary.message.summaryFailedTry"
        }
    }
}
