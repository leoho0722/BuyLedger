//
//  LaunchRecordStoreTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LaunchRecordStore` 的單元測試，在暫存目錄讀寫真的檔案
struct LaunchRecordStoreTests {

    // MARK: - Properties

    /// 每一項都有內容的紀錄
    private let fullRecord = LaunchRecord(
        unfinishedMove: LaunchRecord.UnfinishedMove(
            directoryName: "20270102T000000000Z",
            reasonName: "DAMAGED"
        ),
        interruptionCount: 2,
        hasOpenedLedger: true,
        hasConfirmedEmptyLedger: true,
        legacyFiles: .kept
    )

    /// 驗證沒有檔案時是空的紀錄，只讀取時不建立檔案
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("沒有檔案時是空的紀錄，不建立檔案")
    func record_沒有檔案_空的紀錄() throws {
        // Given
        let bench = try LaunchTestBench()
        let store = makeStore(bench)

        // When
        let record = store.record

        // Then
        #expect(record == LaunchRecord())
        #expect(try bench.itemNames().isEmpty)
        try bench.remove()
    }

    /// 驗證修改一項時其他項目不變，重新讀取後內容相同
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("修改一項時保留其他項目")
    func update_修改一項_其他項目不變() throws {
        // Given
        let bench = try LaunchTestBench()
        try bench.writeRecord(fullRecord)
        let store = makeStore(bench)
        var expected = fullRecord
        expected.interruptionCount = 0

        // When
        let isStored = store.update { $0.interruptionCount = 0 }

        // Then
        #expect(isStored)
        #expect(store.record == expected)
        #expect(makeStore(bench).record == expected)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The launch record cannot be read
    /// 驗證讀不懂時換成新的紀錄：當成開啟過帳本，舊版的檔案都保留，次數重新計算
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("讀不懂時寫一份新的紀錄")
    func record_讀不懂_當成開啟過並保留舊檔案() throws {
        // Given
        let bench = try LaunchTestBench()
        try Data("{".utf8).write(to: bench.locations.recordFile)

        // When
        let record = makeStore(bench).record

        // Then
        #expect(record == LaunchRecord(hasOpenedLedger: true, legacyFiles: .kept))
        #expect(try bench.readRecord() == record)
        try bench.remove()
    }

    /// 驗證寫不進去時回報沒有存下，記憶體與檔案都維持原本的內容
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("寫不進去時內容不變")
    func update_寫不進去_內容不變() throws {
        // Given
        let bench = try LaunchTestBench()
        try bench.writeRecord(fullRecord)
        let store = LaunchRecordStore(
            fileURL: bench.locations.recordFile,
            writeFile: { _, _ in throw CocoaError(.fileWriteOutOfSpace) },
            logWarning: { bench.log.append($0) }
        )

        // When
        let isStored = store.update { $0.unfinishedMove = nil }

        // Then
        #expect(!isStored)
        #expect(store.record == fullRecord)
        #expect(try bench.readRecord() == fullRecord)
        #expect(bench.log.events == ["沒有寫入啟動紀錄：NSCocoaErrorDomain 640"])
        try bench.remove()
    }

    /// 驗證不確定有沒有存下時不算成功，移開仍當成存在，再修改一次同樣的內容會重新寫入
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("不確定有沒有存下時，取消的移開仍當成存在")
    func update_沒有確實存下_移開仍存在而且可以再寫一次() throws {
        // Given
        let bench = try LaunchTestBench()
        try bench.writeRecord(fullRecord)
        let canSynchronize = LockedValue(false)
        let store = LaunchRecordStore(
            fileURL: bench.locations.recordFile,
            synchronize: { _ in
                guard canSynchronize.value else {
                    throw POSIXError(.EIO)
                }
            },
            logWarning: { bench.log.append($0) }
        )

        // When
        let isStoredFirst = store.update { $0.unfinishedMove = nil }
        let moveAfterFailure = store.record.unfinishedMove
        canSynchronize.setValue(true)
        let isStoredSecond = store.update { $0.unfinishedMove = nil }

        // Then
        #expect(!isStoredFirst)
        #expect(moveAfterFailure == fullRecord.unfinishedMove)
        #expect(isStoredSecond)
        #expect(store.record.unfinishedMove == nil)
        #expect(bench.log.events == ["不確定啟動紀錄已經存下：NSPOSIXErrorDomain 5"])
        try bench.remove()
    }

    /// 驗證內容相同時不寫檔，但上一次不確定有沒有存下時仍會再寫
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("內容相同時不寫檔，除非上一次不確定有沒有存下")
    func update_內容相同_只在不確定時重寫() throws {
        // Given
        let bench = try LaunchTestBench()
        let writes = EventLog()
        let canSynchronize = LockedValue(false)
        let store = LaunchRecordStore(
            fileURL: bench.locations.recordFile,
            writeFile: { data, url in
                writes.append("寫入")
                try data.write(to: url)
            },
            synchronize: { _ in
                guard canSynchronize.value else {
                    throw POSIXError(.EIO)
                }
            },
            logWarning: { _ in }
        )

        // When
        let results = [
            store.update { $0.legacyFiles = .kept },
            store.update { _ in canSynchronize.setValue(true) },
            store.update { $0.legacyFiles = .kept },
        ]

        // Then
        #expect(results == [false, true, true])
        #expect(writes.events.count == 2)
        try bench.remove()
    }
}

// MARK: - Private Method

private extension LaunchRecordStoreTests {

    /// 以正式的寫入方式讀寫暫存目錄的紀錄
    ///
    /// - Parameter bench: 暫存目錄
    /// - Returns: 還沒讀檔的紀錄
    func makeStore(_ bench: LaunchTestBench) -> LaunchRecordStore {
        LaunchRecordStore(fileURL: bench.locations.recordFile)
    }
}
