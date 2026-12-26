//
//  WriteBackRecorder.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import KotlinRuntime
import Synchronization

@testable import BuyLedger

/// 只記下收到哪些寫入的寫回掛勾，序號從 1 開始
final class WriteBackRecorder: KotlinBase, SharedData.LegacyWriteBack {

    // MARK: - Properties

    /// 由鎖保護的紀錄
    private let storage = Mutex(State())

    // MARK: - Internal Method

    /// 取得下一筆寫入的序號
    ///
    /// - Returns: 這一筆寫入的序號
    func beginWrite() -> Int64 {
        storage.withLock { state in
            state.lastSequence += 1
            return state.lastSequence
        }
    }

    /// 記下一筆寫入的結果
    ///
    /// - Parameters:
    ///   - sequence: 寫入的序號
    ///   - operation: 要重做的寫入，沒有寫入時為 `nil`
    ///   - resultCode: 寫入的結果
    func finishWrite(
        sequence: Int64,
        operation: (any SharedData.WriteBackOperation)?,
        resultCode: SharedData.WriteResultCode
    ) {
        let entry = Entry(
            sequence: sequence,
            operation: operation.map { KotlinReference($0) },
            resultCode: KotlinReference(resultCode)
        )
        storage.withLock { $0.entries.append(entry) }
    }
}

// MARK: - Nested Types

extension WriteBackRecorder {

    /// 一筆寫入的紀錄
    struct Entry: Sendable {

        /// 寫入的序號
        let sequence: Int64

        /// 要重做的寫入，沒有寫入時為 `nil`
        let operation: KotlinReference<any SharedData.WriteBackOperation>?

        /// 寫入的結果
        let resultCode: KotlinReference<SharedData.WriteResultCode>
    }

    /// 由鎖保護的紀錄
    private struct State: Sendable {

        /// 最後一筆寫入的序號
        var lastSequence: Int64 = 0

        /// 已經結束的寫入
        var entries: [Entry] = []
    }
}

// MARK: - Computed Properties

extension WriteBackRecorder {

    /// 已經結束的寫入，依結束的順序
    var entries: [Entry] {
        storage.withLock { $0.entries }
    }

    /// 真的寫入的操作，依提交的順序
    var operations: [KotlinReference<any SharedData.WriteBackOperation>] {
        entries.compactMap(\.operation)
    }
}
