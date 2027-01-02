//
//  LedgerLaunchMoveTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// 確認後移開帳本、中斷後接著做、取消移開與從空白帳本開始的單元測試
@Suite(.timeLimit(.hangLimit))
struct LedgerLaunchMoveTests {

    // MARK: - Properties

    /// 以固定的時間命名的目錄
    private let directoryName = "20260430T000000000Z"

    /// 帳本毀損
    private let damaged = MockLaunchLedger.Result.failed(reasonName: "DAMAGED")

    // spectra-scenario: persistence-failure-recovery / Confirming the move
    /// 驗證移開之前已經在同一次寫入記下目標、原因、同意與保留舊檔案，做完後清除目標並保留標記
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("確認移開時先記下目標再移開")
    func resolve_確認移開_先記下目標再移開() async throws {
        // Given
        let records = LockedValue<[LaunchRecord]>([])
        let recordFile = LockedValue<URL?>(nil)
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: damaged) { name in
                guard name == "moveAside", let url = recordFile.value else {
                    return
                }
                let data = try Data(contentsOf: url)
                let record = try JSONDecoder().decode(LaunchRecord.self, from: data)
                records.withValue { $0.append(record) }
            }
        )
        recordFile.setValue(bench.locations.recordFile)
        let launch = bench.launch()
        _ = await launch.prepare()

        // When
        let result = try await launch.resolve("moveAside")

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.moveTargets == [directoryName])
        #expect(
            records.value == [
                LaunchRecord(
                    unfinishedMove: makeMove(reasonName: "DAMAGED"),
                    hasConfirmedEmptyLedger: true,
                    legacyFiles: .kept
                ),
            ]
        )
        #expect(
            try bench.readRecord() == LaunchRecord(hasOpenedLedger: true, legacyFiles: .kept)
        )
        try bench.remove()
    }

    /// 驗證記不下目標時不移開，畫面說明沒有做完，也不說之後會接著移開
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("記不下目標時不移開")
    func resolve_記不下目標_不移開() async throws {
        // Given
        let bench = try LaunchTestBench(ledger: MockLaunchLedger(openResult: damaged))
        let launch = bench.launch()
        _ = await launch.prepare()
        bench.canWriteRecord.setValue(false)

        // When
        let result = try await launch.resolve("moveAside")

        // Then
        #expect(result.prompt?.explanation == "DAMAGED@false")
        #expect(result.prompt?.hasFailedResolution == true)
        #expect(bench.ledger.object.moveTargets.isEmpty)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The move is interrupted
    /// 驗證移開途中結束後，下次啟動在開啟帳本之前以同一個目標做完，不受中斷次數影響
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("移開途中結束後，下次以同一個目標做完")
    func prepare_移開途中結束_先以同一個目標做完() async throws {
        // Given
        let bench = try LaunchTestBench()
        try bench.writeRecord(
            LaunchRecord(
                unfinishedMove: makeMove("20260101T000000000Z"),
                interruptionCount: 3,
                hasConfirmedEmptyLedger: true,
                legacyFiles: .kept
            )
        )

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.calls == ["moveAside", "openAndCheck", "cleanUpPhotos"])
        #expect(bench.ledger.object.moveTargets == ["20260101T000000000Z"])
        #expect(
            try bench.readRecord() == LaunchRecord(hasOpenedLedger: true, legacyFiles: .kept)
        )
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The directory could not be moved
    /// 驗證目錄沒有移開時說明原本的原因與之後會接著移開，再次確認時使用同一個目標
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("目錄沒有移開時說明會接著做，再次確認使用同一個目標")
    func resolve_目錄沒有移開_說明會接著移開() async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: damaged, moveResults: [.directoryNotMoved])
        )
        let launch = bench.launch()
        _ = await launch.prepare()

        // When
        let blocked = try await launch.resolve("moveAside")
        let move = try bench.readRecord().unfinishedMove
        let moved = try await launch.resolve("moveAside")

        // Then
        #expect(blocked.prompt?.explanation == "DAMAGED@true")
        #expect(blocked.prompt?.hasFailedResolution == true)
        #expect(move == makeMove(reasonName: "DAMAGED"))
        #expect(moved == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.moveTargets == [directoryName, directoryName])
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / Retrying instead of continuing a move that did not start
    /// 驗證移開還沒有開始而改選再試一次時取消移開，開啟原本的帳本；之後帳本不見仍是遺失
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("移開沒有開始而再試一次時取消移開，之後帳本不見仍是遺失")
    func resolve_移開沒有開始而再試一次_取消移開() async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: damaged, moveResults: [.directoryNotMoved])
        )
        let launch = bench.launch()
        _ = await launch.prepare()
        _ = try await launch.resolve("moveAside")

        // When
        let stillDamaged = try await launch.resolve("retry")
        let record = try bench.readRecord()
        bench.ledger.object.setOpenResult(.missing)
        let missing = await bench.launch().prepare()

        // Then
        #expect(stillDamaged.prompt?.explanation == "DAMAGED@false")
        #expect(stillDamaged.prompt?.hasFailedResolution == true)
        #expect(record == LaunchRecord(hasOpenedLedger: true, legacyFiles: .kept))
        #expect(missing?.prompt?.explanation == "MISSING@false")
        #expect(bench.ledger.object.moveTargets.count == 1)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The recorded move cannot be cancelled
    /// 驗證移開取消不了時不開啟帳本，說明仍是會接著移開
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("移開取消不了時不開啟帳本")
    func resolve_移開取消不了_不開啟帳本() async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: damaged, moveResults: [.directoryNotMoved])
        )
        let launch = bench.launch()
        _ = await launch.prepare()
        _ = try await launch.resolve("moveAside")
        bench.canWriteRecord.setValue(false)
        bench.ledger.object.setOpenResult(.usable)

        // When
        let result = try await launch.resolve("retry")

        // Then
        #expect(result.prompt?.explanation == "DAMAGED@true")
        #expect(result.prompt?.hasFailedResolution == true)
        #expect(bench.ledger.object.calls == ["openAndCheck", "moveAside"])
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The record of a completed move remains
    /// 驗證移開做完而紀錄清不掉時，之後每次啟動都開啟新的帳本，不再移開
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("移開做完而紀錄清不掉時，不會再移開一次")
    func prepare_做完而紀錄還在_開啟新的帳本() async throws {
        // Given
        let canWrite = LockedValue<LockedValue<Bool>?>(nil)
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: damaged) { name in
                if name == "moveAside" {
                    canWrite.value?.setValue(false)
                }
            }
        )
        canWrite.setValue(bench.canWriteRecord)
        let launch = bench.launch()
        _ = await launch.prepare()
        _ = try await launch.resolve("moveAside")
        let remaining = try bench.readRecord().unfinishedMove

        // When
        let second = await bench.launch().prepare()
        bench.canWriteRecord.setValue(true)
        let third = await bench.launch().prepare()

        // Then
        #expect(remaining != nil)
        #expect(second == .dataAvailable(legacyData: .absent))
        #expect(third == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.moveTargets == [directoryName])
        #expect(try bench.readRecord().unfinishedMove == nil)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The empty ledger is not created completely after the confirmation
    /// 驗證移開後建立不出空的帳本時，再試一次或重新啟動都直接接著建立，不說帳本遺失
    ///
    /// - Parameter isRelaunched: 是否以重新啟動代替再試一次
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("移開後建立不出帳本時直接接著建立", arguments: [false, true])
    func resolve_移開後建立不出帳本_接著建立(isRelaunched: Bool) async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: damaged, moveResults: [.databaseNotCreated])
        )
        let launch = bench.launch()
        _ = await launch.prepare()
        let blocked = try await launch.resolve("moveAside")

        // When
        let result = isRelaunched
            ? await bench.launch().prepare()
            : try await launch.resolve("retry")

        // Then
        #expect(blocked.prompt?.explanation == "NOT_CREATED@false")
        #expect(blocked.prompt?.hasFailedResolution == true)
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.moveTargets == [directoryName, directoryName])
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The empty ledger is not created completely after the confirmation
    /// 驗證確認後只留下空的資料庫檔案時，下次啟動接著建立，不說帳本遺失
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("移開後只留下空的資料庫檔案時接著建立")
    func prepare_移開後只有空的檔案_接著建立() async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: .missing, hasEmptyDatabaseFile: true)
        )
        try bench.addDirectory("LedgerMovedAside/\(directoryName)")
        try bench.writeRecord(
            LaunchRecord(
                unfinishedMove: makeMove(),
                hasOpenedLedger: true,
                hasConfirmedEmptyLedger: true,
                legacyFiles: .kept
            )
        )

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.calls == ["openAndCheck", "create"])
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / Starting again when no ledger directory exists
    /// 驗證帳本遺失而從空白開始時不記目標，之後紀錄寫不進去，下次啟動仍開啟同一份帳本
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("帳本遺失而從空白開始時不移開任何目錄")
    func resolve_帳本遺失而從空白開始_下次開啟同一份帳本() async throws {
        // Given
        let canWrite = LockedValue<LockedValue<Bool>?>(nil)
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: .missing) { name in
                if name == "create" {
                    canWrite.value?.setValue(false)
                }
            }
        )
        canWrite.setValue(bench.canWriteRecord)
        try bench.writeRecord(LaunchRecord(hasOpenedLedger: true))
        let launch = bench.launch()
        _ = await launch.prepare()

        // When
        let started = try await launch.resolve("startEmpty")
        let record = try bench.readRecord()
        let relaunched = await bench.launch().prepare()

        // Then
        #expect(started == .dataAvailable(legacyData: .absent))
        #expect(
            record == LaunchRecord(
                hasOpenedLedger: true,
                hasConfirmedEmptyLedger: true,
                legacyFiles: .kept
            )
        )
        #expect(relaunched == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.moveTargets.isEmpty)
        #expect(try bench.itemNames() == ["BuyLedger-launch.json"])
        try bench.remove()
    }

    /// 驗證記不下使用者的同意時不建立帳本，說明沒有做完
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("記不下同意時不建立帳本")
    func resolve_記不下同意_不建立() async throws {
        // Given
        let bench = try LaunchTestBench(ledger: MockLaunchLedger(openResult: .missing))
        try bench.writeRecord(LaunchRecord(hasOpenedLedger: true))
        let launch = bench.launch()
        _ = await launch.prepare()
        bench.canWriteRecord.setValue(false)

        // When
        let result = try await launch.resolve("startEmpty")

        // Then
        #expect(result.prompt?.explanation == "MISSING@false")
        #expect(result.prompt?.hasFailedResolution == true)
        #expect(!bench.ledger.object.calls.contains("create"))
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The empty ledger is not created completely after the confirmation
    /// 驗證同意從空白開始而建立不出來時，重新啟動不再詢問，直接建立
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("同意從空白開始後建立不出來，重新啟動時直接建立")
    func resolve_從空白開始而建立不出來_重新啟動時建立() async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(
                openResult: .missing,
                createResult: .failed(reasonName: "NOT_CREATED")
            )
        )
        try bench.writeRecord(LaunchRecord(hasOpenedLedger: true))
        let launch = bench.launch()
        _ = await launch.prepare()

        // When
        let blocked = try await launch.resolve("startEmpty")
        bench.ledger.object.setCreateResult(.usable)
        let relaunched = await bench.launch().prepare()

        // Then
        #expect(blocked.prompt?.explanation == "NOT_CREATED@false")
        #expect(relaunched == .dataAvailable(legacyData: .absent))
        try bench.remove()
    }

    /// 驗證已經有同名的目錄時加上編號，不覆蓋之前移開的帳本
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("已經有同名的目錄時加上編號")
    func resolve_已經有同名的目錄_加上編號() async throws {
        // Given
        let bench = try LaunchTestBench(ledger: MockLaunchLedger(openResult: damaged))
        try bench.addDirectory("LedgerMovedAside/\(directoryName)")
        let launch = bench.launch()
        _ = await launch.prepare()

        // When
        _ = try await launch.resolve("moveAside")

        // Then
        #expect(bench.ledger.object.moveTargets == ["\(directoryName)-2"])
        try bench.remove()
    }
}

// MARK: - Private Method

private extension LedgerLaunchMoveTests {

    /// 還沒做完的移開
    ///
    /// - Parameters:
    ///   - name: 目錄名稱；`nil` 時是固定時間的名稱
    ///   - reasonName: 移開之前的原因
    /// - Returns: 啟動紀錄的內容
    func makeMove(
        _ name: String? = nil,
        reasonName: String = "UNREADABLE"
    ) -> LaunchRecord.UnfinishedMove {
        LaunchRecord.UnfinishedMove(
            directoryName: name ?? directoryName,
            reasonName: reasonName
        )
    }
}
