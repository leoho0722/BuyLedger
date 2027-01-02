//
//  LedgerLaunchCleanupTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// 帳本確認可用之後，刪除舊版 App 留下的檔案的單元測試，在暫存目錄使用真的檔案
@Suite(.timeLimit(.hangLimit))
struct LedgerLaunchCleanupTests {

    // spectra-scenario: persistence-failure-recovery / The first launch after the upgrade
    // spectra-scenario: persistence-failure-recovery / The second launch
    /// 驗證第一次確認只記錄，第二次才刪除清單上的每一項，其他檔案不變
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("第二次確認帳本可用時才刪除，其他檔案不變")
    func prepare_兩次都確認可用_第二次刪除清單上的檔案() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()

        // When
        try await launch(bench)
        let afterFirst = try bench.itemNames()
        try await launch(bench)
        let afterSecond = try bench.itemNames()

        // Then
        #expect(Set(afterFirst).isSuperset(of: legacyFiles + legacyDirectories))
        #expect(afterSecond == (otherFiles + otherDirectories + ["BuyLedger-launch.json"]).sorted())
        #expect(bench.log.events.isEmpty)
        try bench.remove()
    }

    /// 驗證刪除在送出可以使用之後才開始，不延後主內容
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("送出可以使用之後才開始刪除")
    func prepare_可以刪除_先送出可以使用() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        try bench.writeRecord(LaunchRecord(hasOpenedLedger: true, legacyFiles: .confirmedOnce))
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        let recordCounts = LockedValue<[Int]>([])
        let preparer = LedgerLaunchPreparer(
            procedure: bench.makeProcedure(),
            waitUntilReady: {},
            startCleanup: { _ in
                recordCounts.withValue { $0.append(emitter.object.records.count) }
            }
        )

        // When
        try await preparer.prepare(emitter: emitter.object)

        // Then
        #expect(recordCounts.value == [2])
        #expect(emitter.object.records.last == .dataAvailable(legacyData: .absent))
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The ledger cannot be used
    /// 驗證帳本不能使用時不刪除，也不算確認過
    ///
    /// - Parameter reasonName: 不能使用的原因
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("帳本不能使用時不刪除", arguments: ["DAMAGED", "NOT_UPGRADED", "UNREADABLE"])
    func prepare_帳本不能使用_不刪除(reasonName: String) async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        bench.ledger.object.setOpenResult(.failed(reasonName: reasonName))
        let names = try bench.itemNames()
        try bench.writeRecord(LaunchRecord(hasOpenedLedger: true, legacyFiles: .confirmedOnce))

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result?.prompt?.explanation == "\(reasonName)@false")
        #expect(Set(try bench.itemNames()).isSuperset(of: names))
        #expect(try bench.readRecord().legacyFiles == .confirmedOnce)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The ledger has no orders at first
    /// 驗證帳本一開始沒有訂單時標記保留，之後新增訂單也不刪除
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("一開始沒有訂單時，之後新增訂單也不刪除")
    func prepare_一開始沒有訂單_之後都不刪除() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        bench.ledger.object.setContents(.noOrders)
        try await launch(bench)
        bench.ledger.object.setContents(.complete)

        // When
        try await launch(bench, count: 3)

        // Then
        try expectLegacyFilesKept(in: bench)
        #expect(try bench.readRecord().legacyFiles == .kept)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The mark cannot be written
    /// 驗證沒有訂單而標記寫不進去時只能再試，寫得進去之後可以使用，之後都不刪除
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("標記寫不進去時先不開放使用，再試一次後可以使用")
    func prepare_標記寫不進去_再試一次後才可以使用() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        bench.ledger.object.setContents(.noOrders)
        bench.canWriteRecord.withValue { $0 = false }
        let firstLaunch = bench.launch()

        // When
        let blocked = await firstLaunch.prepare()
        let failedAgain = try await firstLaunch.resolve("retry")
        bench.canWriteRecord.withValue { $0 = true }
        let retried = try await firstLaunch.resolve("retry")
        bench.ledger.object.setContents(.complete)
        try await launch(bench, count: 3)

        // Then
        #expect(blocked?.prompt?.explanation == "RECORD_NOT_WRITTEN@false")
        #expect(blocked?.prompt?.options.map(\.code) == ["retry"])
        #expect(failedAgain.prompt?.hasFailedResolution == true)
        #expect(retried == .dataAvailable(legacyData: .absent))
        try expectLegacyFilesKept(in: bench)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / A photo file is missing
    /// 驗證照片不齊或讀取失敗時不刪除也不標記，之後確認過兩次才刪除
    ///
    /// - Parameter contents: 帳本的內容
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test(
        "照片不齊或讀取失敗時只是這次不刪除",
        arguments: [MockLaunchLedger.Contents.photosMissing, .unknown]
    )
    func prepare_照片不齊或讀取失敗_這次不刪除(contents: MockLaunchLedger.Contents) async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        bench.ledger.object.setContents(contents)

        // When
        try await launch(bench, count: 2)

        // Then
        try expectLegacyFilesKept(in: bench)
        #expect(try bench.readRecord().legacyFiles == .unconfirmed)

        // When
        bench.ledger.object.setContents(.complete)
        try await launch(bench, count: 2)

        // Then
        #expect(try LegacyStoreFiles(rootDirectory: bench.locations.rootDirectory).findItems() == [])
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The user moved the ledger aside
    /// 驗證使用者移開帳本之後，清除移開的紀錄時保留的標記仍在，之後都不刪除
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("移開帳本之後不刪除，標記不會跟著移開的紀錄清除")
    func resolve_移開帳本_之後都不刪除() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        bench.ledger.object.setOpenResult(.failed(reasonName: "DAMAGED"))
        let blocked = bench.launch()
        _ = await blocked.prepare()

        // When
        _ = try await blocked.resolve("moveAside")
        try await launch(bench, count: 2)

        // Then
        try expectLegacyFilesKept(in: bench)
        let record = try bench.readRecord()
        #expect(record.unfinishedMove == nil)
        #expect(record.legacyFiles == .kept)
        try bench.remove()
    }

    /// 驗證帳本不見時標記保留，之後帳本恢復也不刪除
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("帳本不見時標記保留")
    func prepare_帳本不見_標記保留() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        bench.ledger.object.setOpenResult(.missing)
        _ = await bench.launch().prepare()
        bench.ledger.object.setOpenResult(.usable)

        // When
        try await launch(bench, count: 3)

        // Then
        try expectLegacyFilesKept(in: bench)
        try bench.remove()
    }

    /// 驗證啟動紀錄讀不懂時不知道有沒有標記過，之後三次啟動都不刪除
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("紀錄讀不懂時，啟動三次都不刪除")
    func prepare_紀錄讀不懂_三次都不刪除() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        try Data("not json".utf8).write(to: bench.locations.recordFile)

        // When
        try await launch(bench, count: 3)

        // Then
        try expectLegacyFilesKept(in: bench)
        try bench.remove()
    }

    /// 驗證第一次的確認記不下來時不算，不會提早刪除
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("確認記不下來時照常使用，不提早刪除")
    func prepare_確認記不下來_不提早刪除() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        bench.canWriteRecord.withValue { $0 = false }

        // When
        try await launch(bench, count: 2)
        bench.canWriteRecord.withValue { $0 = true }
        try await launch(bench)

        // Then
        try expectLegacyFilesKept(in: bench)
        #expect(try bench.readRecord().legacyFiles == .confirmedOnce)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / One item cannot be deleted
    /// 驗證一項刪除失敗時記錄原因並繼續，App 照常使用，下次啟動再試一次
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("一項刪除失敗時繼續下一項，下次再試")
    func prepare_一項刪除失敗_繼續並在下次再試() async throws {
        // Given
        let bench = try makeBenchWithLegacyFiles()
        bench.undeletableNames.withValue { $0 = ["MigrationBackups"] }
        try await launch(bench)

        // When
        let result = try await launch(bench)
        let remaining = try bench.itemNames()
        bench.undeletableNames.withValue { $0 = [] }
        try await launch(bench)

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(
            Set(remaining) == Set(
                otherFiles + otherDirectories + ["BuyLedger-launch.json", "MigrationBackups"]
            )
        )
        #expect(bench.log.events == ["沒有刪除舊版留下的檔案：NSCocoaErrorDomain 513"])
        #expect(!(try bench.itemNames().contains("MigrationBackups")))
        try bench.remove()
    }

    /// 驗證沒有舊檔案時不檢查內容，也不寫下確認
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("沒有舊檔案時不檢查帳本的內容")
    func prepare_沒有舊檔案_不檢查內容() async throws {
        // Given
        let bench = try LaunchTestBench()

        // When
        try await launch(bench)

        // Then
        #expect(!bench.ledger.object.calls.contains("checkContents"))
        #expect(try bench.readRecord().legacyFiles == .unconfirmed)
        try bench.remove()
    }
}

// MARK: - Computed Properties

private extension LedgerLaunchCleanupTests {

    /// 清單上的檔案
    var legacyFiles: [String] {
        [
            "BuyLedger.store", "BuyLedger.store-wal", "BuyLedger.store-shm",
            "default.store", "default.store-wal", "default.store-shm",
            "BuyLedger-migration-state.json", "BuyLedger-migration-sequence.json",
            "BuyLedger-migration-state-unreadable-20261224T093015123Z.json",
        ]
    }

    /// 清單上的目錄
    var legacyDirectories: [String] {
        [
            ".BuyLedger_SUPPORT", ".default_SUPPORT", "Recovered-1", "MigrationBackups",
            "BuyLedger-shared-retired-20261224T093015123Z",
        ]
    }

    /// 不在清單上，名稱相近的檔案
    var otherFiles: [String] {
        ["BuyLedger.store.bak"]
    }

    /// 不在清單上，名稱相近或由其他元件建立的目錄
    var otherDirectories: [String] {
        ["BuyLedger-shared", "Recovered-x", "com.google.firebase"]
    }
}

// MARK: - Private Method

private extension LedgerLaunchCleanupTests {

    /// 建立有完好的帳本、舊檔案與其他檔案的環境
    ///
    /// - Returns: 還沒啟動過的環境
    /// - Throws: 建立檔案失敗時丟出錯誤
    func makeBenchWithLegacyFiles() throws -> LaunchTestBench {
        let bench = try LaunchTestBench()
        try (legacyFiles + otherFiles).forEach { try bench.addFile($0) }
        try (legacyDirectories + otherDirectories).forEach { try bench.addDirectory($0) }
        return bench
    }

    /// 啟動指定的次數，每次都等到帳本可以使用而且清理結束
    ///
    /// - Parameters:
    ///   - bench: 測試環境
    ///   - count: 啟動的次數
    /// - Returns: 最後一次的結果
    /// - Throws: 被取消時丟出錯誤
    @discardableResult
    func launch(
        _ bench: LaunchTestBench,
        count: Int = 1
    ) async throws -> RecordingLaunchReadinessEmitter.Record? {
        var result: RecordingLaunchReadinessEmitter.Record?
        for _ in 0..<count {
            let launch = bench.launch()
            try await launch.preparer.object.prepare(emitter: launch.emitter.object)
            result = launch.emitter.object.records.last
        }
        return result
    }

    /// 確認舊檔案都還在
    ///
    /// - Parameter bench: 測試環境
    /// - Throws: 列不出目錄的內容時丟出錯誤
    func expectLegacyFilesKept(in bench: LaunchTestBench) throws {
        let items = try LegacyStoreFiles(rootDirectory: bench.locations.rootDirectory).findItems()
        #expect(
            items.map(\.lastPathComponent) == (legacyFiles + legacyDirectories).sorted()
        )
    }
}
