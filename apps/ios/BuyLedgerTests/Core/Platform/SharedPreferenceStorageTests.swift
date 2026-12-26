//
//  SharedPreferenceStorageTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `SharedPreferenceStorage` 轉交讀寫與回報變更的單元測試
@Suite(.timeLimit(.minutes(1)))
struct SharedPreferenceStorageTests {

    /// 驗證四種讀取原樣轉交給偏好儲存
    @Test("讀取原樣轉交給偏好儲存")
    func read_四種讀取_轉交給偏好儲存() {
        // Given
        let store = MockUserDefaultsStore()
        store.stringResult = "JPY"
        store.doubleResult = 12_345.67
        store.hasValueResult = true
        let storage = makeStorage(store: store)

        // When
        let string = storage.string(key: "settings.defaultCurrency")
        let boolean = storage.boolean(key: "settings.useAiSummary")
        let double = storage.double(key: "settings.monthlyProfitGoalTwd")
        let hasValue = storage.hasValue(key: "settings.language")

        // Then
        #expect(string == "JPY")
        #expect(boolean == false)
        #expect(double == 12_345.67)
        #expect(hasValue)
        #expect(store.stringReceivedArguments == ["settings.defaultCurrency"])
        #expect(store.boolReceivedArguments == ["settings.useAiSummary"])
        #expect(store.doubleReceivedArguments == ["settings.monthlyProfitGoalTwd"])
        #expect(store.hasValueReceivedArguments == ["settings.language"])
    }

    /// 驗證三種寫入原樣轉交給偏好儲存
    @Test("寫入原樣轉交給偏好儲存")
    func write_三種寫入_轉交給偏好儲存() {
        // Given
        let store = MockUserDefaultsStore()
        let storage = makeStorage(store: store)

        // When
        storage.setString(key: "settings.defaultCurrency", value: "KRW")
        storage.setBoolean(key: "settings.useAiSummary", value: true)
        storage.setDouble(key: "settings.monthlyProfitGoalTwd", value: 10_000_000)

        // Then
        #expect(store.stringSetReceivedArguments.map(\.value) == ["KRW"])
        #expect(store.stringSetReceivedArguments.map(\.key) == ["settings.defaultCurrency"])
        #expect(store.boolSetReceivedArguments.map(\.value) == [true])
        #expect(store.boolSetReceivedArguments.map(\.key) == ["settings.useAiSummary"])
        #expect(store.doubleSetReceivedArguments.map(\.value) == [10_000_000])
        #expect(store.doubleSetReceivedArguments.map(\.key) == ["settings.monthlyProfitGoalTwd"])
    }

    /// 驗證開始觀察時先回報一次，之後 `UserDefaults` 的變更通知再回報，取消後立刻返回
    @Test("註冊後先回報一次，變更通知再回報，取消後返回")
    func observeExternalChanges_變更通知_回報直到取消() async {
        // Given
        let center = NotificationCenter()
        let storage = KotlinReference(makeStorage(store: MockUserDefaultsStore(), center: center))
        let emitter = KotlinReference(RecordingPreferenceChangeEmitter())
        var changes = emitter.object.changes.makeAsyncIterator()
        let task = Task {
            try await storage.object.observeExternalChanges(emitter: emitter.object)
        }

        // When
        let initial: Void? = await changes.next()
        center.post(name: UserDefaults.didChangeNotification, object: nil)
        let changed: Void? = await changes.next()
        task.cancel()

        // Then
        #expect(initial != nil)
        #expect(changed != nil)
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    /// 驗證建立能力時不取用偏好儲存
    @Test("建立時不取用偏好儲存")
    func init_建立能力_不取用偏好儲存() {
        // Given
        let accessCount = LockIsolated(0)

        // When
        _ = SharedPreferenceStorage(
            makeStore: {
                accessCount.withValue { $0 += 1 }
                return MockUserDefaultsStore()
            },
            notificationCenter: NotificationCenter()
        )

        // Then
        #expect(accessCount.value == 0)
    }
}

// MARK: - Private Method

private extension SharedPreferenceStorageTests {

    /// 以替身偏好儲存建立能力
    ///
    /// - Parameters:
    ///   - store: 偏好儲存替身
    ///   - center: 收變更通知的通知中心
    /// - Returns: 讀寫替身的能力
    func makeStorage(
        store: MockUserDefaultsStore,
        center: NotificationCenter = NotificationCenter()
    ) -> SharedPreferenceStorage {
        SharedPreferenceStorage(makeStore: { store }, notificationCenter: center)
    }
}
