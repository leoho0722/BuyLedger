//
//  MoreFeatureMigrationStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `MoreFeature` 的單元測試，以 TestStore 驗證設定頁的輸出如何轉成更多頁事件，以及資料遷移狀態頁的推入、返回與清空
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct MoreFeatureMigrationStatusTests {

    /// 驗證設定頁交出開啟資料遷移狀態頁的輸出後，更多頁在設定頁之上推入狀態頁，設定頁維持開啟
    @Test("設定頁要求開啟資料遷移狀態頁時在它之上推入")
    func path_設定頁要求開啟狀態頁_推入狀態頁() async {
        // Given
        let factory = MockSettingsStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(factory.makeElement())
        let store = makeStore(initial: initial)

        // When
        await store.send(
            .path(.element(id: 0, action: .settings(.delegate(.navigate(.migrationStatus)))))
        )

        // Then
        await store.receive(\.migrationStatusRequested) {
            $0.isMigrationStatusPresented = true
        }
        await store.finish()
        #expect(store.state.currentEntry == .settings)
        #expect(factory.closeCounts == [0])
    }

    /// 驗證開啟的工具不是設定頁時，開啟狀態頁的要求不改變任何狀態
    @Test("開啟的工具不是設定頁時不推入資料遷移狀態頁")
    func migrationStatusRequested_開啟的是其他工具_狀態不變() async {
        // Given
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(
            .fx(MoreFeature.FxElement.State(handle: MockFxStoreFactory().makeHandle()))
        )
        let store = makeStore(initial: initial)

        // When
        await store.send(.migrationStatusRequested)

        // Then
        await store.finish()
        #expect(!store.state.isMigrationStatusPresented)
        #expect(store.state.currentEntry == .fx)
    }

    /// 驗證從狀態頁返回設定頁時只收起狀態頁，保留已讀出的內容，再次開啟不會先閃過空白
    @Test("從資料遷移狀態頁返回時保留已讀出的內容")
    func migrationStatusDismissed_返回設定頁_保留已讀出的內容() async {
        // Given
        let store = makeStore(initial: makePresentedState())

        // When
        await store.send(.view(.migrationStatusDismissed)) {
            $0.isMigrationStatusPresented = false
        }

        // Then
        await store.finish()
        #expect(store.state.migrationStatus.mode == .comparing)
        #expect(store.state.currentEntry == .settings)
    }

    /// 驗證離開設定頁或換到其他工具時，狀態頁收起並清空內容，下次進入設定頁不會直接停在狀態頁
    ///
    /// - Parameter entry: 選取的入口，`nil` 代表回到入口清單
    @Test("離開設定頁時收起資料遷移狀態頁並清空內容", arguments: [nil, .fx] as [MoreFeature.Entry?])
    func entrySelected_狀態頁開啟時離開設定頁_收起並清空內容(entry: MoreFeature.Entry?) async {
        // Given
        let fxFactory = MockFxStoreFactory()
        let store = makeStore(initial: makePresentedState(), fxStoreFactory: fxFactory)

        // When
        await store.send(.view(.entrySelected(entry))) {
            $0.path.removeAll()
            if let handle = fxFactory.handles.last {
                $0.path.append(.fx(MoreFeature.FxElement.State(handle: handle)))
            }
            $0.isMigrationStatusPresented = false
            $0.migrationStatus = MigrationStatusFeature.State()
        }

        // Then
        await store.finish()
        #expect(store.state.currentEntry == entry)
        #expect(fxFactory.handles.count == (entry == .fx ? 1 : 0))
    }

    /// 驗證設定頁的每種輸出轉成的更多頁事件：狀態頁由更多頁推入，其他目的地與設定變更交給根功能
    @Test("設定頁的每種輸出轉成對應的更多頁事件")
    func action_設定頁的各種輸出_轉成對應事件() {
        // Given
        var snapshot = SettingsSnapshot.default
        snapshot.language = .english

        // When
        let migrationStatus = MoreFeature.action(forSettings: .navigate(.migrationStatus))
        let otherDestination = MoreFeature.action(forSettings: .navigate(.allOrders))
        let preferences = MoreFeature.action(forSettings: .preferencesChanged(snapshot))

        // Then
        #expect(migrationStatus.is(\.migrationStatusRequested))
        #expect(otherDestination[case: \.delegate] == .navigationRequested(.allOrders))
        #expect(preferences[case: \.delegate] == .preferencesChanged(snapshot))
    }
}

// MARK: - Private Method

private extension MoreFeatureMigrationStatusTests {

    /// 建立設定頁之上已推入狀態頁、狀態頁已讀出模式的更多頁狀態
    ///
    /// - Returns: 設定頁的識別值為 0 的更多頁狀態
    func makePresentedState() -> MoreFeature.State {
        var state = MoreFeature.State(appVersion: "1.7.0")
        state.path.append(MockSettingsStoreFactory().makeElement())
        state.isMigrationStatusPresented = true
        state.migrationStatus.mode = .comparing
        return state
    }

    /// 建立更多頁的 `TestStore`
    ///
    /// - Parameters:
    ///   - initial: 要驗證的初始狀態
    ///   - fxStoreFactory: 建立匯率頁 Store 的替身；沒有傳入時取用工廠會讓測試失敗
    /// - Returns: 驗證更多頁的 store
    func makeStore(
        initial: MoreFeature.State,
        fxStoreFactory: MockFxStoreFactory? = nil
    ) -> TestStoreOf<MoreFeature> {
        TestStore(initialState: initial) {
            MoreFeature()
        } withDependencies: {
            $0.defaultInMemoryStorage = InMemoryStorage()
            if let fxStoreFactory {
                $0.fxStoreFactory = fxStoreFactory.factory
            }
        }
    }
}
