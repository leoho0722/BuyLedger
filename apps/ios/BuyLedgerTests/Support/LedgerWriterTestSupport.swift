//
//  LedgerWriterTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Testing

@testable import BuyLedger

// MARK: - Internal Method

extension KotlinReference where Object == SharedData.LedgerWriter {

    /// 和寫入器執行一筆寫入時一樣，在排他區段內執行；呼叫端被取消時照樣做完
    ///
    /// - Parameter work: 要執行的工作
    func performExclusively(_ work: @escaping @Sendable () async -> Void) async {
        let exclusiveWork = KotlinReference<LedgerExclusiveWork>(LedgerExclusiveWork(work))
        await Task {
            do {
                try await object.runExclusive(work: exclusiveWork.object)
            } catch {
                Issue.record("排他區段沒有正常結束：\(String(describing: error))")
            }
        }
        .value
    }

    /// 代替寫入器的掛勾，經過協調者寫入一筆，不改變任何資料庫
    ///
    /// - Parameters:
    ///   - coordinator: 記住序號的協調者
    ///   - outcome: 在第二個資料庫重做的結果
    func recordWrite(
        through coordinator: LedgerWriteCoordinator,
        replaying outcome: MirroredWriteOutcome
    ) async {
        await performExclusively {
            let sequence = coordinator.beginWrite()
            coordinator.finishWrite(sequence) { outcome }
        }
    }
}
