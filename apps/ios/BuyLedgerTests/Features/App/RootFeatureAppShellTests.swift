//
//  RootFeatureAppShellTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 TestStore 驗證設定頁送出的變更同步到殼層偏好與 App 鎖定投影
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct RootFeatureAppShellTests {

    // spectra-scenario: app-settings / A settings write updates the root's preferences
    /// 驗證設定頁改語言時，根偏好的語言改為英文，其他偏好維持原值
    @Test
    func more_設定改語言_殼層偏好同步() async {
        // Given
        var expected = SettingsSnapshot.default
        expected.language = .english
        let factory = MockSettingsStoreFactory()
        let store = makeStore(factory: factory)

        // When
        await store.send(settingsChange(expected))

        // Then
        await store.receive(\.more.delegate.preferencesChanged, expected) {
            $0.preferences = expected
        }
        await store.finish()
        #expect(store.state.preferences.language == .english)
        #expect(factory.closeCounts == [0])
    }

    /// 驗證 App 已解鎖且無解鎖失敗紀錄時，設定頁關閉生物辨識解鎖，只同步設定與鎖定投影，不改動鎖定與失敗狀態
    ///
    /// - Throws: 解鎖失敗的紀錄已存在時由 `try #require` 丟出
    @Test
    func more_設定關閉App鎖定_鎖定投影同步為關閉() async throws {
        // Given
        var preferences = SettingsSnapshot.default
        preferences.isBiometricUnlockEnabled = true
        var initial = RootFeature.State(preferences: preferences)
        initial.appLock.isLocked = false
        try #require(!initial.appLock.unlockDidFail)
        var expected = preferences
        expected.isBiometricUnlockEnabled = false
        let store = makeStore(initial: initial)

        // When
        await store.send(settingsChange(expected))

        // Then
        await store.receive(\.more.delegate.preferencesChanged, expected) {
            $0.preferences = expected
            $0.appLock.isBiometricUnlockEnabled = false
        }
        await store.finish()
        #expect(!store.state.appLock.isLocked)
        #expect(!store.state.appLock.unlockDidFail)
    }

    /// 驗證設定頁通過驗證啟用 App 鎖定後，鎖定投影立即啟用，使用中的 App 不會因此鎖定
    @Test("設定頁啟用 App 鎖定後鎖定投影立即啟用，使用中的 App 不鎖定")
    func more_設定啟用App鎖定_鎖定投影啟用而且不鎖定() async {
        // Given
        var expected = SettingsSnapshot.default
        expected.isBiometricUnlockEnabled = true
        let store = makeStore()

        // When
        await store.send(settingsChange(expected))

        // Then
        await store.receive(\.more.delegate.preferencesChanged, expected) {
            $0.preferences = expected
            $0.appLock.isBiometricUnlockEnabled = true
        }
        await store.finish()
        #expect(!store.state.appLock.isLocked)
    }
}

// MARK: - Private Method

private extension RootFeatureAppShellTests {

    /// 建立更多頁已開啟設定頁的根功能 `TestStore`
    ///
    /// - Parameters:
    ///   - initial: 還沒有開啟工具的根狀態
    ///   - factory: 建立設定頁 Store 的替身
    /// - Returns: 設定頁的識別值為 0 的 store
    func makeStore(
        initial: RootFeature.State = RootFeature.State(),
        factory: MockSettingsStoreFactory = MockSettingsStoreFactory()
    ) -> TestStoreOf<RootFeature> {
        var initial = initial
        initial.more.path.append(factory.makeElement())
        return TestStore(initialState: initial) {
            RootFeature()
        }
    }

    /// 設定頁送出設定變更的事件
    ///
    /// - Parameter snapshot: 修改後的完整偏好
    /// - Returns: 根功能收到的事件
    func settingsChange(_ snapshot: SettingsSnapshot) -> RootFeature.Action {
        .more(
            .path(.element(id: 0, action: .settings(.delegate(.preferencesChanged(snapshot)))))
        )
    }
}
