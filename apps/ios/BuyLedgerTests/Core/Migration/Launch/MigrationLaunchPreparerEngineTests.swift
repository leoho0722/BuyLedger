//
//  MigrationLaunchPreparerEngineTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationLaunchPreparer` 接上正式遷移引擎的測試，使用真正的兩個資料庫與狀態檔
///
/// - Note: 等待的結果一直沒有送出時不會停止等待，以時間上限讓測試失敗
@Suite(.timeLimit(.hangLimit))
struct MigrationLaunchPreparerEngineTests {

    /// 驗證已經切換的裝置在準備完成後回報資料可用，而且舊資料已經匯入
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("已經切換的裝置回報資料可用而且已匯入")
    func prepare_已經切換_資料可用且已匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        let launch = makeLaunch(device.makeAssembly(at: MigrationTestDevice.nextDayTime))

        // When
        let first = RecordingLaunchReadinessEmitter.Record(
            launch.preparer.object.currentReadiness()
        )
        let observation = launch.prepare()
        let result = await launch.nextSettledRecord()

        // Then
        #expect(first == .preparing(isUpdatingData: false))
        #expect(result == .dataAvailable(legacyData: .imported))
        try await launch.finish(observation)
        try device.remove()
    }

    /// 驗證還沒匯入的裝置回報正在更新資料，匯入並切換之後才回報資料可用
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("還沒匯入的裝置匯入並切換之後才回報資料可用")
    func prepare_還沒匯入_匯入並切換後資料可用() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = makeLaunch(device.makeAssembly())

        // When
        let observation = launch.prepare()
        let result = await launch.nextSettledRecord()

        // Then
        #expect(launch.emitter.object.records.contains(.preparing(isUpdatingData: true)))
        #expect(result == .dataAvailable(legacyData: .imported))
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(device.state?.primaryStore == .shared)
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The legacy store is retired when the write-back stops
    /// 驗證之前的版本切換過的裝置在回報資料可用之前，狀態檔與共用資料庫都記下停止寫回與退役的時間
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("之前的版本切換過的裝置在顯示主內容之前記下退役")
    func prepare_之前的版本已經切換_資料可用之前記下退役() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        try WriteBackLeftover().apply(to: device)
        let launch = makeLaunch(device.makeAssembly(at: MigrationTestDevice.nextDayTime))

        // When
        let observation = launch.prepare()
        let result = await launch.nextSettledRecord()
        let state = device.state
        let sharedRetirement = await launch.sharedStatus()?.retirement

        // Then
        let launchedAt = EpochMilliseconds(MigrationTestDevice.nextDayTime)
        let retirement = LegacyStoreRetirement(stoppedAt: launchedAt, dataThrough: launchedAt)
        #expect(result == .dataAvailable(legacyData: .imported))
        #expect(state?.retirement == retirement)
        #expect(sharedRetirement == retirement)
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The write-back was behind when it stopped
    /// 驗證寫回落後時停止寫回，資料日期是最後一次比對相同的時間
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("停止寫回時還沒寫回最後幾筆，資料日期是最後一次比對相同的時間")
    func prepare_停止寫回時落後_資料日期是上次比對相同的時間() async throws {
        // Given
        let lastMatchedAt = Date(timeIntervalSince1970: 1_803_722_400) // 2027-02-27
        let launchTime = Date(timeIntervalSince1970: 1_803_895_200) // 2027-03-01
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        try WriteBackLeftover(
            sequences: MigrationSequences(writeIntent: 9, secondaryApplied: 8),
            lastMatchedAt: lastMatchedAt
        ).apply(to: device)
        let launch = makeLaunch(device.makeAssembly(at: launchTime))

        // When
        let observation = launch.prepare()
        let result = await launch.nextSettledRecord()

        // Then
        #expect(result == .dataAvailable(legacyData: .imported))
        #expect(device.state?.isLegacyStoreRetired == true)
        #expect(
            device.state?.retirement == LegacyStoreRetirement(
                stoppedAt: EpochMilliseconds(launchTime),
                dataThrough: EpochMilliseconds(lastMatchedAt)
            )
        )
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / An outdated retirement is recorded again
    /// 驗證退役之後又以寫回的版本重新切換過時，重新記下的退役時間與資料日期都晚於那次切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("退役之後又重新切換過時重新記下退役")
    func prepare_退役之後又重新切換_重新記下退役() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        let previous = try #require(device.state?.retirement)
        let switchedAt = EpochMilliseconds(
            MigrationTestDevice.switchTime.addingTimeInterval(7_200)
        )
        try device.setStateFields([.switchedAt: switchedAt.value])
        try device.setSharedMeta("primarySwitchedAt", to: String(switchedAt.value))
        try MigrationStateStoreTestSupport.writeSequences(
            MigrationSequences(writeIntent: 3, secondaryApplied: 3),
            in: device.locations.rootDirectory
        )
        let launch = makeLaunch(device.makeAssembly(at: MigrationTestDevice.nextDayTime))

        // When
        let observation = launch.prepare()
        let result = await launch.nextSettledRecord()

        // Then
        let retirement = try #require(device.state?.retirement)
        #expect(result == .dataAvailable(legacyData: .imported))
        #expect(previous.retiredAt < switchedAt)
        #expect(retirement.retiredAt > switchedAt)
        #expect(retirement.dataThrough > switchedAt)
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A lost state file keeps the retirement
    /// 驗證退役裝置的狀態檔遺失時由共用資料庫的紀錄重建，仍算退役，也不匯入 SwiftData
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("退役裝置的狀態檔遺失時由共用資料庫的紀錄重建")
    func prepare_狀態檔遺失_由共用資料庫重建退役() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        let state = try #require(device.state)
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        let launch = makeLaunch(device.makeAssembly(at: MigrationTestDevice.nextDayTime))

        // When
        let observation = launch.prepare()
        let result = await launch.nextSettledRecord()

        // Then
        #expect(result == .dataAvailable(legacyData: .imported))
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.isLegacyStoreRetired == true)
        #expect(device.state?.retirement == state.retirement)
        #expect(device.summaries.count == 1)
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A new installation
    /// 驗證第一次安裝回報沒有舊資料，不顯示正在更新資料，也不建立 SwiftData 的檔案
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("第一次安裝回報沒有舊資料")
    func prepare_第一次安裝_回報沒有舊資料() async throws {
        // Given
        let device = try MigrationTestDevice()
        let launch = makeLaunch(device.makeAssembly())

        // When
        let observation = launch.prepare()
        let result = await launch.nextSettledRecord()

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(!launch.emitter.object.records.contains(.preparing(isUpdatingData: true)))
        #expect(!device.hasLegacyStoreFile)
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Moving aside after confirmation
    // spectra-scenario: primary-store-switch / Starting with an empty ledger
    /// 驗證退役裝置的共用資料庫打不開時，確認移開之後交出復原畫面，再選擇從空白開始就回報資料可用
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("移開共用資料庫之後選擇從空白開始")
    func resolve_移開後從空白開始_資料可用() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        try SharedLedgerDamage.fileTruncated.apply(to: device)
        let launch = makeLaunch(device.makeAssembly(at: MigrationTestDevice.nextDayTime))
        let observation = launch.prepare()
        let blocked = try #require(await launch.nextSettledRecord()?.prompt)

        // When
        try await launch.preparer.object.resolve(
            resolutionCode: "moveSharedLedgerAside",
            explanation: blocked.explanation
        )
        let recovery = try #require(await launch.nextSettledRecord()?.prompt)
        try await launch.preparer.object.resolve(
            resolutionCode: "startEmpty",
            explanation: recovery.explanation
        )
        let result = await launch.nextSettledRecord()

        // Then
        #expect(blocked.options.map(\.code) == ["retry", "moveSharedLedgerAside"])
        #expect(!blocked.hidesContentWhileLocked)
        #expect(recovery.options.map(\.code) == ["startEmpty", "importRetiredStore"])
        #expect(recovery.hidesContentWhileLocked)
        #expect(result == .dataAvailable(legacyData: .imported))
        #expect(await launch.sharedStatus()?.isEmpty == true)
        #expect(try device.movedAsideDirectoryNames().count == 1)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.finish(observation)
        try device.remove()
    }

    /// 驗證切換因為空間不足而中止時停在處置畫面，清出空間後重試就完成切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("切換中止時停在處置畫面，重試後完成切換")
    func resolve_切換中止後重試_完成切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let capacity = LockedValue<Int64>(1)
        let launch = makeLaunch(
            device.makeAssembly(
                at: MigrationTestDevice.switchTime,
                readAvailableCapacity: { capacity.value }
            )
        )
        let observation = launch.prepare()
        let aborted = await launch.nextSettledRecord()
        let prompt = try #require(aborted?.prompt)
        let primaryStoreBeforeRetry = device.state?.primaryStore
        capacity.setValue(1_000_000_000)

        // When
        try await launch.preparer.object.resolve(
            resolutionCode: "retry",
            explanation: prompt.explanation
        )
        let result = await launch.nextSettledRecord()

        // Then
        #expect(prompt.options == [Option(code: "retry")])
        #expect(prompt.offersMigrationStatus)
        #expect(
            LaunchExplanation(text: prompt.explanation)?.block?.reason
                == .switchNotCompleted(.insufficientSpace)
        )
        #expect(primaryStoreBeforeRetry == .swiftData)
        #expect(result == .dataAvailable(legacyData: .imported))
        #expect(device.state?.primaryStore == .shared)
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The legacy orders cannot be read during the switch
    /// 驗證 SwiftData 打得開卻讀不出來時不切換也不移開檔案，復原 SwiftData 之後要求重新啟動
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("SwiftData 讀不出來時可以復原它，再要求重新啟動")
    func resolve_SwiftData讀不出來_復原後要求重新啟動() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        let filePaths = try device.filePaths()
        let log = EventLog()
        let launch = makeLaunch(
            device.makeAssembly(
                at: MigrationTestDevice.nextDayTime,
                database: LegacyDatabaseSpy(device.makeDatabase(), failingFromRead: 1)
            )
        ) { log.append("搬移檔案") }
        let observation = launch.prepare()
        let blocked = await launch.nextSettledRecord()
        let prompt = try #require(blocked?.prompt)

        // When
        try await launch.preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: prompt.explanation
        )
        let result = await launch.nextRecord()

        // Then
        #expect(
            prompt.options == [
                Option(code: "retry"),
                Option(code: "recoverLegacyStore", needsConfirmation: true, needsUnlock: true),
            ]
        )
        #expect(result == .relaunchRequired)
        #expect(log.events == ["搬移檔案"])
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.summaries.count == 1)
        #expect(try device.filePaths() == filePaths)
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: persistence-failure-recovery / Degraded launch shows only the failure screen
    /// 驗證 SwiftData 是主要來源卻打不開時只能復原它，之前沒有顯示過其他內容，也不更動任何檔案
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("SwiftData 是主要來源卻打不開時只能復原它")
    func prepare_SwiftData是主要來源卻打不開_只能復原() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()
        let launch = makeLaunch(
            device.makeAssembly(
                isLegacyStoreAvailable: false,
                database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            )
        )
        let observation = launch.prepare()

        // When
        let result = await launch.nextSettledRecord()
        await launch.runtime.service.waitUntilIdle()

        // Then
        let prompt = try #require(result?.prompt)
        #expect(prompt.options == [Option(code: "recoverLegacyStore", needsConfirmation: true)])
        #expect(LaunchExplanation(text: prompt.explanation) == LaunchExplanation(block: nil))
        #expect(launch.emitter.object.records.last == result)
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        try await launch.finish(observation)
        try device.remove()
    }

    /// 驗證狀態檔由較新的版本寫入時，第一個畫面就阻擋，而且沒有可以選的事
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("狀態檔較新時第一個畫面就阻擋")
    func currentReadiness_狀態檔較新_第一個畫面就阻擋() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        let stateFileURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        try Data(#"{"schemaVersion": 2, "primaryStore": "swiftData"}"#.utf8).write(to: stateFileURL)
        let launch = makeLaunch(device.makeAssembly())

        // When
        let readiness = RecordingLaunchReadinessEmitter.Record(
            launch.preparer.object.currentReadiness()
        )

        // Then
        let prompt = try #require(readiness.prompt)
        #expect(prompt.options == [])
        #expect(LaunchExplanation(text: prompt.explanation)?.block?.reason == .newerState)
        try await launch.environment.object.close()
        try device.remove()
    }
}

// MARK: - Nested Types

private extension MigrationLaunchPreparerEngineTests {

    /// 處置畫面的一個選項
    typealias Option = RecordingLaunchReadinessEmitter.Option

    /// 使用正式遷移引擎的一次啟動
    struct Launch: Sendable {

        /// 這次啟動的遷移物件
        let runtime: MigrationRuntime

        /// 這次啟動的共用物件
        let environment: KotlinReference<SharedEnvironment>

        /// 接上引擎的啟動準備
        let preparer: KotlinReference<MigrationLaunchPreparer>

        /// 記下結果的接收端
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())

        /// 讀出共用資料庫的遷移狀態
        ///
        /// - Returns: 遷移狀態，讀不出來時為 `nil`
        func sharedStatus() async -> SharedLedgerStatus? {
            await SharedLedger(environment: environment).status()
        }

        /// 開始啟動準備，結果送到接收端
        ///
        /// - Returns: 取消就停止準備的工作
        func prepare() -> Task<Void, any Error> {
            Task { [preparer, emitter] in
                try await preparer.object.prepare(emitter: emitter.object)
            }
        }

        /// 等到下一個結果
        ///
        /// - Returns: 還沒走訪過的下一個結果
        func nextRecord() async -> RecordingLaunchReadinessEmitter.Record? {
            for await record in emitter.object.arrivals {
                return record
            }
            return nil
        }

        /// 等到準備中以外的結果
        ///
        /// - Returns: 處置畫面、資料可用或要求重新啟動
        func nextSettledRecord() async -> RecordingLaunchReadinessEmitter.Record? {
            while let record = await nextRecord() {
                guard case .preparing = record else {
                    return record
                }
            }
            return nil
        }

        /// 停止準備，等引擎做完再關閉共用資料庫
        ///
        /// - Parameter observation: 啟動準備的工作
        /// - Throws: 關閉失敗時丟出錯誤
        func finish(_ observation: Task<Void, any Error>) async throws {
            observation.cancel()
            _ = await observation.result
            await runtime.service.waitUntilIdle()
            try await environment.object.close()
        }
    }
}

// MARK: - Private Method

private extension MigrationLaunchPreparerEngineTests {

    /// 以裝置的組裝建立一次啟動
    ///
    /// - Parameters:
    ///   - assembly: 這次啟動的組裝
    ///   - quarantineStore: 搬移 SwiftData 檔案的方式，預設不做事
    /// - Returns: 還沒開始準備的啟動
    func makeLaunch(
        _ assembly: MigrationAssembly,
        quarantineStore: @escaping MigrationLaunchPreparer.QuarantineStore = {}
    ) -> Launch {
        let runtime = assembly.makeRuntime()
        return Launch(
            runtime: runtime,
            environment: KotlinReference(assembly.environment),
            preparer: KotlinReference(
                MigrationLaunchPreparer(
                    migrationService: runtime.service,
                    initialGate: runtime.initialGate,
                    quarantineStore: quarantineStore
                )
            )
        )
    }
}
