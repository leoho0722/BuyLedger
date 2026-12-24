//
//  MigrationStateStoreSequenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStateStore` 序號檔與並行更新的單元測試
struct MigrationStateStoreSequenceTests {

    /// 驗證序號檔不存在時沒有序號
    ///
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test
    func sequences_沒有序號檔_回傳nil() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        #expect(store.sequences == nil)
    }

    /// 驗證序號檔讀不懂時沒有序號
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func sequences_序號檔讀不懂_回傳nil() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data("not json".utf8).write(
            to: MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        )

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        #expect(store.sequences == nil)
    }

    /// 驗證第一次記序號時另一個序號是 0，重新建立的儲存讀得回來
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordWriteIntent_沒有序號檔_另一個序號為0() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordWriteIntent(5)

        // Then
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(reloaded.sequences == MigrationSequences(writeIntent: 5, secondaryApplied: 0))
    }

    /// 驗證記下處理結果時，只有收到的序號與不符會改變
    ///
    /// - Parameters:
    ///   - applied: 傳入的已套用序號
    ///   - mismatch: 傳入的未解決不符
    ///   - expected: 預期的序號檔內容
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test(
        arguments: [
            (6, nil, MigrationSequences(writeIntent: 7, secondaryApplied: 6)),
            (nil, nil, MigrationSequences(writeIntent: 7, secondaryApplied: 3)),
            (
                7,
                Int64(5),
                MigrationSequences(writeIntent: 7, secondaryApplied: 7, unresolvedMismatch: 5)
            ),
        ] as [(Int64?, Int64?, MigrationSequences)]
    )
    func recordSecondaryResult_已有序號與不符_只更新收到的內容(
        applied: Int64?,
        mismatch: Int64?,
        expected: MigrationSequences
    ) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"writeIntentSequence": 7, "secondaryAppliedSequence": 3,
            "unresolvedMismatchSequence": 2}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordSecondaryResult(applied: applied, unresolvedMismatch: mismatch)

        // Then
        #expect(store.sequences == expected)
        #expect(MigrationStateStoreTestSupport.makeStore(in: directory).sequences == expected)
    }

    /// 驗證沒有序號檔時計入啟動次數，寫出的兩個序號仍然不相等，下次啟動才看得出兩邊可能不同
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordUnfinishedLaunch_沒有序號檔_兩個序號不相等() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordUnfinishedLaunch()
        try store.recordUnfinishedLaunch()

        // Then
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(
            reloaded.sequences
                == MigrationSequences(
                    writeIntent: 1,
                    secondaryApplied: 0,
                    unfinishedLaunchCount: 2
                )
        )
    }

    /// 驗證準備做完後次數歸零，序號不變
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func clearUnfinishedLaunches_有次數_歸零且序號不變() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"writeIntentSequence": 7, "secondaryAppliedSequence": 7, "unfinishedLaunchCount": 4}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.clearUnfinishedLaunches()

        // Then
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(reloaded.sequences == MigrationSequences(writeIntent: 7, secondaryApplied: 7))
    }

    /// 驗證記下重建時要保留共用資料庫之後讀得回來，取消後序號檔不再有這個欄位
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordKeepsLedgerOnRebuild_記下後取消_欄位隨之出現與移除() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        let content = #"{"writeIntentSequence": 7, "secondaryAppliedSequence": 7}"#
        try Data(content.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordKeepsLedgerOnRebuild(true)
        let keptObject = try MigrationStateStoreTestSupport.readObject(at: fileURL)
        let keptSequences = MigrationStateStoreTestSupport.makeStore(in: directory).sequences
        try store.recordKeepsLedgerOnRebuild(false)

        // Then
        let object = try MigrationStateStoreTestSupport.readObject(at: fileURL)
        #expect(keptObject["keepsLedgerOnRebuild"] as? Bool == true)
        #expect(
            keptSequences
                == MigrationSequences(
                    writeIntent: 7,
                    secondaryApplied: 7,
                    keepsLedgerOnRebuild: true
                )
        )
        #expect(object["keepsLedgerOnRebuild"] == nil)
    }

    /// 驗證改寫序號檔時保留不認得的欄位
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordWriteIntent_含不認得的欄位_原樣保留() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        let content = """
            {"writeIntentSequence": 7, "secondaryAppliedSequence": 3, "future": "value"}
            """
        try Data(content.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordWriteIntent(8)

        // Then
        let object = try MigrationStateStoreTestSupport.readObject(at: fileURL)
        #expect(object["future"] as? String == "value")
    }

    /// 驗證序號檔寫入失敗時記憶體的序號不變
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordWriteIntent_寫檔失敗_序號保持原值() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = #"{"writeIntentSequence": 7, "secondaryAppliedSequence": 3}"#
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingWriter(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.recordWriteIntent(8)
        }

        // Then
        guard case .writeFailed? = error else {
            Issue.record("預期寫檔失敗，實際是 \(String(describing: error))")
            return
        }

        #expect(store.sequences == MigrationSequences(writeIntent: 7, secondaryApplied: 3))
    }

    // spectra-scenario: legacy-store-import / Concurrent updates
    /// 驗證兩個 Task 同時更新序號與主要來源時，雙方的更新都沒有遺失
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordSwitch_與序號並行更新_兩邊都不遺失() async throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        _ = try store.establish(from: .missing)

        // When
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                for sequence in Int64(1)...100 {
                    try store.recordWriteIntent(sequence)
                    try store.recordSwitch(at: EpochMilliseconds(sequence))
                }
            }
            group.addTask {
                for sequence in Int64(1)...100 {
                    try store.recordSecondaryResult(applied: sequence, unresolvedMismatch: nil)
                    try store.recordSwitch(at: EpochMilliseconds(sequence))
                }
            }
            try await group.waitForAll()
        }

        // Then
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        let expectedState = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(100)
        )
        #expect(reloaded.access == .established(expectedState))
        #expect(reloaded.sequences == MigrationSequences(writeIntent: 100, secondaryApplied: 100))
    }
}
