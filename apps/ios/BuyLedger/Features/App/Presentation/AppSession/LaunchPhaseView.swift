//
//  LaunchPhaseView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 依啟動階段選擇畫面：主內容可以出現之前，顯示空白、準備中、阻擋或資料庫失敗的畫面
struct LaunchPhaseView<MainContent: View>: View {

    // MARK: - Properties

    /// 目前的啟動階段
    let phase: AppSessionViewState.Phase

    /// 建立資料遷移狀態頁的模型，每次打開各用一個
    let makeMigrationStatusModel: LaunchBlockView.MakeMigrationStatusModel

    /// 把使用者的操作交給 App 層級的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.session.AppSessionIntent) -> Void

    /// 可以顯示主內容時的畫面；在那之前不建立，不會讀取資料庫
    @ViewBuilder let mainContent: () -> MainContent

    // MARK: - Body

    /// 只切換畫面，各畫面自己決定背景與排版
    var body: some View {
        switch phase {
        case .checking:
            // 通常很快，不顯示內容
            LKColor.bgCanvas
                .ignoresSafeArea()

        case .preparing:
            LaunchPreparingView()

        case .blocked(let viewState):
            LaunchBlockView(
                viewState: viewState,
                makeMigrationStatusModel: makeMigrationStatusModel,
                send: send
            )

        case .legacyStoreUnavailable(let viewState):
            PersistenceFailureView(viewState: viewState, send: send)

        case .ready:
            mainContent()
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("更新資料中") {
    LaunchPhaseView(
        phase: .preparing,
        makeMigrationStatusModel: { _ in MigrationStatusModel(fixed: MigrationStatusViewState()) },
        send: { _ in },
        mainContent: { EmptyView() }
    )
}

#Preview("SwiftData 打不開") {
    LaunchPhaseView(
        phase: .legacyStoreUnavailable(PersistenceFailureViewState()),
        makeMigrationStatusModel: { _ in MigrationStatusModel(fixed: MigrationStatusViewState()) },
        send: { _ in },
        mainContent: { EmptyView() }
    )
}

#endif
