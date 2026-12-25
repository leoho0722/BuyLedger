//
//  LaunchConfigurationSignalTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `LaunchConfigurationSignal` 的單元測試
@Suite(.timeLimit(.minutes(1)))
struct LaunchConfigurationSignalTests {

    /// 驗證每個等待的呼叫端都等到送出之後才返回
    @Test("送出之後才放行所有等待的呼叫端")
    func wait_還沒送出_送出後才全部返回() async {
        // Given
        let signal = LaunchConfigurationSignal()
        let log = EventLog()
        // 立刻執行到等待為止，送出時全部都已經登記
        let waiters = (0..<20).map { _ in
            Task.immediate {
                await signal.wait()
                log.append("返回")
            }
        }

        // When
        log.append("送出")
        signal.complete()
        for waiter in waiters {
            await waiter.value
        }

        // Then
        #expect(log.events == ["送出"] + Array(repeating: "返回", count: 20))
    }

    /// 驗證送出之後才開始的等待立刻返回，重複送出也不影響；沒有返回時由時間上限判定失敗
    @Test("送出之後才開始的等待立刻返回")
    func wait_已經送出_立刻返回() async {
        // Given
        let signal = LaunchConfigurationSignal()

        // When
        signal.complete()
        signal.complete()

        // Then
        await signal.wait()
    }

    /// 驗證一個呼叫端取消時自己返回，其他呼叫端仍等到送出
    @Test("取消只讓自己的等待返回")
    func wait_其中一個取消_其他仍等到送出() async {
        // Given
        let signal = LaunchConfigurationSignal()
        let log = EventLog()
        let cancelled = Task.immediate { await signal.wait() }
        let waiting = Task.immediate {
            await signal.wait()
            log.append("返回")
        }

        // When
        cancelled.cancel()
        await cancelled.value
        log.append("送出")
        signal.complete()
        await waiting.value

        // Then
        #expect(log.events == ["送出", "返回"])
    }
}
