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
@Suite(.timeLimit(.minutes(1)))
struct MigrationLaunchPreparerEngineTests {

    /// 驗證已經切換的裝置在準備完成後回報資料可用，而且舊資料已經匯入
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("已經切換的裝置回報資料可用而且已匯入")
    func observe_已經切換_資料可用且已匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchSharedBuild().terminate()
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared
        )
        let launch = makeLaunch(assembly)

        // When
        let first = RecordingLaunchReadinessEmitter.Record(
            launch.preparer.object.currentReadiness()
        )
        let observation = launch.observe()
        let result = await launch.firstResult()

        // Then
        #expect(first == .preparing(isUpdatingData: false))
        #expect(result == .dataAvailable(isLegacyDataImported: true))
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The move is interrupted between any two steps
    /// 驗證還沒匯入的裝置先回報資料可用、等待匯入，啟動準備自己不匯入；匯入完成後才更新
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("還沒匯入的裝置先回報等待匯入，匯入完成後更新")
    func observe_還沒匯入_匯入完成後更新() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = makeLaunch(device.makeAssembly())
        let observation = launch.observe()

        // When
        let pending = await launch.firstResult()
        await launch.runtime.service.waitUntilIdle()
        let summaryCountBeforeImport = device.summaries.count
        launch.runtime.service.send(.importLegacyStore)
        let imported = await launch.nextRecord()

        // Then
        #expect(pending == .dataAvailable(isLegacyDataImported: false))
        #expect(summaryCountBeforeImport == 0)
        #expect(imported == .dataAvailable(isLegacyDataImported: true))
        #expect(device.summaries.map(\.outcome) == [.completed])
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
                buildPrimaryStore: .shared,
                readAvailableCapacity: { capacity.value }
            )
        )
        let observation = launch.observe()
        let aborted = await launch.firstResult()
        let prompt = try #require(aborted?.prompt)
        let primaryStoreBeforeRetry = device.state?.primaryStore
        capacity.setValue(1_000_000_000)

        // When
        try await launch.preparer.object.resolve(
            resolutionCode: "retry",
            explanation: prompt.explanation
        )
        let result = await launch.firstResult()

        // Then
        #expect(prompt.options == [Option(code: "retry")])
        #expect(prompt.offersMigrationStatus)
        #expect(
            LaunchExplanation(text: prompt.explanation)?.block?.reason
                == .switchAborted(.insufficientSpace)
        )
        #expect(primaryStoreBeforeRetry == .swiftData)
        #expect(result == .dataAvailable(isLegacyDataImported: true))
        #expect(device.state?.primaryStore == .shared)
        try await launch.finish(observation)
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Neither store can be opened
    /// 驗證兩個資料庫都打不開時不更動任何檔案，復原 SwiftData 之後要求重新啟動
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("兩個資料庫都打不開時先復原 SwiftData，再要求重新啟動")
    func resolve_兩個資料庫都打不開_復原後要求重新啟動() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchSharedBuild().terminate()
        try SharedStoreDamage.fileTruncated.apply(to: device)
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()
        let log = EventLog()
        let launch = makeLaunch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                buildPrimaryStore: .shared,
                isLegacyStoreAvailable: false,
                database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            )
        ) { log.append("搬移檔案") }
        let observation = launch.observe()
        let blocked = await launch.firstResult()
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
                Option(code: "recoverLegacyStore", needsConfirmation: true),
            ]
        )
        #expect(result == .relaunchRequired)
        #expect(log.events == ["搬移檔案"])
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        try await launch.finish(observation)
        try device.remove()
    }

    /// 驗證 SwiftData 是主要來源卻打不開時，第一個畫面就只能復原它，也不更動任何檔案
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("SwiftData 是主要來源卻打不開時只能復原它")
    func observe_SwiftData是主要來源卻打不開_只能復原() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()
        let launch = makeLaunch(
            device.makeAssembly(
                isLegacyStoreAvailable: false,
                database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            )
        )
        let observation = launch.observe()

        // When
        let result = await launch.firstResult()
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
        try await device.launchAfterImport().terminate()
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

        /// 開始觀察啟動準備
        ///
        /// - Returns: 取消就停止觀察的工作
        func observe() -> Task<Void, any Error> {
            Task { [preparer, emitter] in
                try await preparer.object.observe(emitter: emitter.object)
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
        func firstResult() async -> RecordingLaunchReadinessEmitter.Record? {
            while let record = await nextRecord() {
                guard case .preparing = record else {
                    return record
                }
            }
            return nil
        }

        /// 停止觀察，等引擎做完再關閉共用資料庫
        ///
        /// - Parameter observation: 觀察啟動準備的工作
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
    /// - Returns: 還沒開始觀察的啟動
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
