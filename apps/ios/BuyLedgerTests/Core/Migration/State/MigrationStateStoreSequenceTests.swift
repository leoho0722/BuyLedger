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

    /// 驗證清除次數之後只剩預設值時刪除序號檔，兩者的意思相同
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func clearUnfinishedLaunches_只剩預設值_刪除序號檔() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        try store.recordUnfinishedLaunch()
        let hasFileWhileCounted = FileManager.default.fileExists(atPath: fileURL.path)

        // When
        try store.clearUnfinishedLaunches()

        // Then
        #expect(hasFileWhileCounted)
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
        #expect(store.sequences == nil)
    }

    /// 驗證刪除寫回的序號時，沒有其他內容就刪除檔案，否則只留下其他內容
    ///
    /// - Parameters:
    ///   - unfinishedLaunchCount: 沒有做完準備的啟動次數
    ///   - expected: 之後的序號檔內容，沒有檔案時為 `nil`
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test(
        arguments: [
            (0, nil),
            (2, MigrationSequences(unfinishedLaunchCount: 2)),
        ] as [(Int, MigrationSequences?)]
    )
    func removeWriteBackRecord_有寫回的序號_只保留其他內容(
        unfinishedLaunchCount: Int,
        expected: MigrationSequences?
    ) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try MigrationStateStoreTestSupport.writeSequences(
            MigrationSequences(
                writeIntent: 7,
                secondaryApplied: 6,
                unresolvedMismatch: 5,
                unfinishedLaunchCount: unfinishedLaunchCount
            ),
            in: directory
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        let hasRecord = store.sequences?.hasWriteBackRecord

        // When
        try store.removeWriteBackRecord()

        // Then
        #expect(hasRecord == true)
        #expect(store.sequences == expected)
        #expect(MigrationStateStoreTestSupport.makeStore(in: directory).sequences == expected)
        #expect(
            FileManager.default.fileExists(
                atPath: MigrationStateStoreTestSupport.sequenceFileURL(in: directory).path
            ) == (expected != nil)
        )
    }

    /// 驗證序號檔刪不掉時丟出錯誤，記憶體的序號不變，之後還能再刪一次
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func removeWriteBackRecord_刪檔失敗_序號保持原值() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let sequences = MigrationSequences(writeIntent: 7, secondaryApplied: 7)
        try MigrationStateStoreTestSupport.writeSequences(sequences, in: directory)
        let store = MigrationStateStore(
            directory: directory,
            writerBuild: "200",
            removeFile: { _ in
                throw MigrationStateStoreTestSupport.WriteFailure()
            }
        )

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.removeWriteBackRecord()
        }

        // Then
        guard case .writeFailed? = error else {
            Issue.record("預期刪檔失敗，實際是 \(String(describing: error))")
            return
        }

        #expect(store.sequences == sequences)
        #expect(MigrationStateStoreTestSupport.makeStore(in: directory).sequences == sequences)
    }

    /// 驗證改寫序號檔時保留不認得的欄位
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordUnfinishedLaunch_含不認得的欄位_原樣保留() throws {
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
        try store.recordUnfinishedLaunch()

        // Then
        let object = try MigrationStateStoreTestSupport.readObject(at: fileURL)
        #expect(object["future"] as? String == "value")
        #expect(object["writeIntentSequence"] as? Int == 7)
        #expect(object["secondaryAppliedSequence"] as? Int == 3)
    }

    /// 驗證序號檔寫入失敗時記憶體的內容不變
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordUnfinishedLaunch_寫檔失敗_內容保持原值() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let sequences = MigrationSequences(writeIntent: 7, secondaryApplied: 3)
        try MigrationStateStoreTestSupport.writeSequences(sequences, in: directory)
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingWriter(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.recordUnfinishedLaunch()
        }

        // Then
        guard case .writeFailed? = error else {
            Issue.record("預期寫檔失敗，實際是 \(String(describing: error))")
            return
        }

        #expect(store.sequences == sequences)
    }

    // spectra-scenario: legacy-store-import / Concurrent updates
    /// 驗證兩個 Task 同時更新序號檔與狀態檔時，雙方的更新都沒有遺失
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordImportStart_與序號檔並行更新_兩邊都不遺失() async throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        try store.establish(from: .missing)

        // When
        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 1...2 {
                group.addTask {
                    for _ in 1...100 {
                        try store.recordUnfinishedLaunch()
                        try store.recordImportStart()
                    }
                }
            }
            try await group.waitForAll()
        }

        // Then
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        let expectedState = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: false,
            unfinishedImportCount: 200
        )
        #expect(reloaded.access == .established(expectedState))
        #expect(reloaded.sequences == MigrationSequences(unfinishedLaunchCount: 200))
    }
}
