//
//  RootView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import ComposableArchitecture
import SwiftUI

/// App 根畫面，資料不能使用時顯示阻擋畫面，其餘呈現自適應根導覽
struct RootView: View {

    // MARK: - Properties

    /// 畫面的狀態與事件來源，由 App 進入點建立後傳入
    @Bindable var store: StoreOf<RootFeature>

    // MARK: - Body

    /// 根畫面骨架：持久層無法開啟或資料遷移不能繼續時顯示阻擋畫面，資料遷移準備好之後才顯示主內容，並套用 App 選用的語系
    var body: some View {
        Group {
            if let failureStore = store.scope(
                \.persistenceFailure,
                action: \.persistenceFailure.presented
            ) {
                PersistenceFailureView(store: failureStore)
            } else if let blockStore = store.scope(
                \.launch.block,
                action: \.launch.block.presented
            ) {
                LaunchBlockView(store: blockStore)
            } else if store.launch.gate == .ready {
                mainContent
            } else {
                launchGate
            }
        }
        .environment(\.locale, store.preferences.language.locale)
    }
}

// MARK: - Private Views

private extension RootView {

    /// 主內容出現之前的畫面：判斷通常很快，不顯示內容；要更新資料時才顯示準備中
    @ViewBuilder
    var launchGate: some View {
        if store.launch.gate == .preparing {
            LaunchPreparingView()
        } else {
            Color.blPlainBackground
                .ignoresSafeArea()
                .task {
                    store.send(.view(.launchGateAppeared))
                }
        }
    }

    /// 持久層正常時的主內容，單一容器包住鎖定畫面與一般佈局的切換，鎖定與解鎖不會取消或重跑根層 `.task`
    ///
    /// - Note: `.task` 不可掛到 `body` 外層的 `Group`，持久層失敗時也會發起讀取；啟動工作壽命跟 store 而不跟 view，所以只送出
    var mainContent: some View {
        ZStack {
            if store.appLock.isLocked {
                AppLockView(store: store.scope(\.appLock, action: \.appLock))
            } else {
                rootNavigation
            }
        }
        .task {
            store.send(.view(.task))
        }
        .modifier(
            SharedModalPresentationModifier(
                isPresentingModal: { store.selectedTabSharedStores.isPresentingModal },
                onPresentationChanged: { isPresenting in
                    store.send(.view(.sharedModalPresentationChanged(isPresenting: isPresenting)))
                }
            )
        )
        .alert($store.scope(\.lateWriteFailureAlert, action: \.lateWriteFailureAlert))
    }

    /// 正式 App 使用的唯一自適應根導覽
    var rootNavigation: some View {
        RootNavigationLayout(store: store, language: store.preferences.language)
    }
}

// MARK: - Preview

#Preview("Root") {
    RootView(
        store: Store(initialState: RootFeature.State()) {
            RootFeature()
        }
    )
}
