//
//  PendingWorkCounterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `PendingWorkCounter` 的單元測試
struct PendingWorkCounterTests {

    /// 驗證沒有還沒結束的工作時立刻返回
    @Test(.timeLimit(.minutes(1)))
    func waitUntilIdle_沒有工作_立刻返回() async {
        // Given
        let counter = PendingWorkCounter()
        counter.begin()
        counter.end()

        // When / Then
        await counter.waitUntilIdle()
    }

    /// 驗證兩個呼叫端都等到最後一件工作結束才繼續
    ///
    /// - Throws: 等待被取消時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func waitUntilIdle_還有工作_等到最後一件結束() async throws {
        // Given
        let counter = PendingWorkCounter()
        let log = EventLog()
        counter.begin()
        counter.begin()
        let waiters = ["甲", "乙"].map { name in
            Task {
                await counter.waitUntilIdle()
                log.append(name)
            }
        }

        // When
        counter.end()
        // 給沒有等待的實作時間先返回，才看得出錯誤
        try await Task.sleep(for: .milliseconds(50))
        let eventsBeforeEnd = log.events
        counter.end()
        for waiter in waiters {
            await waiter.value
        }

        // Then
        #expect(eventsBeforeEnd == [])
        #expect(log.events.sorted() == ["乙", "甲"].sorted())
    }
}
