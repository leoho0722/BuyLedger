//
//  LedgerBackgroundTimeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Testing
import UIKit

@testable import BuyLedger

/// `LedgerBackgroundTime` 向系統要背景執行時間與歸還的單元測試
@MainActor
struct LedgerBackgroundTimeTests {

    // MARK: - Properties

    /// 取代系統的背景執行時間
    private let system = SystemSpy()

    /// 驗證還有工作時只要一段時間，工作都結束後才歸還
    @Test("還有工作時要兩次，只要一段時間並在結束後歸還", .timeLimit(.minutes(1)))
    func request_還有工作時要兩次_只要一段並在結束後歸還() async {
        // Given
        let idle = Signal()
        let backgroundTime = makeBackgroundTime(waitUntilIdle: { await idle.wait() })

        // When
        let waiting = backgroundTime.request()
        let repeatedWaiting = backgroundTime.request()
        let endedBeforeIdle = system.endedTaskIDs
        idle.send()
        await waiting?.value

        // Then
        #expect(repeatedWaiting == nil)
        #expect(system.beginCount == 1)
        #expect(endedBeforeIdle == [])
        #expect(system.endedTaskIDs == [UIBackgroundTaskIdentifier(rawValue: 1)])
    }

    /// 驗證時間用完時立刻歸還，下次進入背景再要的時間不會被前一次的等待歸還
    @Test("時間用完後再要，前一次的等待不歸還新的時間", .timeLimit(.minutes(1)))
    func request_時間用完後再要_前一次的等待不歸還新的時間() async {
        // Given
        let firstIdle = Signal()
        let secondIdle = Signal()
        let idle = LockIsolated(firstIdle)
        let hasStartedWaiting = Signal()
        let backgroundTime = makeBackgroundTime(waitUntilIdle: {
            let currentIdle = idle.value
            hasStartedWaiting.send()
            await currentIdle.wait()
        })
        let firstWaiting = backgroundTime.request()
        await hasStartedWaiting.wait()

        // When
        system.expire()
        let endedAfterExpiration = system.endedTaskIDs
        idle.setValue(secondIdle)
        let secondWaiting = backgroundTime.request()
        firstIdle.send()
        await firstWaiting?.value
        let endedAfterFirstIdle = system.endedTaskIDs
        secondIdle.send()
        await secondWaiting?.value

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
    @Test("系統不給時間時不歸還，之後可以再要")
    func request_系統不給時間_不歸還且可以再要() {
        // Given
        system.isAvailable = false
        let backgroundTime = makeBackgroundTime(waitUntilIdle: {})

        // When
        backgroundTime.request()
        backgroundTime.request()

        // Then
        #expect(system.beginCount == 2)
        #expect(system.endedTaskIDs == [])
    }

    /// 驗證背景時間涵蓋畫面啟動的寫入：寫入還沒結束時不等資料遷移也不歸還
    @Test("寫入還沒結束時不等資料遷移，也不歸還時間", .timeLimit(.minutes(1)))
    func request_寫入還沒結束_不等遷移也不歸還() async {
        // Given
        let commits = Signal()
        let hasStartedWaiting = Signal()
        let log = EventLog()
        let backgroundTime = makeBackgroundTime(
            waitForCommits: {
                log.append("開始等寫入")
                hasStartedWaiting.send()
                await commits.wait()
                log.append("寫入結束")
            },
            waitUntilIdle: { log.append("等資料遷移") }
        )

        // When
        let waiting = backgroundTime.request()
        await hasStartedWaiting.wait()
        let eventsWhileCommitting = log.events
        let endedWhileCommitting = system.endedTaskIDs
        commits.send()
        await waiting?.value

        // Then
        #expect(eventsWhileCommitting == ["開始等寫入"])
        #expect(endedWhileCommitting == [])
        #expect(log.events == ["開始等寫入", "寫入結束", "等資料遷移"])
        #expect(system.endedTaskIDs == [UIBackgroundTaskIdentifier(rawValue: 1)])
    }

    /// 驗證等資料遷移期間回到前景啟動新的寫入，再進入背景時，等這筆寫入結束才歸還
    @Test("等資料遷移期間啟動新的寫入再進入背景，等它結束才歸還", .timeLimit(.minutes(1)))
    func request_等遷移期間又有新的寫入_再等一輪才歸還() async {
        // Given
        let migration = Signal()
        let hasReachedMigration = Signal()
        let newCommit = Signal()
        let hasStartedSecondRound = Signal()
        let roundCount = LockIsolated(0)
        let backgroundTime = makeBackgroundTime(
            waitForCommits: {
                let round = roundCount.withValue { count in
                    count += 1
                    return count
                }
                guard round == 2 else {
                    return
                }
                hasStartedSecondRound.send()
                await newCommit.wait()
            },
            waitUntilIdle: {
                hasReachedMigration.send()
                await migration.wait()
            }
        )
        let waiting = backgroundTime.request()
        await hasReachedMigration.wait()

        // When
        let repeatedWaiting = backgroundTime.request()
        migration.send()
        await hasStartedSecondRound.wait()
        let endedWhileCommitting = system.endedTaskIDs
        newCommit.send()
        await waiting?.value

        // Then
        #expect(repeatedWaiting == nil)
        #expect(endedWhileCommitting == [])
        #expect(roundCount.value == 2)
        #expect(system.beginCount == 1)
        #expect(system.endedTaskIDs == [UIBackgroundTaskIdentifier(rawValue: 1)])
    }

    /// 驗證沒有遷移物件時仍等畫面啟動的寫入結束才歸還
    @Test("沒有遷移物件時仍等寫入結束才歸還", .timeLimit(.minutes(1)))
    func request_沒有遷移物件_寫入結束後才歸還() async {
        // Given
        let commits = Signal()
        let hasStartedWaiting = Signal()
        let backgroundTime = makeBackgroundTime(
            waitForCommits: {
                hasStartedWaiting.send()
                await commits.wait()
            },
            waitUntilIdle: nil
        )

        // When
        let waiting = backgroundTime.request()
        await hasStartedWaiting.wait()
        let endedWhileCommitting = system.endedTaskIDs
        commits.send()
        await waiting?.value

        // Then
        #expect(endedWhileCommitting == [])
        #expect(system.endedTaskIDs == [UIBackgroundTaskIdentifier(rawValue: 1)])
    }
}

// MARK: - Nested Types

private extension LedgerBackgroundTimeTests {

    /// 記下要到與歸還的時間
    @MainActor
    final class SystemSpy {

        /// 是否給時間
        var isAvailable = true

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
        }

        /// 通知最後一段時間已經用完
        func expire() {
            expirationHandler?()
        }
    }
}

// MARK: - Private Method

private extension LedgerBackgroundTimeTests {

    /// 建立使用替身的背景執行時間
    ///
    /// - Parameters:
    ///   - waitForCommits: 等到畫面啟動的寫入全部結束
    ///   - waitUntilIdle: 等到資料遷移沒有還沒結束的工作
    /// - Returns: 受測物件
    func makeBackgroundTime(
        waitForCommits: @escaping LedgerBackgroundTime.WaitForCommits = {},
        waitUntilIdle: MigrationService.WaitUntilIdle?
    ) -> LedgerBackgroundTime {
        LedgerBackgroundTime(
            waitForCommits: waitForCommits,
            waitUntilIdle: waitUntilIdle,
            beginTask: { [system] in system.begin($0) },
            endTask: { [system] in system.end($0) }
        )
    }
}
