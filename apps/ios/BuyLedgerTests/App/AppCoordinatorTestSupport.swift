//
//  AppCoordinatorTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 一個行程的共用物件替身，可以開多個視窗，每個視窗各一個 `AppCoordinator`
@MainActor
final class AppCoordinatorTestSupport {

    // MARK: - Properties

    /// 各畫面的 Store 工廠替身，所有視窗共用
    let stores = MockAppStoreFactories()

    /// App 層級的 Store 替身
    let sessionStore: MockAppSessionStoreFactory

    /// 記下啟動準備與每日比對的遷移操作
    let migrationService: FakeMigrationService

    /// 顯示寫入失敗通知之前等待的時鐘
    let clock = ManualClock()

    /// 目前選用的介面語言
    let languageSetting = AppLanguageSetting(language: .traditionalChinese)

    /// 交給每個視窗的共用物件
    let dependencies: AppCoordinator.Dependencies

    // MARK: - Init

    /// 建立共用物件的替身，還沒有任何視窗
    ///
    /// - Parameters:
    ///   - session: 啟動階段、App 鎖定與寫入失敗的內容，預設主內容可以出現
    ///   - photoService: 匯入照片與刪除暫存檔的操作，預設不做任何事
    init(session: AppSessionViewState = .sample, photoService: PhotoService = .previewValue) {
        let sessionStore = MockAppSessionStoreFactory(viewState: session)
        let migrationService = FakeMigrationService()
        self.sessionStore = sessionStore
        self.migrationService = migrationService
        dependencies = AppCoordinator.Dependencies(
            session: AppSession(
                storeFactory: sessionStore.factory,
                scenePhase: .inactive,
                migrationService: migrationService.service,
                currencyMetadataService: CurrencyMetadataService(
                    fetchCodes: { [] },
                    refreshIfStale: { _ in true }
                ),
                notifyForeground: {},
                now: { TestEnvironment.fixedNow }
            ),
            factories: stores.factories,
            languageSetting: languageSetting,
            activeWindow: ActiveWindowTracker(),
            photoService: photoService,
            photoLoader: .fixed(),
            appVersion: "1.0",
            clock: clock
        )
    }
}

// MARK: - Internal Method

extension AppCoordinatorTestSupport {

    /// 開一個視窗；和 `RootView` 第一次出現時相同，資料可以使用時就建立常駐分頁的 Store
    ///
    /// - Returns: 這個視窗的 Coordinator
    func openWindow() -> AppCoordinator {
        let coordinator = AppCoordinator(dependencies: dependencies)
        coordinator.dataAvailabilityChanged()
        return coordinator
    }

    /// 改變啟動階段、App 鎖定或寫入失敗的內容，並等到 `AppSession` 換成新的值
    ///
    /// - Parameter change: 要做的改變
    func updateSession(_ change: (inout AppSessionViewState) -> Void) async {
        var expected = dependencies.session.viewState
        change(&expected)
        sessionStore.update { $0 = expected }
        await ObservationTestSupport.wait {
            self.dependencies.session.viewState == expected
        }
    }
}
