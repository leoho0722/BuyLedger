//
//  MoreCoordinatorMigrationStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `MoreCoordinator` 在設定頁之上推入與收起資料遷移狀態頁的單元測試
@MainActor
struct MoreCoordinatorMigrationStatusTests {

    /// 各畫面的 Store 工廠替身
    private let stores = MockAppStoreFactories()

    /// 驗證設定頁的 Store 決定開啟時，把目的地交給根 Coordinator，不自己推入
    @Test("設定頁要求時把目的地交給根 Coordinator")
    func requestMigrationStatus_設定頁的Store同意_交給根Coordinator() throws {
        // Given
        let destinations = DestinationLog()
        let coordinator = makeCoordinator(destinations: destinations)
        coordinator.open(.settings)
        let store = try #require(stores.settings.stores.first)
        store.outputsOnIntent = [.navigate(.migrationStatus)]

        // When
        coordinator.requestMigrationStatus()

        // Then
        #expect(
            store.hasReceived(
                [SharedPresentation.settings.SettingsIntent.MigrationStatusTapped.shared]
            )
        )
        #expect(destinations.values == [.migrationStatus])
        #expect(!coordinator.isMigrationStatusPresented)
    }

    /// 驗證開著其他工具時不要求，設定頁離開後才送達的要求也不會把使用者帶回去
    @Test("目前不是設定頁時不要求狀態頁")
    func receive_目前是其他工具_不要求狀態頁() throws {
        // Given
        let destinations = DestinationLog()
        let coordinator = makeCoordinator(destinations: destinations)
        coordinator.open(.settings)
        let store = try #require(stores.settings.stores.first)
        store.emit(.navigate(.migrationStatus))

        // When
        coordinator.open(.fx)
        coordinator.requestMigrationStatus()

        // Then
        #expect(destinations.values.isEmpty)
        #expect(!coordinator.isMigrationStatusPresented)
        #expect(coordinator.currentEntry == .fx)
    }

    /// 驗證推入狀態頁時設定頁留著，不論原本開著什麼
    ///
    /// - Parameter entry: 更多分頁目前開著的工具；沒有時為 `nil`
    @Test(
        "推入狀態頁時設定頁在它之下",
        arguments: [nil, .fx, .settings] as [MoreCoordinator.Entry?]
    )
    func showMigrationStatus_不論開著什麼_在設定頁之上推入(entry: MoreCoordinator.Entry?) {
        // Given
        let coordinator = makeCoordinator()
        coordinator.select(entry)

        // When
        coordinator.showMigrationStatus()

        // Then
        #expect(coordinator.isMigrationStatusPresented)
        #expect(coordinator.migrationStatus != nil)
        #expect(coordinator.currentEntry == .settings)
        #expect(stores.settings.closeCounts == [0])
    }

    /// 驗證返回設定頁時保留狀態頁的內容，再次推入時沿用
    @Test("返回設定頁後再推入時沿用同一份內容")
    func dismissMigrationStatus_返回後再推入_沿用同一份內容() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showMigrationStatus()
        let model = try #require(coordinator.migrationStatus)

        // When
        coordinator.dismissMigrationStatus()
        let isPresentedAfterDismissal = coordinator.isMigrationStatusPresented
        coordinator.showMigrationStatus()

        // Then
        #expect(!isPresentedAfterDismissal)
        #expect(coordinator.isMigrationStatusPresented)
        #expect(coordinator.migrationStatus === model)
    }

    /// 驗證離開設定頁時收起狀態頁並清空內容
    ///
    /// - Parameter entry: 改選的入口；返回入口清單時為 `nil`
    @Test(
        "離開設定頁時收起狀態頁並清空內容",
        arguments: [nil, .fx] as [MoreCoordinator.Entry?]
    )
    func select_狀態頁開著時離開設定頁_收起並清空(entry: MoreCoordinator.Entry?) {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showMigrationStatus()

        // When
        coordinator.select(entry)

        // Then
        #expect(!coordinator.isMigrationStatusPresented)
        #expect(coordinator.migrationStatus == nil)
        #expect(coordinator.currentEntry == entry)
        #expect(stores.settings.closeCounts == [1])
    }

    /// 驗證重選設定頁時，已經推入的狀態頁留著
    @Test("重選設定頁時保留已推入的狀態頁")
    func open_狀態頁開著時重選設定頁_保留狀態頁() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showMigrationStatus()

        // When
        coordinator.open(.settings)

        // Then
        #expect(coordinator.isMigrationStatusPresented)
        #expect(stores.settings.closeCounts == [0])
    }
}

// MARK: - Private Method

private extension MoreCoordinatorMigrationStatusTests {

    /// 建立沒有開啟工具的 Coordinator
    ///
    /// - Parameter destinations: 記下交給根 Coordinator 的目的地
    /// - Returns: 受測的 Coordinator
    func makeCoordinator(
        destinations: DestinationLog = DestinationLog()
    ) -> MoreCoordinator {
        MoreCoordinator(
            factories: stores.factories,
            appVersion: "1.0",
            legacyData: { .imported },
            makeMigrationStatusModel: {
                MigrationStatusModel(
                    viewState: MigrationStatusViewState(openedFrom: nil),
                    migrationService: FakeMigrationService().service,
                    now: { TestEnvironment.fixedNow }
                )
            },
            navigate: { destinations.append($0) },
            preferencesChanged: { _ in }
        )
    }
}
