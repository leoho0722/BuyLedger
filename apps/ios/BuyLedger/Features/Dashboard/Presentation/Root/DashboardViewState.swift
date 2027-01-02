//
//  DashboardViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 總覽頁顯示的值，由共用模組的總覽頁狀態對映
struct DashboardViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 讀取帳本的結果與統計
    let content: Content

    /// 進行中的訂單筆數，讀到訂單時立刻更新；總覽不在畫面上時也是
    let activeOrderCount: Int

    // MARK: - Init

    /// 以固定內容建立
    ///
    /// - Parameters:
    ///   - content: 讀取帳本的結果與統計
    ///   - activeOrderCount: 進行中的訂單筆數
    init(content: Content, activeOrderCount: Int = 0) {
        self.content = content
        self.activeOrderCount = activeOrderCount
    }
}

// MARK: - Init

extension DashboardViewState {

    /// 由共用模組的總覽頁狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的總覽頁狀態
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(_ state: SharedPresentation.dashboard.DashboardState, reader: SharedFieldReader) {
        activeOrderCount = Int(state.activeOrderCount)
        switch state.content.sealedType() {
        case .loading:
            content = .loading

        case .failed:
            content = .failed

        case .onboarding:
            content = .onboarding

        case .overview(let overview):
            content = .overview(DashboardOverview(overview.value, reader: reader))
        }
    }
}

// MARK: - Nested Types

extension DashboardViewState {

    /// 讀取帳本的結果
    enum Content: Equatable, Sendable {

        /// 第一次讀取或重試中，還沒有內容
        case loading

        /// 還沒有任何內容可以顯示就失敗了
        case failed

        /// 已經讀到訂單，但一筆都沒有
        case onboarding

        /// 有訂單時的統計
        ///
        /// - Parameter overview: 以同一個時間計算的統計
        case overview(DashboardOverview)
    }

    /// 總覽頁依讀取結果顯示的內容種類
    enum ScreenState: Equatable, Sendable {

        /// 帳本尚在載入，顯示載入骨架
        case loading

        /// 載入失敗，顯示原因並提供重試
        ///
        /// - Parameter message: 畫面持續顯示的失敗訊息
        case failed(LocalizedStringResource)

        /// 沒有任何訂單，顯示首次使用畫面
        case onboarding

        /// 有訂單，顯示總覽數字
        ///
        /// - Parameter overview: 以同一個時間計算的統計
        case overview(DashboardOverview)
    }
}

// MARK: - Computed Properties

extension DashboardViewState {

    /// 依讀取結果決定顯示骨架、失敗原因、首次使用或總覽數字
    var screenState: ScreenState {
        switch content {
        case .loading:
            .loading

        case .failed:
            .failed("orders.general.message.ordersLoadFailed")

        case .onboarding:
            .onboarding

        case .overview(let overview):
            .overview(overview)
        }
    }

    /// 總覽頁沒有 sheet 與 alert
    var isPresentingModal: Bool {
        false
    }

    #if DEBUG

    /// Preview 使用的固定總覽統計
    static var sample: DashboardViewState {
        DashboardViewState(
            content: .overview(.sample),
            activeOrderCount: DashboardOverview.sample.activeOrderCount
        )
    }

    #endif
}
