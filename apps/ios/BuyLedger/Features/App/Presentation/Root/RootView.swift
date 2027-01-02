//
//  RootView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import SwiftUI

/// 一個視窗的根畫面，資料不能使用時顯示啟動階段的畫面，其餘呈現自適應根導覽
struct RootView: View {

    // MARK: - Properties

    /// 這個視窗的場景階段，用來判斷哪一個視窗正在使用
    @Environment(\.scenePhase) private var scenePhase

    /// 這個視窗的根 Coordinator，由 `RootWindowView` 持有
    let coordinator: AppCoordinator

    // MARK: - Body

    /// 依啟動階段切換畫面，並套用 App 選用的語系；要先解鎖才看得到的復原畫面由鎖定畫面取代
    var body: some View {
        ZStack {
            if coordinator.session.viewState.showsLockScreen, !coordinator.isDataAvailable {
                lockScreen
            } else {
                launchPhase
            }
        }
        .environment(coordinator)
        .environment(\.locale, coordinator.language.locale)
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            coordinator.windowPhaseChanged(to: AppScenePhase(newPhase))
        }
    }
}

// MARK: - Private Views

private extension RootView {

    /// 目前啟動階段的畫面，資料可以使用時是主內容
    var launchPhase: some View {
        LaunchPhaseView(
            phase: coordinator.session.viewState.phase,
            makeMigrationStatusModel: { [session = coordinator.session] blockReason in
                session.makeMigrationStatusModel(blockReason: blockReason)
            },
            send: coordinator.session.send
        ) {
            mainContent
        }
    }

    /// App 鎖定畫面
    var lockScreen: some View {
        AppLockView(
            viewState: coordinator.session.viewState.lock,
            send: coordinator.session.send
        )
    }

    /// 資料可以使用時的主內容，單一容器包住鎖定畫面、同意頁與一般佈局的切換；鎖定不會關閉任何共用 Store
    var mainContent: some View {
        ZStack {
            if coordinator.session.viewState.showsLockScreen {
                lockScreen
            } else if coordinator.session.viewState.needsTelemetryConsent {
                TelemetryConsentView(send: coordinator.session.send)
            } else {
                RootNavigationLayout(language: coordinator.language)
            }
        }
        .modifier(LateFailureNoticeModifier())
    }
}

// MARK: - Preview

#if DEBUG

#Preview("Root") {
    RootView(coordinator: .previewValue)
}

#endif
