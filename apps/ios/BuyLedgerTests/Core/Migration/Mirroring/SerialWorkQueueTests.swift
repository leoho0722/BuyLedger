//
//  SerialWorkQueueTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `SerialWorkQueue` 的單元測試
struct SerialWorkQueueTests {

    /// 驗證前一件還沒做完時，後面的不會開始
    @Test(.timeLimit(.hangLimit))
    func append_前一件還沒做完_依加入的順序執行() async {
        // Given
        let queue = SerialWorkQueue(priority: .userInitiated)
        let log = EventLog()
        let firstStarted = Signal()
        let firstMayFinish = Signal()

        // When
        queue.append {
            log.append("第一件開始")
            firstStarted.send()
            await firstMayFinish.wait()
            log.append("第一件結束")
        }
        for index in 2...20 {
            queue.append { log.append("\(index)") }
        }
        await firstStarted.wait()
        let eventsBeforeFinish = log.events
        firstMayFinish.send()
        await queue.waitUntilIdle()

        // Then
        #expect(eventsBeforeFinish == ["第一件開始"])
        #expect(log.events == ["第一件開始", "第一件結束"] + (2...20).map(String.init))
    }

    /// 驗證暫停時加入的工作留在佇列，恢復後才依序執行
    @Test
    func suspend_之後加入的工作_恢復後才執行() async {
        // Given
        let queue = SerialWorkQueue(priority: .userInitiated)
        let log = EventLog()
        queue.suspend()

        // When
        queue.append { log.append("1") }
        queue.append { log.append("2") }
        await queue.waitUntilIdle()
        let eventsWhileSuspended = log.events
        queue.resume()
        await queue.waitUntilIdle()

        // Then
        #expect(eventsWhileSuspended == [])
        #expect(log.events == ["1", "2"])
    }

    /// 驗證丟棄時只丟還沒開始的，執行中的一件會做完
    @Test(.timeLimit(.hangLimit))
    func removeAll_有執行中的工作_只丟棄還沒開始的() async {
        // Given
        let queue = SerialWorkQueue(priority: .userInitiated)
        let log = EventLog()
        let started = Signal()
        let mayFinish = Signal()
        queue.append {
            started.send()
            await mayFinish.wait()
            log.append("執行中")
        }
        queue.append { log.append("還沒開始") }
        queue.append { log.append("還沒開始") }
        await started.wait()

        // When
        let removedCount = queue.removeAll()
        mayFinish.send()
        await queue.waitUntilIdle()

        // Then
        #expect(removedCount == 2)
        #expect(log.events == ["執行中"])
    }

    /// 驗證加入的人被取消時，工作不會收到取消
    @Test(.timeLimit(.hangLimit))
    func append_加入的人已取消_工作照樣執行() async {
        // Given
        let queue = SerialWorkQueue(priority: .userInitiated)
        let log = EventLog()
        let isCancelled = Signal()
        let caller = Task {
            await isCancelled.wait()
            queue.append { log.append("取消：\(Task.isCancelled)") }
        }

        // When
        caller.cancel()
        isCancelled.send()
        await caller.value
        await queue.waitUntilIdle()

        // Then
        #expect(log.events == ["取消：false"])
    }
}
