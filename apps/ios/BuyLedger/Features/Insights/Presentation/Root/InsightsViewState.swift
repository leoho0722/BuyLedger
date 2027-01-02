//
//  InsightsViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 分析頁顯示的值，由共用模組的分析頁狀態對映
struct InsightsViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 期間選擇器選取的趨勢期間
    let selectedRange: InsightsDateRange

    /// 帳本讀取的結果與算好的統計
    let content: Content
}

// MARK: - Init

extension InsightsViewState {

    /// 由共用模組的分析頁狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的分析頁狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ state: SharedPresentation.insights.InsightsState, reader: SharedFieldReader) {
        selectedRange = InsightsDateRange(state.selectedRange)
        switch state.content.sealedType() {
        case .loading:
            content = .loading

        case .failed:
            content = .failed("orders.general.message.ordersLoadFailed")

        case .empty:
            content = .empty

        case .analytics(let analytics):
            content = .analytics(InsightsAnalytics(analytics.value, reader: reader))
        }
    }
}

// MARK: - Nested Types

extension InsightsViewState {

    /// 分析頁依讀取結果顯示的內容，畫面只依此切換分支
    enum Content: Equatable, Sendable {

        /// 還沒有讀到訂單，或第一次的統計還沒算完，顯示載入骨架
        case loading

        /// 第一次讀取就失敗，顯示原因並提供重試
        ///
        /// - Parameter message: 失敗畫面顯示的訊息
        case failed(LocalizedStringResource)

        /// 已讀到帳本但沒有訂單，顯示空狀態
        case empty

        /// 有訂單，顯示分析內容
        ///
        /// - Parameter analytics: 算好的統計
        case analytics(InsightsAnalytics)
    }
}

// MARK: - Computed Properties

extension InsightsViewState {

    /// 分析頁沒有 sheet 與 alert
    var isPresentingModal: Bool {
        false
    }

    #if DEBUG

    /// Preview 使用的固定分析內容
    static var sample: InsightsViewState {
        InsightsViewState(
            selectedRange: InsightsAnalytics.sample.range,
            content: .analytics(.sample)
        )
    }

    #endif
}
