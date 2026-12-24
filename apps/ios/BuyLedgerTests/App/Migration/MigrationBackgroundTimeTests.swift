//
//  MigrationBackgroundTimeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import Testing
import UIKit

@testable import BuyLedger

/// `MigrationBackgroundTime` 向系統要背景執行時間與歸還的單元測試
@MainActor
struct MigrationBackgroundTimeTests {

    // MARK: - Properties

    /// 取代系統的背景執行時間
    private let system = SystemSpy()

    /// 驗證還有工作時只要一段時間，工作都結束後才歸還
    @Test(.timeLimit(.minutes(1)))
    func request_還有工作時要兩次_只要一段並在結束後歸還() async {
        // Given
        let idle = Signal()
        let ended = Signal()
        system.onEnd = { ended.send() }
        let backgroundTime = makeBackgroundTime { await idle.wait() }

        // When
        backgroundTime.request()
        backgroundTime.request()
        let endedBeforeIdle = system.endedTaskIDs
        idle.send()
        await ended.wait()

        // Then
        #expect(system.beginCount == 1)
        #expect(endedBeforeIdle == [])
        #expect(system.endedTaskIDs == [UIBackgroundTaskIdentifier(rawValue: 1)])
    }

    /// 驗證時間用完時立刻歸還，下次進入背景再要的時間不會被前一次的等待歸還
    @Test(.timeLimit(.minutes(1)))
    func request_時間用完後再要_前一次的等待不歸還新的時間() async {
        // Given
        let firstIdle = Signal()
        let secondIdle = Signal()
        let ended = Signal()
        let remainingSignals = LockIsolated([firstIdle, secondIdle])
        let backgroundTime = makeBackgroundTime {
            await remainingSignals.withValue { $0.removeFirst() }.wait()
        }
        backgroundTime.request()
        await waitUntil { remainingSignals.value.count == 1 }

        // When
        system.expire()
        let endedAfterExpiration = system.endedTaskIDs
        backgroundTime.request()
        await waitUntil { remainingSignals.value.isEmpty }
        firstIdle.send()
        // 讓前一次的等待有機會執行完
        for _ in 1...20 {
            await Task.yield()
        }
        let endedAfterFirstIdle = system.endedTaskIDs
        system.onEnd = { ended.send() }
        secondIdle.send()
        await ended.wait()

        // Then
        #expect(endedAfterExpiration == [UIBackgroundTaskIdentifier(rawValue: 1)])
        #expect(endedAfterFirstIdle == endedAfterExpiration)
        #expect(system.beginCount == 2)
        #expect(
            system.endedTaskIDs == [
                UIBackgroundTaskIdentifier(rawValue: 1),
                UIBackgroundTaskIdentifier(rawValue: 2),
            ]
        )
    }

    /// 驗證系統不給時間時不歸還，下次進入背景再要一次
    @Test
    func request_系統不給時間_不歸還且可以再要() {
        // Given
        system.isAvailable = false
        let backgroundTime = makeBackgroundTime {}

        // When
        backgroundTime.request()
        backgroundTime.request()

        // Then
        #expect(system.beginCount == 2)
        #expect(system.endedTaskIDs == [])
    }
}

// MARK: - Nested Types

private extension MigrationBackgroundTimeTests {

    /// 記下要到與歸還的時間
    @MainActor
    final class SystemSpy {

        /// 是否給時間
        var isAvailable = true

        /// 歸還時呼叫
        var onEnd: () -> Void = {}

        /// 要過幾次時間
        private(set) var beginCount = 0

        /// 依順序歸還的識別碼
        private(set) var endedTaskIDs: [UIBackgroundTaskIdentifier] = []

        /// 最後一次要時間時收到的處理方式
        private var expirationHandler: (@MainActor @Sendable () -> Void)?

        /// 給出一段時間
        ///
        /// - Parameter expirationHandler: 時間用完時呼叫
        /// - Returns: 從 1 開始遞增的識別碼，不給時間時為 `.invalid`
        func begin(
            _ expirationHandler: @escaping @MainActor @Sendable () -> Void
        ) -> UIBackgroundTaskIdentifier {
            beginCount += 1
            self.expirationHandler = expirationHandler
            return isAvailable ? UIBackgroundTaskIdentifier(rawValue: beginCount) : .invalid
        }

        /// 收回一段時間
        ///
        /// - Parameter taskID: 識別碼
        func end(_ taskID: UIBackgroundTaskIdentifier) {
            endedTaskIDs.append(taskID)
            onEnd()
        }

        /// 通知最後一段時間已經用完
        func expire() {
            expirationHandler?()
        }
    }
}

// MARK: - Private Method

private extension MigrationBackgroundTimeTests {

    /// 讓出主執行緒，直到條件成立
    ///
    /// - Parameter condition: 要等到成立的條件
    func waitUntil(_ condition: () -> Bool) async {
        while !condition() {
            await Task.yield()
        }
    }

    /// 建立使用替身的背景執行時間
    ///
    /// - Parameter waitUntilIdle: 等到沒有還沒結束的工作
    /// - Returns: 受測物件
    func makeBackgroundTime(
        waitUntilIdle: @escaping MigrationService.WaitUntilIdle
    ) -> MigrationBackgroundTime {
        MigrationBackgroundTime(
            waitUntilIdle: waitUntilIdle,
            beginTask: { [system] in system.begin($0) },
            endTask: { [system] in system.end($0) }
        )
    }
}
