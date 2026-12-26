//
//  LedgerChangeClientTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import ComposableArchitecture
import KotlinRuntime
import Synchronization
import Testing

@testable import BuyLedger

/// 帳本變更通知依賴的單元測試
///
/// - Note: 通知沒有送出時串流不會結束，以時間上限讓測試失敗
@Suite(.timeLimit(.minutes(1)))
struct LedgerChangeClientTests {

    // spectra-scenario: shared-ledger-database / A write that changes the ledger
    /// 驗證寫入一筆之後收到較大的序號，而且寫回在序號前進之前就排入
    ///
    /// - Throws: 建立資料庫或寫入失敗時丟出錯誤
    @Test("寫入一筆之後收到較大的序號，收到時寫回已經排入")
    func changes_寫入一筆_收到較大序號時寫回已排入() async throws {
        try await SharedLedgerTestSupport.withLedger(requiresWriteBack: true) { environment in
            // Given
            let client = withDependencies {
                $0.sharedEnvironment = environment
            } operation: {
                LedgerChangeClient.liveValue
            }
            let writeBack = SequenceWriteBack(currentSequence: client.currentSequence)
            #expect(environment.object.ledgerWriter().attachWriteBack(writeBack: writeBack))
            let service = SharedCampaignAdapter(environment: environment).service
            var sequences = client.changes().makeAsyncIterator()
            let firstSequence = await sequences.next()
            let initialSequence = try #require(firstSequence)

            // When
            async let write: Void = service.saveCampaign(.fixture(id: "C1", name: "四月團"))
            let nextSequence = await sequences.next()
            let recordsWhenNotified = writeBack.records
            try await write
            let changedSequence = try #require(nextSequence)

            // Then
            #expect(changedSequence > initialSequence)
            #expect(recordsWhenNotified.map(\.operation) == ["saveCampaign"])
            #expect(recordsWhenNotified.map(\.sequenceAtFinish) == [initialSequence])
            #expect(client.currentSequence() == changedSequence)
        }
    }
}

// MARK: - Nested Types

private extension LedgerChangeClientTests {

    /// 排入寫回時看到的內容
    struct Record: Sendable {

        /// 寫入的操作名稱，沒有寫入時為 `nil`
        let operation: String?

        /// 寫回排入時的變更序號
        let sequenceAtFinish: Int64
    }

    /// 記下排入寫回時的變更序號的寫回掛勾
    final class SequenceWriteBack: KotlinBase, SharedData.LegacyWriteBack {

        /// 讀取目前的變更序號
        private let currentSequence: LedgerChangeClient.CurrentSequence

        /// 由鎖保護的紀錄
        private let storage = Mutex<[Record]>([])

        /// 依結束順序排列的紀錄
        var records: [Record] {
            storage.withLock { $0 }
        }

        /// 指定讀取變更序號的方式
        ///
        /// - Parameter currentSequence: 讀取目前的變更序號
        init(currentSequence: @escaping LedgerChangeClient.CurrentSequence) {
            self.currentSequence = currentSequence
            super.init()
        }

        /// 取得寫入的序號；這個測試只有一筆寫入
        ///
        /// - Returns: 固定為 1
        func beginWrite() -> Int64 {
            1
        }

        /// 記下寫回排入時看到的變更序號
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
            let record = Record(operation: operation?.name, sequenceAtFinish: currentSequence())
            storage.withLock { $0.append(record) }
        }
    }
}
