//
//  LegacyStoreRetirementRecordTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// 之前的版本已經切換的裝置記下 SwiftData 退役的單元測試，涵蓋資料日期與每兩步之間的中斷
///
/// - Note: 依序寫狀態檔、共用資料庫，再刪除序號檔；使用真正的兩個資料庫與檔案
struct LegacyStoreRetirementRecordTests {

    // spectra-scenario: primary-store-switch / The legacy store is retired when the write-back stops
    // spectra-scenario: primary-store-switch / The write-back was behind when it stopped
    /// 驗證確定兩邊相同時資料日期是停止寫回的時間，不能確定時是上次比對相同的時間並記下原因；
    /// 統計與序號在寫好之後清除
    ///
    /// - Parameter example: 之前的版本留下的紀錄與預期的原因
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("依之前的版本留下的紀錄決定資料日期", arguments: [
        LeftoverExample(testDescription: "兩邊相同", leftover: WriteBackLeftover()),
        LeftoverExample(
            testDescription: "沒有序號檔",
            leftover: WriteBackLeftover(sequences: nil),
            lag: .sequenceMissing
        ),
        LeftoverExample(
            testDescription: "還有寫入沒有寫回",
            leftover: WriteBackLeftover(
                sequences: MigrationSequences(writeIntent: 9, secondaryApplied: 8)
            ),
            lag: .writeBackBehind
        ),
        LeftoverExample(
            testDescription: "寫回的結果不同而沒有再比對",
            leftover: WriteBackLeftover(
                sequences: MigrationSequences(
                    writeIntent: 9,
                    secondaryApplied: 9,
                    unresolvedMismatch: 8
                )
            ),
            lag: .unresolvedMismatch
        ),
        LeftoverExample(
            testDescription: "寫回整份資料時沒有做完",
            leftover: WriteBackLeftover(
                unfinishedLandingBackupName: "landing-20261225T093015123Z"
            ),
            lag: .landingUnfinished
        ),
    ])
    func perform_之前的版本已經切換_記下退役並清除統計(example: LeftoverExample) async throws {
        // Given
        let device = try await makeDevice(example.leftover)
        let legacyChecksum = try await device.legacyChecksum()

        // When
        let launch = await device.launchNextDay()

        // Then
        let retirement = makeRetirement(example.leftover, isBehind: example.lag != nil)
        let status = try await launch.sharedStatus()
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.state?.retirement == retirement)
        #expect(device.state?.switchedAt == EpochMilliseconds(MigrationTestValues().switchTime))
        #expect(status.retirement == retirement)
        #expect(status.issues == makeIssues(example.lag))
        #expect(status.unfinishedLanding == nil)
        #expect(try device.sharedMeta("shadowCheckCount") == nil)
        #expect(try device.sharedMeta("shadowLastCheckAt") == nil)
        #expect(readSequences(of: device) == nil)
        #expect(try await device.legacyChecksum() == legacyChecksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔寫好、共用資料庫還沒寫入時中斷，下次啟動補寫同樣的時間與原因，之後才刪除序號檔
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("狀態檔寫好之後中斷，下次啟動補寫共用資料庫")
    func perform_共用資料庫還沒寫入就中斷_下次啟動補寫同樣的時間() async throws {
        // Given
        let leftover = WriteBackLeftover(
            unfinishedLandingBackupName: "landing-20261225T093015123Z"
        )
        let device = try await makeDevice(leftover)
        try device.rejectSharedMeta("legacyStoreRetiredAt")
        let interrupted = await device.launchNextDay()
        let interruptedStatus = try await interrupted.sharedStatus()
        let interruptedState = device.state
        let interruptedSequences = readSequences(of: device)
        try await interrupted.terminate()
        try device.acceptSharedMeta("legacyStoreRetiredAt")

        // When
        let launch = await device.launch(
            at: MigrationTestValues().nextDayTime.addingTimeInterval(60)
        )

        // Then
        let retirement = makeRetirement(leftover, isBehind: true)
        let status = try await launch.sharedStatus()
        #expect(interrupted.preparedMode == .sharedPrimary)
        #expect(interruptedState?.retirement == retirement)
        #expect(interruptedStatus.retirement == nil)
        #expect(interruptedStatus.issues.isEmpty)
        #expect(interruptedStatus.unfinishedLanding != nil)
        #expect(interruptedSequences == leftover.sequences)
        #expect(launch.gates == [.checking, .ready])
        #expect(device.state?.retirement == retirement)
        #expect(status.retirement == retirement)
        #expect(status.issues == makeIssues(.landingUnfinished))
        #expect(readSequences(of: device) == nil)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證兩邊都寫好、序號檔還沒刪除時中斷，下次啟動只刪除序號檔，不改時間也不重複記下問題
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("兩邊都寫好之後中斷，下次啟動只刪除序號檔")
    func perform_序號檔還沒刪除就中斷_下次啟動不重複記下問題() async throws {
        // Given
        let leftover = WriteBackLeftover(
            unfinishedLandingBackupName: "landing-20261225T093015123Z"
        )
        let device = try await makeDevice(leftover)
        var assembly = device.makeAssembly(at: MigrationTestValues().nextDayTime)
        assembly.makeStateStore = { directory, writerBuild in
            makeStoreKeepingWriteBackRecord(in: directory, writerBuild: writerBuild)
        }
        let interrupted = await device.launch(assembly)
        let interruptedStatus = try await interrupted.sharedStatus()
        let interruptedSequences = readSequences(of: device)
        try await interrupted.terminate()

        // When
        let launch = await device.launch(
            at: MigrationTestValues().nextDayTime.addingTimeInterval(60)
        )

        // Then
        let retirement = makeRetirement(leftover, isBehind: true)
        let status = try await launch.sharedStatus()
        #expect(interrupted.preparedMode == .sharedPrimary)
        #expect(interruptedStatus.retirement == retirement)
        #expect(interruptedSequences == leftover.sequences)
        #expect(launch.gates == [.checking, .ready])
        #expect(device.state?.retirement == retirement)
        #expect(status.retirement == retirement)
        #expect(status.issues == makeIssues(.landingUnfinished))
        #expect(readSequences(of: device) == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The retirement cannot be recorded
    /// 驗證狀態檔寫不進去時不進入主內容，也不更動統計與序號；可以寫入之後重試就記下退役
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("狀態檔寫不進去時阻擋，重試後記下退役")
    func perform_狀態檔寫不進去_阻擋且重試後記下退役() async throws {
        // Given
        let leftover = WriteBackLeftover(
            sequences: MigrationSequences(writeIntent: 9, secondaryApplied: 8)
        )
        let device = try await makeDevice(leftover)
        let isFailing = LockedValue(true)
        var assembly = device.makeAssembly(at: MigrationTestValues().nextDayTime)
        assembly.makeStateStore = { directory, writerBuild in
            MigrationStateTestDirectory(url: directory).makeStoreFailingStateWrite(
                writerBuild: writerBuild,
                isFailing: { isFailing.value }
            )
        }
        let launch = await device.launch(assembly)
        let blockReason = launch.blockReason
        let blockedState = device.state
        let blockedStatus = try await launch.sharedStatus()
        let blockedSequences = readSequences(of: device)
        isFailing.setValue(false)

        // When
        let mode = await launch.perform(.resolveBlock(.retry, reason: .retirementNotRecorded))

        // Then
        let retirement = makeRetirement(leftover, isBehind: true)
        let status = try await launch.sharedStatus()
        #expect(blockReason == .retirementNotRecorded)
        #expect(blockedState?.retirement == nil)
        #expect(blockedStatus.retirement == nil)
        #expect(blockedStatus.lastMatchedAt == EpochMilliseconds(leftover.lastMatchedAt))
        #expect(blockedSequences == leftover.sequences)
        #expect(mode == .sharedPrimary)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.retirement == retirement)
        #expect(status.retirement == retirement)
        #expect(status.issues == makeIssues(.writeBackBehind))
        #expect(readSequences(of: device) == nil)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫還沒寫入時狀態檔又遺失，依仍然留著的紀錄重新判斷，得到同樣的資料日期
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("狀態檔在兩次寫入之間遺失時重新判斷")
    func perform_兩次寫入之間狀態檔遺失_重新判斷同樣的資料日期() async throws {
        // Given
        let leftover = WriteBackLeftover(
            sequences: MigrationSequences(writeIntent: 9, secondaryApplied: 8)
        )
        let device = try await makeDevice(leftover)
        try device.rejectSharedMeta("legacyStoreRetiredAt")
        try await device.launchNextDay().terminate()
        try device.acceptSharedMeta("legacyStoreRetiredAt")
        try FileManager.default.removeItem(at: device.stateDirectory.stateFileURL)
        let relaunchTime = MigrationTestValues().nextDayTime.addingTimeInterval(60)

        // When
        let launch = await device.launch(at: relaunchTime)

        // Then
        let retirement = makeRetirement(leftover, isBehind: true, stoppedAt: relaunchTime)
        let status = try await launch.sharedStatus()
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.state?.retirement == retirement)
        #expect(status.retirement == retirement)
        #expect(status.issues.last == makeIssues(.writeBackBehind).first)
        #expect(readSequences(of: device) == nil)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證裝置時間早於切換、比對與改回的時間時，記下的退役仍然較晚，不會被當成更早的紀錄
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("裝置時間被調早時，退役仍晚於切換、比對與改回的時間")
    func perform_裝置時間早於切換_退役仍晚於切換與改回的時間() async throws {
        // Given
        let leftover = WriteBackLeftover()
        let device = try await makeDevice(leftover)
        let switchedAt = EpochMilliseconds(MigrationTestValues().switchTime)
        try device.setStateFields([.landedAt: switchedAt.value - 1])
        try device.setSharedMeta("landedAt", to: String(switchedAt.value - 1))

        // When
        let launch = await device.launch(at: MigrationTestValues().launchTime)

        // Then
        let retirement = try #require(device.state?.retirement)
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(retirement.retiredAt > switchedAt)
        #expect(retirement.retiredAt > EpochMilliseconds(leftover.lastMatchedAt))
        #expect(retirement.isLegacyStoreBehind == false)
        #expect(try await launch.sharedStatus().retirement == retirement)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證已經退役的裝置再啟動時不改變退役的紀錄，也不記下問題
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("已經退役時不再改變紀錄")
    func perform_已經退役_再次啟動不改變紀錄() async throws {
        // Given
        let device = try await makeDevice(WriteBackLeftover())
        try await device.launchNextDay().terminate()
        let stateFileData = device.stateFileData

        // When
        let launch = await device.launch(
            at: MigrationTestValues().nextDayTime.addingTimeInterval(60)
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(stateFileData != nil)
        #expect(device.stateFileData == stateFileData)
        #expect(status.retirement == device.state?.retirement)
        #expect(status.issues.isEmpty)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Nested Types

extension LegacyStoreRetirementRecordTests {

    /// 之前的版本留下的一組紀錄與預期的原因
    struct LeftoverExample: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 之前的版本留下的紀錄
        let leftover: WriteBackLeftover

        /// SwiftData 可能少了最後幾筆的原因，確定兩邊相同時為 `nil`
        var lag: LegacyStoreLag?
    }
}

// MARK: - Private Method

private extension LegacyStoreRetirementRecordTests {

    /// 建立之前的版本已經切換、還沒有退役的裝置
    ///
    /// - Parameter leftover: 之前的版本留下的紀錄
    /// - Returns: 沒有啟動中的裝置
    /// - Throws: 建立裝置、切換或改寫紀錄失敗時丟出錯誤
    func makeDevice(_ leftover: WriteBackLeftover) async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.switchToSharedLedger()
        try leftover.apply(to: device)
        return device
    }

    /// 建立預期的退役紀錄
    ///
    /// - Parameters:
    ///   - leftover: 之前的版本留下的紀錄
    ///   - isBehind: SwiftData 是否可能少了最後幾筆
    ///   - stoppedAt: 停止寫回的時間
    /// - Returns: 退役紀錄
    func makeRetirement(
        _ leftover: WriteBackLeftover,
        isBehind: Bool,
        stoppedAt: Date = MigrationTestValues().nextDayTime
    ) -> LegacyStoreRetirement {
        LegacyStoreRetirement(
            stoppedAt: EpochMilliseconds(stoppedAt),
            dataThrough: EpochMilliseconds(isBehind ? leftover.lastMatchedAt : stoppedAt)
        )
    }

    /// 建立預期的問題紀錄
    ///
    /// - Parameter lag: SwiftData 可能少了最後幾筆的原因
    /// - Returns: 一個問題，沒有原因時是空的
    func makeIssues(_ lag: LegacyStoreLag?) -> [MigrationIssue] {
        lag.map { [MigrationIssue(.legacyStoreBehind, detail: $0.rawValue)] } ?? []
    }

    /// 讀出目前寫在序號檔的內容
    ///
    /// - Parameter device: 裝置
    /// - Returns: 序號檔的內容，沒有檔案時為 `nil`
    func readSequences(of device: MigrationTestDevice) -> MigrationSequences? {
        MigrationStateStore(directory: device.locations.rootDirectory, writerBuild: "reader")
            .sequences
    }

    /// 建立清除寫回的序號時失敗、其他寫檔照常的儲存；留在檔案裡的內容和清除之前就終止相同
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    /// - Returns: 讀取過該目錄的儲存
    func makeStoreKeepingWriteBackRecord(
        in directory: URL,
        writerBuild: String
    ) -> MigrationStateStore {
        let sequenceFileURL = MigrationStateTestDirectory(url: directory).sequenceFileURL
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                if url == sequenceFileURL {
                    let sequences = try JSONDecoder().decode(MigrationSequences.self, from: data)
                    guard sequences.hasWriteBackRecord else {
                        throw MigrationStateStoreTestSupport.WriteError.notWritten
                    }
                }
                try data.write(to: url, options: .atomic)
            },
            removeFile: { _ in
                throw MigrationStateStoreTestSupport.WriteError.notWritten
            }
        )
    }
}
