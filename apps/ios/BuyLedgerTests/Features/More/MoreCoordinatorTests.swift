//
//  MoreCoordinatorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `MoreCoordinator` 開啟、替換與離開工具的單元測試
@MainActor
struct MoreCoordinatorTests {

    /// 各畫面的 Store 工廠替身
    private let stores = MockAppStoreFactories()

    /// 驗證一開始沒有開啟工具，也不建立任何 Store
    @Test("一開始停在入口清單，不建立 Store")
    func init_建立_沒有開啟工具() {
        // When
        let coordinator = makeCoordinator()

        // Then
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.currentEntry == nil)
        #expect(!coordinator.isPresentingModal)
        #expect(entriesOfCreatedStores.isEmpty)
    }

    // spectra-scenario: shared-presentation-store / Popping the customers screen
    /// 驗證每個入口只取用自己的工廠，返回入口清單時 Store 關閉一次
    ///
    /// - Parameter entry: 要開啟的入口
    @Test("每個入口只建立自己的 Store，返回時關閉一次", arguments: MoreCoordinator.Entry.allCases)
    func select_開啟再返回_只建立與關閉自己的Store(entry: MoreCoordinator.Entry) {
        // Given
        let coordinator = makeCoordinator()

        // When
        coordinator.select(entry)
        let currentEntry = coordinator.currentEntry
        let createdEntries = entriesOfCreatedStores
        coordinator.select(nil)

        // Then
        #expect(currentEntry == entry)
        #expect(createdEntries == [entry])
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.currentEntry == nil)
        #expect(allCloseCounts == [1])
    }

    // spectra-scenario: shared-presentation-store / Selecting the tool that is already open
    /// 驗證重選已經開著的工具時保留原本的 Store，不取用工廠
    ///
    /// - Parameter entry: 已經開著的入口
    @Test("重選已經開著的工具時保留原本的 Store", arguments: MoreCoordinator.Entry.allCases)
    func select_重選同一個工具_保留原本的Store(entry: MoreCoordinator.Entry) {
        // Given
        let coordinator = makeCoordinator()
        coordinator.select(entry)
        let path = coordinator.path

        // When
        coordinator.select(entry)

        // Then
        #expect(coordinator.path == path)
        #expect(allCloseCounts == [0])
    }

    /// 驗證改選另一個工具時取代目前的工具並關閉它的 Store
    @Test("改選另一個工具時取代目前的工具")
    func select_改選另一個工具_取代並關閉前一個() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.select(.fx)

        // When
        coordinator.select(.quote)

        // Then
        #expect(coordinator.currentEntry == .quote)
        #expect(coordinator.path.count == 1)
        #expect(stores.fx.closeCounts == [1])
        #expect(stores.quote.closeCounts == [0])
    }

    /// 驗證商品類別與對帳狀態共用同一種畫面，但仍是兩個入口，互換時重新建立
    @Test("商品類別與對帳狀態是兩個入口，互換時重新建立")
    func select_類別換到對帳狀態_重新建立() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.select(.categories)
        let categoriesID = coordinator.path.last?.id

        // When
        coordinator.select(.reconciliationStatuses)

        // Then
        #expect(stores.lookupManagement.requests == [.category, .reconciliationStatus])
        #expect(stores.lookupManagement.closeCounts == [1, 0])
        #expect(coordinator.path.last?.id != categoriesID)
    }

    /// 驗證返回後再開啟同一個工具時重新建立 Store，畫面的識別值也不同
    @Test("返回後再開啟同一個工具時重新建立")
    func select_返回後再開啟_重新建立() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.select(.fx)
        let previousID = coordinator.path.last?.id
        coordinator.select(nil)

        // When
        coordinator.select(.fx)

        // Then
        #expect(stores.fx.closeCounts == [1, 0])
        #expect(coordinator.path.last?.id != previousID)
    }

    /// 驗證設定頁以 App 版本與舊資料的狀態建立一次
    @Test("開啟設定頁時以 App 提供的內容建立一次")
    func select_設定頁_以App提供的內容建立一次() {
        // Given
        let coordinator = makeCoordinator()

        // When
        coordinator.select(.settings)
        coordinator.open(.settings)

        // Then
        #expect(
            stores.settings.requests == [
                SettingsStoreFactory.Request(appVersion: "2.9.1", legacyData: .pendingImport),
            ]
        )
    }

    /// 驗證目前的工具呈現確認框或 sheet 時回報呈現中
    @Test("目前的工具有確認框時回報呈現中")
    func isPresentingModal_工具有確認框_回報呈現中() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.select(.settings)
        let store = try #require(stores.settings.stores.first)
        var presenting = SettingsViewState.sample
        presenting.alert = .deviceUnsupported
        store.viewStateOnIntent = presenting
        let initial = coordinator.isPresentingModal

        // When
        coordinator.requestMigrationStatus()

        // Then
        #expect(!initial)
        #expect(coordinator.isPresentingModal)
    }

    // spectra-scenario: shared-presentation-store / Leaving a screen that still has an output
    /// 驗證客戶頁的目的地交給根 Coordinator，關閉前還沒取走的也送達一次
    @Test("客戶頁的目的地交給根 Coordinator，關閉前的也送達一次")
    func select_客戶頁離開時有等待中的輸出_送達一次() throws {
        // Given
        let log = RequestLog()
        let coordinator = makeCoordinator(log: log)
        coordinator.select(.customers)
        let store = try #require(stores.customers.stores.first)
        coordinator.receive(.customers(.navigate(.ordersOfCustomer(customerName: "Amy"))))
        store.emit(.navigate(.ordersOfCustomer(customerName: "Bo")))

        // When
        coordinator.select(nil)

        // Then
        #expect(
            log.destinations.values == [
                .ordersOfCustomer(customerName: "Amy"),
                .ordersOfCustomer(customerName: "Bo"),
            ]
        )
        #expect(store.closeCount == 1)
    }

    // spectra-scenario: app-settings / A settings write reaches every screen
    /// 驗證設定變更交給根層，離開設定頁前還沒取走的也送達一次
    @Test("設定變更交給根層，離開前還沒取走的也送達一次")
    func select_設定頁離開時有等待中的設定變更_送達一次() throws {
        // Given
        let log = RequestLog()
        let coordinator = makeCoordinator(log: log)
        coordinator.select(.settings)
        let store = try #require(stores.settings.stores.first)
        var english = SettingsSnapshot.default
        english.language = .english
        coordinator.receive(.settings(.preferencesChanged(.default)))
        store.emit(.preferencesChanged(english))

        // When
        coordinator.select(.fx)

        // Then
        #expect(log.preferences == [.default, english])
        #expect(store.closeCount == 1)
    }
}

// MARK: - Nested Types

private extension MoreCoordinatorTests {

    /// 依順序記下交給根層的要求
    @MainActor
    final class RequestLog {

        /// 依順序的目的地
        let destinations = DestinationLog()

        /// 依順序的偏好變更
        var preferences: [SettingsSnapshot] = []
    }
}

// MARK: - Computed Properties

private extension MoreCoordinatorTests {

    /// 每建立一個 Store 就列出一次它的入口；商品類別與對帳狀態共用同一種工廠，以要求區分
    var entriesOfCreatedStores: [MoreCoordinator.Entry] {
        var entries: [MoreCoordinator.Entry] = stores.lookupManagement.requests.map { kind in
            switch kind {
            case .category:
                .categories

            case .reconciliationStatus:
                .reconciliationStatuses
            }
        }
        entries += stores.fx.stores.map { _ in .fx }
        entries += stores.customers.stores.map { _ in .customers }
        entries += stores.quote.stores.map { _ in .quote }
        entries += stores.orderSourceManagement.stores.map { _ in .orderSources }
        entries += stores.paymentMethodManagement.stores.map { _ in .paymentMethods }
        entries += stores.feeItemManagement.stores.map { _ in .feeItems }
        entries += stores.settings.stores.map { _ in .settings }
        return entries
    }

    /// 所有工具的 Store 關閉次數
    var allCloseCounts: [Int] {
        let closeCounts: [[Int]] = [
            stores.lookupManagement.closeCounts,
            stores.fx.closeCounts,
            stores.customers.closeCounts,
            stores.quote.closeCounts,
            stores.orderSourceManagement.closeCounts,
            stores.paymentMethodManagement.closeCounts,
            stores.feeItemManagement.closeCounts,
            stores.settings.closeCounts,
        ]
        return closeCounts.flatMap { $0 }
    }
}

// MARK: - Private Method

private extension MoreCoordinatorTests {

    /// 建立沒有開啟工具的 Coordinator
    ///
    /// - Parameter log: 記下交給根層的要求
    /// - Returns: 受測的 Coordinator
    func makeCoordinator(log: RequestLog = RequestLog()) -> MoreCoordinator {
        MoreCoordinator(
            factories: stores.factories,
            appVersion: "2.9.1",
            legacyData: { .pendingImport },
            makeMigrationStatusModel: {
                MigrationStatusModel(
                    viewState: MigrationStatusViewState(openedFrom: nil),
                    migrationService: FakeMigrationService().service,
                    now: { TestEnvironment.fixedNow }
                )
            },
            navigate: { log.destinations.append($0) },
            preferencesChanged: { log.preferences.append($0) }
        )
    }
}
