//
//  SharedWriteRunnerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `SharedWriteRunner` 的單元測試
struct SharedWriteRunnerTests {

    /// 驗證呼叫端已經取消時操作照樣做完，並收到真正的結果
    ///
    /// - Throws: 操作失敗時丟出錯誤
    @Test
    func run_呼叫端已取消_照樣做完並交回結果() async throws {
        // Given
        let runner = SharedWriteRunner(
            pendingWrites: PendingWorkCounter(),
            onUnreadableResult: {}
        )

        // When
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await runner.run { () async throws(SharedLedgerError) in
                Task.isCancelled
            }
        }
        let isCancelledInside = try await task.value

        // Then
        #expect(!isCancelledInside)
    }

    /// 驗證已經寫入而讀不懂結果時，返回之前先執行一次確認；確定沒有寫入時不執行，失敗之後都不算還在進行
    ///
    /// - Parameter failure: 操作丟出的錯誤
    @Test(
        .timeLimit(.minutes(1)),
        arguments: [
            SharedLedgerError.committedWithUnreadableResult(diagnosticCode: "unreadable"),
            .interrupted,
            .failed(diagnosticCode: "saveFailed"),
        ]
    )
    func run_操作失敗_只有結果不明時先確認再返回(failure: SharedLedgerError) async {
        // Given
        let log = EventLog()
        let runner = SharedWriteRunner(
            pendingWrites: PendingWorkCounter(),
            onUnreadableResult: { log.append("確認") }
        )

        // When
        let error = await #expect(throws: SharedLedgerError.self) {
            try await runner.run { () async throws(SharedLedgerError) in throw failure }
        }
        log.append("返回")

        // Then
        #expect(error == failure)
        #expect(log.events == (failure.isOutcomeUnknown ? ["確認", "返回"] : ["返回"]))
        await runner.pendingWrites.waitUntilIdle()
    }

    /// 驗證基底在寫入前又改變時重讀再寫一次，成功就交回結果
    ///
    /// - Throws: 寫入失敗時丟出錯誤
    @Test
    func writeWithLatestBase_第一次基底不同_再寫一次() async throws {
        // Given
        let runner = SharedWriteRunner(
            pendingWrites: PendingWorkCounter(),
            onUnreadableResult: {}
        )
        var attempts = 0

        // When
        let value = try await runner.writeWithLatestBase {
            () async throws(SharedLedgerError) -> Int? in
            attempts += 1
            return attempts == 1 ? nil : attempts
        }

        // Then
        #expect(value == 2)
        #expect(attempts == 2)
    }

    /// 驗證第二次寫入時基底仍然不同就回報沒有寫入，不再重試
    @Test
    func writeWithLatestBase_兩次基底都不同_回報內容已經改過() async {
        // Given
        let runner = SharedWriteRunner(
            pendingWrites: PendingWorkCounter(),
            onUnreadableResult: {}
        )
        var attempts = 0

        // When
        let error = await #expect(throws: SharedLedgerError.self) {
            try await runner.writeWithLatestBase {
                () async throws(SharedLedgerError) -> Int? in
                attempts += 1
                return nil
            }
        }

        // Then
        #expect(error == .outdatedContent)
        #expect(attempts == 2)
    }
}
