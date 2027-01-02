//
//  LedgerLaunchInterruptionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// 連續在開啟帳本途中結束的單元測試
@Suite(.timeLimit(.hangLimit))
struct LedgerLaunchInterruptionTests {

    // spectra-scenario: persistence-failure-recovery / Three interrupted launches
    /// 驗證連續三次停在開啟或清理照片的途中之後，下次啟動不開啟帳本，先提供再試一次
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("連續三次在途中結束後不再自動開啟")
    func prepare_連續三次在途中結束_不再自動開啟() async throws {
        // Given
        let bench = try LaunchTestBench()
        for call in ["openAndCheck", "cleanUpPhotos", "openAndCheck"] {
            await bench.launchStopping(at: call).run()
        }

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result?.prompt?.explanation == "OPENING_INTERRUPTED@false")
        #expect(result?.prompt?.options.map(\.code) == ["retry", "moveAside"])
        #expect(bench.ledger.object.calls.isEmpty)
        #expect(try bench.readRecord().interruptionCount == 3)
        try bench.remove()
    }

    /// 驗證中斷三次後再試一次成功時歸零，下次啟動照常開啟
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("中斷三次後再試一次成功，下次照常開啟")
    func resolve_中斷三次後再試一次成功_下次照常開啟() async throws {
        // Given
        let bench = try LaunchTestBench()
        try bench.writeRecord(LaunchRecord(interruptionCount: 3))
        let launch = bench.launch()
        _ = await launch.prepare()

        // When
        let retried = try await launch.resolve("retry")
        let relaunched = await bench.launch().prepare()

        // Then
        #expect(retried == .dataAvailable(legacyData: .absent))
        #expect(relaunched == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.moveTargets.isEmpty)
        #expect(try bench.readRecord().interruptionCount == 0)
        try bench.remove()
    }

    /// 驗證再試一次的途中又結束時，下次啟動仍然不自動開啟
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("再試一次的途中又結束時，下次仍不開啟")
    func resolve_再試一次的途中又結束_下次仍不開啟() async throws {
        // Given
        let bench = try LaunchTestBench()
        try bench.writeRecord(LaunchRecord(interruptionCount: 3))
        let stopped = bench.launchStopping(at: "openAndCheck")
        let blocked = await stopped.launch.prepare()

        // When
        let retry = Task { try await stopped.launch.resolve("retry") }
        await stopped.hasReached.wait()
        let count = try bench.readRecord().interruptionCount
        retry.cancel()
        _ = await retry.result
        let relaunched = await bench.launch().prepare()

        // Then
        #expect(count == 4)
        #expect(relaunched == blocked)
        try bench.remove()
    }

    /// 驗證開啟與清理照片的當下次數已經寫入而且還沒歸零，不能使用時也歸零
    ///
    /// - Parameter isUsable: 帳本是否可以使用
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("有結果之後才歸零", arguments: [true, false])
    func prepare_開啟帳本_有結果之後才歸零(isUsable: Bool) async throws {
        // Given
        let counts = LockedValue<[Int]>([])
        let recordFile = LockedValue<URL?>(nil)
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(
                openResult: isUsable ? .usable : .failed(reasonName: "DAMAGED")
            ) { _ in
                guard let url = recordFile.value else {
                    return
                }
                let data = try Data(contentsOf: url)
                let record = try JSONDecoder().decode(LaunchRecord.self, from: data)
                counts.withValue { $0.append(record.interruptionCount) }
            }
        )
        recordFile.setValue(bench.locations.recordFile)
        try bench.writeRecord(LaunchRecord(interruptionCount: 2))

        // When
        _ = await bench.launch().prepare()

        // Then
        #expect(counts.value == (isUsable ? [3, 3] : [3]))
        #expect(try bench.readRecord().interruptionCount == 0)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / No ledger exists
    /// 驗證沒有資料庫檔案時不受次數限制也不計次，依帳本不在的規則處理
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("沒有資料庫檔案時不計次也不擋")
    func prepare_沒有資料庫檔案_不計次也不擋() async throws {
        // Given
        let bench = try LaunchTestBench(ledger: MockLaunchLedger(openResult: .missing))
        try bench.writeRecord(LaunchRecord(interruptionCount: 3))

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.calls == ["openAndCheck", "create"])
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The count cannot be written
    /// 驗證紀錄寫不進去時照常開啟帳本
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("次數寫不進去時照常開啟")
    func prepare_次數寫不進去_照常開啟() async throws {
        // Given
        let bench = try LaunchTestBench()
        bench.canWriteRecord.setValue(false)

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(bench.log.events.contains("沒有寫入啟動紀錄：NSCocoaErrorDomain 640"))
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The move finished but the count remains
    /// 驗證移開其實已經做完時，不把之前的次數算在新的帳本上
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("移開已經做完而次數還在時，開啟新的帳本")
    func prepare_移開已經做完而次數還在_開啟新的帳本() async throws {
        // Given
        let bench = try LaunchTestBench()
        try bench.addDirectory("LedgerMovedAside/target")
        try bench.writeRecord(
            LaunchRecord(
                unfinishedMove: LaunchRecord.UnfinishedMove(
                    directoryName: "target",
                    reasonName: "OPENING_INTERRUPTED"
                ),
                interruptionCount: 3,
                hasConfirmedEmptyLedger: true,
                legacyFiles: .kept
            )
        )

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.moveTargets.isEmpty)
        try bench.remove()
    }
}
