//
//  LaunchPreparationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Synchronization
import Testing

@testable import BuyLedger

/// 主內容出現之前的準備：開啟資料庫時連續終止、較新的狀態檔，以及停在阻擋畫面之後的重試
struct LaunchPreparationTests {

    // MARK: - Tests

    // spectra-scenario: primary-store-switch / Moving aside after repeated interruptions
    // spectra-scenario: legacy-store-import / Moving aside without opening the old database
    /// 驗證切換後連續終止而選擇移開時，不開啟舊檔就移開它，退役的紀錄留在新的資料庫，不匯入 SwiftData
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test("切換後連續終止，移開時不開啟舊檔，接著顯示復原畫面")
    func perform_切換後連續終止而移開_不開啟舊檔並顯示復原畫面() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        try recordUnfinishedLaunches(3, on: device)
        let retirement = try #require(device.state?.retirement)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let launch = await device.launch(at: MigrationTestDevice.nextDayTime)
        let reason = LaunchBlockReason.sharedUnavailable(.repeatedInterruptions)
        let blockReason = launch.blockReason

        // When
        _ = await launch.perform(.resolveBlock(.moveSharedLedgerAside, reason: reason))

        // Then
        let targetName = "BuyLedger-shared-retired-20261225T093015123Z"
        let movedDatabaseURL = device.locations.rootDirectory
            .appending(path: targetName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        let status = try await launch.sharedStatus()
        #expect(blockReason == reason)
        #expect(launch.blockReason == .legacyStoreRetired)
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.retirement == retirement)
        #expect(try device.movedAsideDirectoryNames() == [targetName])
        #expect(try Data(contentsOf: movedDatabaseURL) == databaseData)
        #expect(status.orderCount == 0)
        #expect(status.retirement == retirement)
        #expect(
            status.issues.filter { $0.code == "migrationMetaLost" }.map(\.reference)
                == [targetName]
        )
        #expect(unfinishedLaunchCount(on: device) == 0)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The state file exists but cannot be read
    /// 驗證狀態檔恢復可以讀取之後，使用者重試就顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔恢復可以讀取_重試後顯示主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        let stateFileURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        try MigrationStateStoreTestSupport.setPermissions(0o000, at: stateFileURL)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.nextDayTime)
        )
        let reason = launch.blockReason
        try MigrationStateStoreTestSupport.setPermissions(0o644, at: stateFileURL)

        // When
        let mode = await launch.perform(
            .resolveBlock(.retry, reason: .stateFileUnreadable(canRebuildFromLedger: false))
        )

        // Then
        #expect(reason == .stateFileUnreadable(canRebuildFromLedger: false))
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The limit of failed imports is reached
    /// 驗證匯入連續失敗三次後自動啟動不再匯入，使用者重試放行一次，修正資料後同一次啟動切換
    ///
    /// - Throws: 建立裝置、修改資料或刪除目錄失敗時丟出錯誤
    @Test("匯入連續失敗三次後自動啟動不再匯入，使用者重試放行一次")
    func perform_匯入連續失敗三次_只有使用者重試再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(),
                CategoryRecord(name: "Snacks"),
                CategoryRecord(name: "Snacks"),
            ]
        )
        var reasons: [LaunchBlockReason?] = []
        for _ in 1...3 {
            let launch = await device.launch()
            reasons.append(launch.blockReason)
            try await launch.terminate()
        }
        let launch = await device.launch()
        let automaticReason = launch.blockReason
        let automaticSummaryCount = device.summaries.count
        let legacyChecksum = try await device.legacyChecksum()

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchNotCompleted(.repeatedFailures))
        )
        let failedRetryReason = launch.blockReason
        let failedRetrySummaryCount = device.summaries.count
        let checksumAfterFailedRetry = try await device.legacyChecksum()
        try device.removeLegacyRecords(of: CategoryRecord.self)
        try device.insert([CategoryRecord(name: "Snacks")])
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchNotCompleted(.repeatedFailures))
        )

        // Then
        #expect(
            reasons == [
                .switchNotCompleted(.switchAborted),
                .switchNotCompleted(.switchAborted),
                .switchNotCompleted(.repeatedFailures),
            ]
        )
        #expect(automaticReason == .switchNotCompleted(.repeatedFailures))
        #expect(automaticSummaryCount == 3)
        #expect(failedRetryReason == .switchNotCompleted(.repeatedFailures))
        #expect(failedRetrySummaryCount == 4)
        #expect(checksumAfterFailedRetry == legacyChecksum)
        #expect(launch.status.gate == .ready)
        #expect(device.summaries.count == 5)
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.sharedStatus().consecutiveImportFailures == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / A retry past the limit fails
    /// 驗證使用者的重試又失敗之後，下一次啟動仍然阻擋，不再匯入
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test("重試又失敗之後，下一次啟動仍然阻擋")
    func perform_重試又失敗後再次啟動_仍然阻擋而且不匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(),
                CategoryRecord(name: "Snacks"),
                CategoryRecord(name: "Snacks"),
            ]
        )
        for _ in 1...3 {
            try await device.launch().terminate()
        }
        let retriedLaunch = await device.launch()
        _ = await retriedLaunch.perform(
            .resolveBlock(.retry, reason: .switchNotCompleted(.repeatedFailures))
        )
        let importCount = device.summaries.count
        try await retriedLaunch.terminate()

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.repeatedFailures))
        #expect(importCount == 4)
        #expect(device.summaries.count == importCount)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Opening the shared database keeps terminating the app
    /// 驗證以 SwiftData 為主而連續終止三次之後，使用者不重試時，每次啟動都阻擋，也不開啟資料庫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("連續終止後不重試，再啟動兩次都阻擋而且不開啟資料庫")
    func perform_切換前連續終止且不重試_兩次啟動都不開啟資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)

        for _ in 1...2 {
            // When
            let launch = await device.launch()

            // Then
            #expect(launch.blockReason == .openingInterrupted(canMoveAside: false))
            #expect(try Data(contentsOf: device.sharedDatabaseURL) == databaseData)
            #expect(unfinishedLaunchCount(on: device) == 3)
            #expect(try device.movedAsideDirectoryNames() == [])
            try await launch.terminate()
        }
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Opening keeps terminating the app before the switch
    // spectra-scenario: legacy-store-import / Moving aside without opening the old database
    /// 驗證開啟共用資料庫連續終止後，重試不開啟舊檔就移開它，匯入 SwiftData 的訂單並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("連續終止後重試，不開啟舊檔移開再匯入切換")
    func perform_切換前連續終止_重試不開啟舊檔移開後切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let legacyChecksum = try await device.legacyChecksum()
        let launch = await device.launch()
        let blockReason = launch.blockReason
        let dataWhileBlocked = try Data(contentsOf: device.sharedDatabaseURL)
        let namesWhileBlocked = try device.movedAsideDirectoryNames()

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .openingInterrupted(canMoveAside: false))
        )

        // Then
        let status = try await launch.sharedStatus()
        let names = try device.movedAsideDirectoryNames()
        let movedName = try #require(names.first)
        let movedDatabaseURL = device.locations.rootDirectory
            .appending(path: movedName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(blockReason == .openingInterrupted(canMoveAside: false))
        #expect(dataWhileBlocked == databaseData)
        #expect(namesWhileBlocked == [])
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(names.count == 1)
        #expect(try Data(contentsOf: movedDatabaseURL) == databaseData)
        #expect(status.orderCount == 1)
        #expect(
            status.issues.filter { $0.code == "migrationMetaLost" }.map(\.reference) == names
        )
        #expect(unfinishedLaunchCount(on: device) == 0)
        #expect(try await device.legacyChecksum() == legacyChecksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A retry is terminated
    /// 驗證重試開始之後就終止，下次啟動顯示同一個阻擋畫面，也不開啟共用資料庫
    ///
    /// - Parameter interruption: 重試之前裝置的狀況
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("重試途中終止後，下次啟動顯示同一個阻擋畫面", arguments: InterruptedRetry.allCases)
    func perform_重試途中終止_下次啟動顯示同一個畫面(
        interruption: InterruptedRetry
    ) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await interruption.prepare(device)
        try recordUnfinishedLaunches(3, on: device)
        let isRetryStarted = LockedValue(false)
        var assembly = device.makeAssembly(at: MigrationTestDevice.nextDayTime)
        assembly.makeStateStore = { directory, writerBuild in
            makeStoreTerminatedAfterSequenceWrite(
                in: directory,
                writerBuild: writerBuild,
                isTerminating: { isRetryStarted.value }
            )
        }
        let launch = await device.launch(assembly)
        let blockReason = launch.blockReason
        isRetryStarted.setValue(true)
        _ = await launch.perform(.resolveBlock(.retry, reason: interruption.blockReason))
        try await launch.terminate()

        // When
        let nextLaunch = await device.launch(
            at: MigrationTestDevice.nextDayTime.addingTimeInterval(60)
        )

        // Then
        #expect(blockReason == interruption.blockReason)
        #expect(nextLaunch.blockReason == interruption.blockReason)
        guard case .blocked(let block) = nextLaunch.status.gate else {
            Issue.record("下次啟動沒有阻擋")
            return
        }
        // 讀不到筆數代表沒有開啟共用資料庫
        #expect(block.sharedOrderCount == nil)
        #expect(unfinishedLaunchCount(on: device) == 4)
        try await nextLaunch.terminate()
        try device.remove()
    }

    /// 驗證重試時記不下要移開的目錄名，中斷的次數不歸零，下次啟動仍不開啟共用資料庫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("狀態檔寫不進去時重試不把次數歸零，下次啟動仍不開啟共用資料庫")
    func perform_重試時狀態檔寫不進去_下次啟動仍不開啟共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let isFailing = LockedValue(false)
        var assembly = device.makeAssembly(at: MigrationTestDevice.nextDayTime)
        assembly.makeStateStore = { directory, writerBuild in
            MigrationStateStoreTestSupport.makeStoreFailingStateWrite(
                in: directory,
                writerBuild: writerBuild,
                isFailing: { isFailing.value }
            )
        }
        let launch = await device.launch(assembly)
        isFailing.setValue(true)
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .openingInterrupted(canMoveAside: false))
        )
        let retriedReason = launch.blockReason
        let countAfterRetry = unfinishedLaunchCount(on: device)
        try await launch.terminate()

        // When
        let nextLaunch = await device.launch(
            at: MigrationTestDevice.nextDayTime.addingTimeInterval(60)
        )

        // Then
        #expect(retriedReason == .moveAsideUnfinished)
        #expect(countAfterRetry == 4)
        #expect(nextLaunch.blockReason == .openingInterrupted(canMoveAside: false))
        #expect(try Data(contentsOf: device.sharedDatabaseURL) == databaseData)
        #expect(try device.movedAsideDirectoryNames() == [])
        try await nextLaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A retry is terminated
    /// 驗證 SwiftData 沒有訂單而重試開啟共用資料庫的途中終止，下次啟動仍阻擋，資料庫不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("沒有訂單時重試途中終止，下次啟動仍不開啟共用資料庫", .timeLimit(.hangLimit))
    func perform_沒有訂單時重試途中終止_下次啟動仍阻擋() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try device.removeLegacyRecords(of: OrderRecord.self)
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let reached = AsyncStream<Void>.makeStream()
        let resume = AsyncStream<Void>.makeStream()
        // 前兩次讀取是阻擋之前算筆數，第三次是重試在開啟共用資料庫之前算筆數
        let database = LegacyDatabaseSpy(device.makeDatabase(), afterRead: 3) {
            reached.continuation.yield(())
            var iterator = resume.stream.makeAsyncIterator()
            _ = await iterator.next()
        }
        let launch = await device.launch(database: database)
        let reason = LaunchBlockReason.openingInterrupted(canMoveAside: true)
        async let retriedMode = launch.perform(.resolveBlock(.retry, reason: reason))
        var reachedIterator = reached.stream.makeAsyncIterator()
        _ = await reachedIterator.next()

        // When
        let nextLaunch = await device.launch()

        // Then
        #expect(nextLaunch.blockReason == reason)
        #expect(try Data(contentsOf: device.sharedDatabaseURL) == databaseData)
        #expect(try device.movedAsideDirectoryNames() == [])
        resume.continuation.yield(())
        resume.continuation.finish()
        _ = await retriedMode
        try await nextLaunch.terminate()
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Moving the shared database aside before the switch
    // spectra-scenario: legacy-store-import / Moving aside without opening the old database
    /// 驗證 SwiftData 沒有訂單而連續終止時，使用者選擇移開後不開啟舊檔就保留它，並從空白開始
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("切換前連續終止而沒有訂單，移開時不開啟舊檔，從空白開始")
    func perform_切換前連續終止且沒有訂單而移開_不開啟舊檔並從空白開始() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try device.removeLegacyRecords(of: OrderRecord.self)
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let launch = await device.launch()
        let reason = LaunchBlockReason.openingInterrupted(canMoveAside: true)
        let blockReason = launch.blockReason

        // When
        _ = await launch.perform(.resolveBlock(.moveSharedLedgerAside, reason: reason))

        // Then
        let names = try device.movedAsideDirectoryNames()
        let movedDatabaseURL = device.locations.rootDirectory
            .appending(path: try #require(names.first))
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(blockReason == reason)
        #expect(names.count == 1)
        #expect(try Data(contentsOf: movedDatabaseURL) == databaseData)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.sharedStatus().orderCount == 0)
        #expect(unfinishedLaunchCount(on: device) == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Moving aside without opening is interrupted
    /// 驗證不開啟舊檔的移開做到一半後，重試以同一個目錄名做完，只留一份舊資料
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫、移動目錄或刪除目錄失敗時丟出錯誤
    @Test("不開啟舊檔的移開做到一半，重試以同一個名稱做完")
    func perform_不開啟舊檔移開做到一半_重試做完只留一份() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        let target = device.locations.movedAsideDirectoryPrefix + "20261224T093015123Z"
        try beginMoveAside(to: target, on: device)
        try recordUnfinishedLaunches(4, on: device)
        try FileManager.default.moveItem(
            at: device.locations.sharedDatabaseDirectory,
            to: device.locations.rootDirectory.appending(path: target)
        )
        let legacyChecksum = try await device.legacyChecksum()
        let launch = await device.launch()
        let blockReason = launch.blockReason
        let hasDatabaseWhileBlocked = FileManager.default.fileExists(
            atPath: device.locations.sharedDatabaseDirectory.path
        )

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: .moveAsideUnfinished))

        // Then
        #expect(blockReason == .moveAsideUnfinished)
        #expect(!hasDatabaseWhileBlocked)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try device.movedAsideDirectoryNames() == [target])
        #expect(try await launch.sharedStatus().orderCount == 1)
        #expect(try await device.legacyChecksum() == legacyChecksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The move cannot be finished
    /// 驗證移開做不完時阻擋且不刪除任何檔案，可以改名之後重試就在同一次啟動匯入並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫、改變目錄屬性或刪除目錄失敗時丟出錯誤
    @Test("移開做不完時阻擋，重試做完後匯入並切換")
    func perform_移開做不完_重試做完後切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        let target = device.locations.movedAsideDirectoryPrefix + "20261224T093015123Z"
        try beginMoveAside(to: target, on: device)
        let path = device.locations.sharedDatabaseDirectory.path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: path)
        let launch = await device.launch()
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: path)
        let blockReason = launch.blockReason
        let namesWhileBlocked = try device.movedAsideDirectoryNames()

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: .moveAsideUnfinished))

        // Then
        #expect(blockReason == .moveAsideUnfinished)
        #expect(namesWhileBlocked == [])
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(try device.movedAsideDirectoryNames() == [target])
        #expect(try await launch.sharedStatus().orderCount == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Retrying to open the primary store
    /// 驗證已經切換而連續終止三次後阻擋，使用者重試開啟一次就進入主內容
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test("已經切換而連續終止時，重試開啟一次就進入主內容")
    func perform_切換後連續終止三次_重試進入主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        try recordUnfinishedLaunches(3, on: device)
        let launch = await device.launch(at: MigrationTestDevice.nextDayTime)
        let reason = LaunchBlockReason.sharedUnavailable(.repeatedInterruptions)
        let gate = launch.status.gate

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        let block = LaunchBlock(
            reason: reason,
            legacyStore: .retired(
                dataThrough: EpochMilliseconds(MigrationTestDevice.switchTime),
                isStored: true
            )
        )
        #expect(gate == .blocked(block))
        #expect(block.resolutions == [.retry, .moveSharedLedgerAside])
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(unfinishedLaunchCount(on: device) == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Retrying to open the primary store
    /// 驗證沒有狀態檔而連續終止時不開啟共用資料庫，重試開啟一次後依紀錄推斷主要來源
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test("沒有狀態檔而連續終止時，重試依共用資料庫的紀錄進入主內容")
    func perform_沒有狀態檔而連續終止_重試推斷後進入主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let launch = await device.launch(at: MigrationTestDevice.nextDayTime)
        let reason = LaunchBlockReason.sharedUnavailable(.repeatedInterruptions)
        let blockReason = launch.blockReason
        let dataWhileBlocked = try Data(contentsOf: device.sharedDatabaseURL)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        #expect(blockReason == reason)
        #expect(dataWhileBlocked == databaseData)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證寫不出狀態檔時阻擋而且只能重試，可以寫入之後重試就匯入並切換
    ///
    /// - Throws: 建立裝置、改變目錄權限、讀寫資料庫或刪除目錄失敗時丟出錯誤
    @Test("寫不出狀態檔時阻擋，可以寫入之後重試就切換")
    func perform_寫不出狀態檔_可以寫入之後重試就切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let root = device.locations.rootDirectory
        let legacyChecksum = try await device.legacyChecksum()
        try MigrationStateStoreTestSupport.setPermissions(0o555, at: root)
        let launch = await device.launch()
        let blockReason = launch.blockReason
        try MigrationStateStoreTestSupport.setPermissions(0o755, at: root)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: .stateFileUnwritable))

        // Then
        #expect(blockReason == .stateFileUnwritable)
        #expect(blockReason?.resolutions == [.retry])
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.sharedChecksum() == legacyChecksum)
        #expect(try await device.legacyChecksum() == legacyChecksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證開啟之後的檢查途中，序號檔已經計入這次啟動；得出結果才歸零
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_檢查途中_這次啟動已經計入次數() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        let sequenceFileURL = MigrationStateStoreTestSupport.sequenceFileURL(
            in: device.locations.rootDirectory
        )
        let countDuringCheck = LockedValue<Int?>(nil)
        let database = LegacyDatabaseSpy(device.makeDatabase(), afterRead: 1) {
            let object = try? MigrationStateStoreTestSupport.readObject(at: sequenceFileURL)
            let count = object?["unfinishedLaunchCount"] as? Int
            countDuringCheck.setValue(count)
        }

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.nextDayTime, database: database)
        )

        // Then
        #expect(launch.status.gate == .ready)
        #expect(countDuringCheck.value == 1)
        #expect(unfinishedLaunchCount(on: device) == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔由較新的版本寫入時，從第一個畫面就阻擋，而且不寫入任何檔案
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔由較新的版本寫入_阻擋且不寫檔() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        let root = device.locations.rootDirectory
        let stateFileData = Data(#"{"schemaVersion": 2, "primaryStore": "remote"}"#.utf8)
        try stateFileData.write(to: MigrationStateStoreTestSupport.stateFileURL(in: root))
        try MigrationStateStoreTestSupport.writeSequences(
            MigrationSequences(writeIntent: 3, secondaryApplied: 3),
            in: root
        )
        let sequenceFileURL = MigrationStateStoreTestSupport.sequenceFileURL(in: root)
        let sequenceFileData = try Data(contentsOf: sequenceFileURL)
        let filePaths = try device.filePaths()
        let assembly = device.makeAssembly()

        // When
        let launch = await device.launch(assembly)
        let mode = await launch.perform(.cleanUpAfterLaunch)

        // Then
        let initialGate = assembly.makeOperations().launch.initialGate
        #expect(initialGate == .blocked(LaunchBlock(reason: .newerState)))
        #expect(launch.blockReason == .newerState)
        #expect(mode == .needsAttention(.newerStateFile))
        #expect(device.stateFileData == stateFileData)
        #expect(try Data(contentsOf: sequenceFileURL) == sequenceFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension LaunchPreparationTests {

    /// 計入幾次在開啟共用資料庫時終止的啟動
    ///
    /// - Parameters:
    ///   - count: 終止的次數
    ///   - device: 執行的裝置
    /// - Throws: 寫檔失敗時丟出錯誤
    func recordUnfinishedLaunches(_ count: Int, on device: MigrationTestDevice) throws {
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: MigrationTestDevice.appVersion
        )
        for _ in 1...count {
            try store.recordUnfinishedLaunch()
        }
    }

    /// 記下要移開到哪個目錄，模擬移開做到一半就終止
    ///
    /// - Parameters:
    ///   - directoryName: 移開後的目錄名
    ///   - device: 執行的裝置
    /// - Throws: 寫檔失敗時丟出錯誤
    func beginMoveAside(to directoryName: String, on device: MigrationTestDevice) throws {
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: MigrationTestDevice.appVersion
        )
        try store.beginMoveAside(to: directoryName, isConfirmed: false)
    }

    /// 讀出檔案裡沒有做完準備的啟動次數
    ///
    /// - Parameter device: 要讀的裝置
    /// - Returns: 次數，沒有序號檔時是 0
    func unfinishedLaunchCount(on device: MigrationTestDevice) -> Int {
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "reader"
        )
        return store.sequences?.unfinishedLaunchCount ?? 0
    }

    /// 建立輪到要終止的動作時，只記得下一次啟動次數、之後什麼都寫不進去的儲存；
    /// 留在檔案裡的內容和記下次數後立刻終止相同
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    ///   - isTerminating: 是否已經輪到要終止的動作
    /// - Returns: 讀取過該目錄的儲存
    func makeStoreTerminatedAfterSequenceWrite(
        in directory: URL,
        writerBuild: String,
        isTerminating: @escaping @Sendable () -> Bool
    ) -> MigrationStateStore {
        let isTerminated = Mutex(false)
        let sequenceFileURL = MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                guard !isTerminated.withLock({ $0 }) else {
                    throw MigrationStateStoreTestSupport.WriteFailure()
                }
                try data.write(to: url, options: .atomic)
                if isTerminating(), url == sequenceFileURL {
                    isTerminated.withLock { $0 = true }
                }
            },
            removeFile: { url in
                guard !isTerminated.withLock({ $0 }) else {
                    throw MigrationStateStoreTestSupport.WriteFailure()
                }
                try FileManager.default.removeItem(at: url)
            }
        )
    }
}
