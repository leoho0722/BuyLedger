//
//  LaunchPreparationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// 主內容出現之前的準備：開啟資料庫時連續終止、較新的狀態檔，以及共用資料庫版本停在阻擋畫面之後的重試
struct LaunchPreparationTests {

    // MARK: - Tests

    // spectra-scenario: shadow-dual-write / Opening the shared database keeps terminating the app
    /// 驗證 SwiftData 為主而連續三次在開啟時終止後，接下來兩次啟動都不碰共用資料庫就顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData為主而連續終止三次_之後兩次啟動都不開啟資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.damageSharedDatabase()
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)

        for _ in 1...2 {
            // When
            let launch = await device.launch(device.makeAssembly())
            let mode = await launch.perform(.importLegacyStore)

            // Then
            #expect(launch.gates == [.checking, .ready])
            #expect(launch.preparedMode == .needsAttention(.repeatedInterruptions))
            #expect(mode == .needsAttention(.repeatedInterruptions))
            #expect(try unfinishedLaunchCount(on: device) == 3)
            #expect(try Data(contentsOf: device.sharedDatabaseURL) == databaseData)
            #expect(try device.movedAsideDirectoryNames() == [])
            #expect(launch.operations.stateStore.sequences?.keepsLedgerOnRebuild == false)
            try await launch.terminate()
        }
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Opening the shared database keeps terminating the app
    /// 驗證共用資料庫為主而連續終止三次時顯示阻擋畫面，使用者重試就重新計次並寫回
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫為主而連續終止三次_重試後寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        try recordUnfinishedLaunches(3, on: device)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let block = launch.status.gate
        let reason = LaunchBlockReason.sharedUnavailable(.repeatedInterruptions)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        #expect(block == .blocked(LaunchBlock(reason: reason, legacyOrderCount: 1)))
        #expect(launch.status.gate == .ready)
        #expect(try unfinishedLaunchCount(on: device) == 0)
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "A0002"])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Opening the shared database keeps terminating the app
    /// 驗證連續終止後選擇以現有的資料繼續時，這次不碰共用資料庫，下次啟動才移開
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續終止後以現有的資料繼續_下次啟動才移開() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        try recordUnfinishedLaunches(3, on: device)
        let firstLaunch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        _ = await firstLaunch.perform(
            .resolveBlock(
                .continueWithLegacyStore,
                reason: .sharedUnavailable(.repeatedInterruptions)
            )
        )
        let gate = firstLaunch.status.gate
        let importedMode = await firstLaunch.perform(.importLegacyStore)
        let namesInFirstLaunch = try device.movedAsideDirectoryNames()
        try await firstLaunch.terminate()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(60))
        )

        // Then
        #expect(gate == .ready)
        #expect(importedMode == .needsAttention(.moveAsideUnfinished))
        #expect(namesInFirstLaunch == [])
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .notImported)
        #expect(
            try device.movedAsideDirectoryNames()
                == ["BuyLedger-shared-retired-20261225T093015123Z"]
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The migration state file cannot be read
    /// 驗證狀態檔恢復可以讀取之後，使用者重試就顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔恢復可以讀取_重試後顯示主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let stateFileURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        try MigrationStateStoreTestSupport.setPermissions(0o000, at: stateFileURL)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let reason = launch.blockReason
        try MigrationStateStoreTestSupport.setPermissions(0o644, at: stateFileURL)

        // When
        let mode = await launch.perform(.resolveBlock(.retry, reason: .stateFileUnavailable))

        // Then
        #expect(reason == .stateFileUnavailable)
        #expect(launch.status.gate == .ready)
        #expect(mode == .imported)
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
            let launch = await device.launchSharedBuild()
            reasons.append(launch.blockReason)
            try await launch.terminate()
        }
        let launch = await device.launchSharedBuild()
        let automaticReason = launch.blockReason
        let automaticSummaryCount = device.summaries.count
        let legacyChecksum = try await device.legacyChecksum()

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedFailures))
        )
        let failedRetryReason = launch.blockReason
        let failedRetrySummaryCount = device.summaries.count
        let checksumAfterFailedRetry = try await device.legacyChecksum()
        try device.removeLegacyRecords(of: CategoryRecord.self)
        try device.insert([CategoryRecord(name: "Snacks")])
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedFailures))
        )

        // Then
        #expect(
            reasons == [
                .switchAborted(.switchAborted),
                .switchAborted(.switchAborted),
                .switchAborted(.repeatedFailures),
            ]
        )
        #expect(automaticReason == .switchAborted(.repeatedFailures))
        #expect(automaticSummaryCount == 3)
        #expect(failedRetryReason == .switchAborted(.repeatedFailures))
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
            try await device.launchSharedBuild().terminate()
        }
        let retriedLaunch = await device.launchSharedBuild()
        _ = await retriedLaunch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedFailures))
        )
        let importCount = device.summaries.count
        try await retriedLaunch.terminate()

        // When
        let launch = await device.launchSharedBuild()

        // Then
        #expect(launch.blockReason == .switchAborted(.repeatedFailures))
        #expect(importCount == 4)
        #expect(device.summaries.count == importCount)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Opening the shared database keeps terminating a build that uses it
    /// 驗證以 SwiftData 為主而連續終止三次之後，以共用資料庫為主的版本不重試時，每次啟動都阻擋，也不開啟資料庫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("連續終止後不重試，再啟動兩次都阻擋而且不開啟資料庫")
    func perform_切換前連續終止且不重試_兩次啟動都不開啟資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)

        for _ in 1...2 {
            // When
            let launch = await device.launchSharedBuild()

            // Then
            #expect(launch.blockReason == .switchAborted(.repeatedInterruptions))
            #expect(try Data(contentsOf: device.sharedDatabaseURL) == databaseData)
            #expect(try unfinishedLaunchCount(on: device) == 3)
            #expect(try device.movedAsideDirectoryNames() == [])
            try await launch.terminate()
        }
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Opening the shared database keeps terminating the app
    // spectra-scenario: legacy-store-import / Moving aside without opening the old database
    /// 驗證開啟共用資料庫連續終止後，重試不開啟舊檔就移開它，匯入 SwiftData 的訂單並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("連續終止後重試，不開啟舊檔移開再匯入切換")
    func perform_切換前連續終止_重試不開啟舊檔移開後切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.setSharedMeta("shadowCheckCount", to: "30")
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let legacyChecksum = try await device.legacyChecksum()
        let launch = await device.launchSharedBuild()
        let blockReason = launch.blockReason
        let dataWhileBlocked = try Data(contentsOf: device.sharedDatabaseURL)
        let namesWhileBlocked = try device.movedAsideDirectoryNames()

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedInterruptions))
        )

        // Then
        let status = try await launch.sharedStatus()
        let names = try device.movedAsideDirectoryNames()
        let movedName = try #require(names.first)
        let movedDatabaseURL = device.locations.rootDirectory
            .appending(path: movedName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(blockReason == .switchAborted(.repeatedInterruptions))
        #expect(dataWhileBlocked == databaseData)
        #expect(namesWhileBlocked == [])
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(names.count == 1)
        #expect(try Data(contentsOf: movedDatabaseURL) == databaseData)
        #expect(status.orderCount == 1)
        #expect(status.shadow.checkCount < 30)
        #expect(
            status.issues.filter { $0.code == "migrationMetaLost" }.map(\.reference) == names
        )
        #expect(try unfinishedLaunchCount(on: device) == 0)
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
        let isRetryStarted = LockIsolated(false)
        var assembly = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared
        )
        assembly.makeStateStore = { directory, writerBuild in
            MigrationStateStoreTestSupport.makeStoreTerminatedAfterSequenceWrite(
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
        let nextLaunch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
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
        #expect(try unfinishedLaunchCount(on: device) == 4)
        try await nextLaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Opening the shared database keeps terminating the app
    /// 驗證重試時記不下要移開的目錄名，中斷的次數不歸零，下次啟動仍不開啟共用資料庫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("狀態檔寫不進去時重試不把次數歸零，下次啟動仍不開啟共用資料庫")
    func perform_重試時狀態檔寫不進去_下次啟動仍不開啟共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let isFailing = LockIsolated(false)
        var assembly = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared
        )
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
            .resolveBlock(.retry, reason: .switchAborted(.repeatedInterruptions))
        )
        let retriedReason = launch.blockReason
        let countAfterRetry = try unfinishedLaunchCount(on: device)
        try await launch.terminate()

        // When
        let nextLaunch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )

        // Then
        #expect(retriedReason == .switchAborted(.moveAsideUnfinished))
        #expect(countAfterRetry == 4)
        #expect(nextLaunch.blockReason == .switchAborted(.repeatedInterruptions))
        #expect(try Data(contentsOf: device.sharedDatabaseURL) == databaseData)
        #expect(try device.movedAsideDirectoryNames() == [])
        try await nextLaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A retry is terminated
    /// 驗證 SwiftData 沒有訂單而重試開啟共用資料庫的途中終止，下次啟動仍阻擋，資料庫不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("沒有訂單時重試途中終止，下次啟動仍不開啟共用資料庫", .timeLimit(.minutes(1)))
    func perform_沒有訂單時重試途中終止_下次啟動仍阻擋() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.removeLegacyRecords(of: OrderRecord.self)
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let reached = AsyncStream<Void>.makeStream()
        let resume = AsyncStream<Void>.makeStream()
        // 前兩次讀取是阻擋之前算筆數，第三次是重試在開啟共用資料庫之前算筆數
        let database = LegacyDatabaseSpy(
            device.makeDatabase(),
            observedRead: 3,
            afterRead: {
                reached.continuation.yield(())
                var iterator = resume.stream.makeAsyncIterator()
                _ = await iterator.next()
            }
        )
        let launch = await device.launchSharedBuild(database: database)
        let reason = LaunchBlockReason.switchAborted(.repeatedInterruptions)
        async let retriedMode = launch.perform(.resolveBlock(.retry, reason: reason))
        var reachedIterator = reached.stream.makeAsyncIterator()
        _ = await reachedIterator.next()

        // When
        let nextLaunch = await device.launchSharedBuild()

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

    // spectra-scenario: legacy-store-import / Moving aside without opening is interrupted
    /// 驗證不開啟舊檔的移開做到一半後，重試以同一個目錄名做完，只留一份舊資料
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫、移動目錄或刪除目錄失敗時丟出錯誤
    @Test("不開啟舊檔的移開做到一半，重試以同一個名稱做完")
    func perform_不開啟舊檔移開做到一半_重試做完只留一份() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let target = device.locations.movedAsideDirectoryPrefix + "20261224T093015123Z"
        try beginMoveAside(to: target, on: device)
        try recordUnfinishedLaunches(4, on: device)
        try FileManager.default.moveItem(
            at: device.locations.sharedDatabaseDirectory,
            to: device.locations.rootDirectory.appending(path: target)
        )
        let legacyChecksum = try await device.legacyChecksum()
        let launch = await device.launchSharedBuild()
        let blockReason = launch.blockReason
        let hasDatabaseWhileBlocked = FileManager.default.fileExists(
            atPath: device.locations.sharedDatabaseDirectory.path
        )

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedInterruptions))
        )

        // Then
        #expect(blockReason == .switchAborted(.repeatedInterruptions))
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
        try await device.launchAfterImport().terminate()
        let target = device.locations.movedAsideDirectoryPrefix + "20261224T093015123Z"
        try beginMoveAside(to: target, on: device)
        let path = device.locations.sharedDatabaseDirectory.path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: path)
        let launch = await device.launchSharedBuild()
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: path)
        let blockReason = launch.blockReason
        let namesWhileBlocked = try device.movedAsideDirectoryNames()

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.moveAsideUnfinished))
        )

        // Then
        #expect(blockReason == .switchAborted(.moveAsideUnfinished))
        #expect(namesWhileBlocked == [])
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(try device.movedAsideDirectoryNames() == [target])
        #expect(try await launch.sharedStatus().orderCount == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Retrying to open the primary store
    /// 驗證共用資料庫版本連續終止三次後阻擋，使用者重試開啟一次就進入主內容
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test("已經切換而連續終止時，重試開啟一次就進入主內容")
    func perform_切換後連續終止三次_重試進入主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        try recordUnfinishedLaunches(3, on: device)
        let launch = await device.launchSharedBuild(at: MigrationTestDevice.landingTime)
        let blockReason = launch.blockReason

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .sharedUnavailable(.repeatedInterruptions))
        )

        // Then
        #expect(blockReason == .sharedUnavailable(.repeatedInterruptions))
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(try unfinishedLaunchCount(on: device) == 0)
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
        try await device.switchToSharedStore()
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let launch = await device.launchSharedBuild(at: MigrationTestDevice.landingTime)
        let blockReason = launch.blockReason
        let dataWhileBlocked = try Data(contentsOf: device.sharedDatabaseURL)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: .stateFileUnavailable))

        // Then
        #expect(blockReason == .stateFileUnavailable)
        #expect(dataWhileBlocked == databaseData)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The migration state file cannot be written
    // spectra-scenario: primary-store-switch / The user continues with the data on this device
    /// 驗證寫不出狀態檔時阻擋，使用者選擇以這台裝置上的資料繼續後匯入並切換
    ///
    /// - Throws: 建立裝置、改變目錄權限、讀寫資料庫或刪除目錄失敗時丟出錯誤
    @Test("寫不出狀態檔時阻擋，以裝置上的資料繼續後切換")
    func perform_寫不出狀態檔_以裝置上的資料繼續後切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let root = device.locations.rootDirectory
        let legacyChecksum = try await device.legacyChecksum()
        try MigrationStateStoreTestSupport.setPermissions(0o555, at: root)
        let launch = await device.launchSharedBuild()
        let blockReason = launch.blockReason
        try MigrationStateStoreTestSupport.setPermissions(0o755, at: root)

        // When
        _ = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .stateFileUnavailable)
        )

        // Then
        #expect(blockReason == .stateFileUnavailable)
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
        try await device.switchToSharedStore { orders in
            try await orders.removeOrder("A0001")
        }
        let sequenceFileURL = MigrationStateStoreTestSupport.sequenceFileURL(
            in: device.locations.rootDirectory
        )
        let countDuringCheck = LockIsolated<Int?>(nil)
        let database = LegacyDatabaseSpy(
            device.makeDatabase(),
            afterRead: {
                let object = try? MigrationStateStoreTestSupport.readObject(at: sequenceFileURL)
                let count = object?["unfinishedLaunchCount"] as? Int
                countDuringCheck.setValue(count)
            }
        )

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime, database: database)
        )

        // Then
        #expect(launch.blockReason == .sharedUnavailable(.ordersMissing))
        #expect(countDuringCheck.value == 1)
        #expect(try unfinishedLaunchCount(on: device) == 0)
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
        try await device.launchAfterImport().terminate()
        let root = device.locations.rootDirectory
        let stateFileData = Data(#"{"schemaVersion": 2, "primaryStore": "remote"}"#.utf8)
        try stateFileData.write(to: MigrationStateStoreTestSupport.stateFileURL(in: root))
        let sequenceFileURL = MigrationStateStoreTestSupport.sequenceFileURL(in: root)
        let sequenceFileData = try Data(contentsOf: sequenceFileURL)
        let filePaths = try device.filePaths()
        let assembly = device.makeAssembly()

        // When
        let launch = await device.launch(assembly)
        let mode = await launch.perform(.importLegacyStore)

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
            writerBuild: "2.7.0 (1)"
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
            writerBuild: "2.7.0 (1)"
        )
        try store.beginMoveAside(to: directoryName, landedAt: nil)
    }

    /// 讀出檔案裡沒有做完準備的啟動次數
    ///
    /// - Parameter device: 要讀的裝置
    /// - Returns: 次數
    /// - Throws: 沒有序號檔時由 `#require` 丟出
    func unfinishedLaunchCount(on device: MigrationTestDevice) throws -> Int {
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "reader"
        )
        return try #require(store.sequences).unfinishedLaunchCount
    }
}
