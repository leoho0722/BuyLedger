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

    /// 驗證只改自己那一個序號
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordSecondaryApplied_已有序號_只更新自己的序號() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = #"{"writeIntentSequence": 7, "secondaryAppliedSequence": 3}"#
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordSecondaryApplied(6)

        // Then
        #expect(store.sequences == MigrationSequences(writeIntent: 7, secondaryApplied: 6))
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
                    try store.recordSecondaryApplied(sequence)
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
