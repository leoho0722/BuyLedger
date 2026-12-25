//
//  AppForegroundSignalTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `AppForegroundSignal` 通知訂閱者的單元測試
@Suite(.timeLimit(.minutes(1)))
struct AppForegroundSignalTests {

    /// 驗證訂閱之後送出的訊號，每個訂閱者都收到
    @Test("訂閱之後送出的訊號，每個訂閱者都收到")
    func send_兩個訂閱者_都收到() async {
        // Given
        let signal = AppForegroundSignal()
        var first = signal.events().makeAsyncIterator()
        var second = signal.events().makeAsyncIterator()

        // When
        signal.send()
        let firstValue: Void? = await first.next()
        let secondValue: Void? = await second.next()

        // Then
        #expect(firstValue != nil)
        #expect(secondValue != nil)
    }

    /// 驗證消費訂閱的工作取消時串流結束
    @Test("消費訂閱的工作取消時串流結束")
    func events_消費端取消_串流結束() async {
        // Given
        let signal = AppForegroundSignal()
        let events = signal.events()
        let task = Task {
            var count = 0
            for await _ in events {
                count += 1
            }
            return count
        }

        // When
        task.cancel()
        let count = await task.value
        // 取消後的訊號沒有訂閱者接收
        signal.send()

        // Then
        #expect(count == 0)
    }
}
