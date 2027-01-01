//
//  AppCoordinatorTestEnvironment.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 一個行程的共用物件替身，可以開多個視窗，每個視窗各一個 `AppCoordinator`
@MainActor
struct AppCoordinatorTestEnvironment {

    // MARK: - Properties

    /// 各畫面的 Store 工廠替身，所有視窗共用
    let stores = MockAppStoreFactories()

    /// App 層級的 Store 替身
    let sessionStore: MockAppSessionStoreFactory

    /// 記下啟動準備與每日比對的遷移操作
    let migrationService: MockMigrationService

    /// 顯示寫入失敗通知之前等待的時鐘
    let clock = ManualClock()

    /// 交給每個視窗的共用物件
    let dependencies: AppCoordinator.Dependencies

    // MARK: - Init

    /// 建立共用物件的替身，還沒有任何視窗
    ///
    /// - Parameter session: 啟動階段、App 鎖定與寫入失敗的內容，預設主內容可以出現
    init(session: AppSessionViewState = .sample) {
        let sessionStore = MockAppSessionStoreFactory(viewState: session)
        let migrationService = MockMigrationService()
        self.sessionStore = sessionStore
        self.migrationService = migrationService
        dependencies = AppCoordinator.Dependencies(
            session: AppSession(
                storeFactory: sessionStore.factory,
                scenePhase: .inactive,
                migrationService: migrationService.service,
                notifyForeground: {}
            ),
            factories: stores.factories,
            activeWindowTracker: ActiveWindowTracker(),
            photoService: .previewValue,
            photoLoader: OrderPhotoLoader(photosByHash: [:]),
            appVersion: "1.0",
            clock: clock
        )
    }
}

// MARK: - Internal Method

extension AppCoordinatorTestEnvironment {

    /// 開一個視窗，資料可以使用時就有常駐分頁的 Store
    ///
    /// - Returns: 這個視窗的 Coordinator
    func openWindow() -> AppCoordinator {
        AppCoordinator(dependencies: dependencies)
    }

    /// 改變啟動階段、App 鎖定、介面語言或寫入失敗的內容，並等到 `AppSession` 換成新的值
    ///
    /// - Parameter change: 要做的改變
    func updateSession(_ change: (inout AppSessionViewState) -> Void) async {
        var expected = dependencies.session.viewState
        change(&expected)
        sessionStore.update { $0 = expected }
        await ObservationTestSupport().wait {
            dependencies.session.viewState == expected
        }
    }
}
