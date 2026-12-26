//
//  MigrationMoveAsideTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// 移開共用資料庫的單元測試，使用真正的共用資料庫與狀態檔
struct MigrationMoveAsideTests {

    // spectra-scenario: legacy-store-import / The move is interrupted between any two steps
    /// 驗證移開做到任何一步就中斷，下次啟動都在匯入之前做完，結果相同
    ///
    /// - Parameter step: 中斷之前完成的最後一步
    /// - Throws: 建立裝置、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: MoveAsideStep.allCases)
    func perform_移開做到一半中斷_下次啟動做完並重新匯入(step: MoveAsideStep) async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [Data([1])])]
        )
        let checksum = try self.checksum(of: device)
        try await importWithRecordedIssue(on: device)
        try await moveAside(on: device, until: step)

        // When
        let launch = await device.launch(device.makeAssembly())
        let mode = await launch.perform(.importLegacyStore)

        // Then
        let status = try #require(await launch.operations.ledger.status())
        #expect(launch.preparedMode == .notImported)
        #expect(mode == .imported)
        #expect(status.issues.filter { $0.code == "migrationStateMissing" }.count == 1)
        #expect(status.recordCounts[.order] == 1)
        #expect(try device.movedAsideDirectoryNames() == [targetName])
        #expect(try movedAsideContentNames(on: device) == ["BuyLedger-shared.db", "OrderPhotos"])
        #expect(
            device.stateAccess == .established(
                MigrationState(
                    primaryStore: .swiftData,
                    writerBuild: "2.7.0 (1)",
                    hasUnlandedSharedData: false
                )
            )
        )
        #expect(try self.checksum(of: device) == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The shared database cannot be opened
    /// 驗證以 SwiftData 為主而共用資料庫打不開時，啟動時移開並建立新的資料庫，之後重新匯入
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫打不開_啟動時移開並重新匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launch(device.makeAssembly())
        #expect(await firstLaunch.perform(.importLegacyStore) == .imported)
        try await firstLaunch.terminate()
        try device.damageSharedDatabase()
        let damagedData = try Data(contentsOf: device.sharedDatabaseURL)

        // When
        let launch = await device.launch(device.makeAssembly())
        let hasNewDatabase = FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path)
        let mode = await launch.perform(.importLegacyStore)

        // Then
        let status = try #require(await launch.operations.ledger.status())
        #expect(launch.preparedMode == .notImported)
        #expect(hasNewDatabase)
        #expect(mode == .imported)
        #expect(status.issues.map(\.code) == ["migrationMetaLost"])
        #expect(try device.movedAsideDirectoryNames() == [targetName])
        let movedAsideURL = device.locations.rootDirectory
            .appending(path: targetName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(try Data(contentsOf: movedAsideURL) == damagedData)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔改不了時不移開共用資料庫，否則下次會分不出新建立的空資料庫
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔改不了_不移開共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.damageSharedDatabase()
        let damagedData = try Data(contentsOf: device.sharedDatabaseURL)
        // 只鎖住狀態檔，目錄仍然可以改名
        let stateFilePath = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        ).path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: stateFilePath)

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: stateFilePath)
        #expect(launch.status.gate == .ready)
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(try Data(contentsOf: device.sharedDatabaseURL) == damagedData)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The state file is missing and the shared database cannot be opened
    /// 驗證沒有狀態檔而共用資料庫打不開時，無法確認哪一邊為主，不移開也不匯入
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有狀態檔且共用資料庫打不開_不移開也不匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try device.damageSharedDatabase()
        let damagedData = try Data(contentsOf: device.sharedDatabaseURL)

        // When
        let launch = await device.launch(device.makeAssembly())
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(launch.preparedMode == .needsAttention(.sharedStoreIsPrimary))
        #expect(mode == .needsAttention(.sharedStoreIsPrimary))
        #expect(try device.movedAsideDirectoryNames().isEmpty)
        #expect(try Data(contentsOf: device.sharedDatabaseURL) == damagedData)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證已經保留三份時不再自動移開，使用者重新檢查才再移開一次並匯入
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_已保留三份_重新檢查才再移開() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launch(device.makeAssembly())
        try await firstLaunch.terminate()
        let existingNames = try device.makeMovedAsideDirectories(count: 3)
        try device.damageSharedDatabase()

        // When
        let launch = await device.launch(device.makeAssembly())
        let automaticMode = await launch.perform(.importLegacyStore)
        let namesBeforeRecheck = try device.movedAsideDirectoryNames()
        let recheckedMode = await launch.perform(.recheck)

        // Then
        #expect(launch.preparedMode == .needsAttention(.tooManyMovedAsideCopies))
        #expect(automaticMode == .needsAttention(.tooManyMovedAsideCopies))
        #expect(namesBeforeRecheck == existingNames)
        #expect(recheckedMode == .imported)
        #expect(try device.movedAsideDirectoryNames() == existingNames + [targetName])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Re-check with an open but unreadable shared database
    /// 驗證共用資料庫打得開卻讀不出狀態、又已經保留三份時，重新檢查只記下要移開，下次啟動移開並匯入
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_已保留三份而讀不出狀態_重新檢查後下次啟動移開() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launch(device.makeAssembly())
        #expect(await firstLaunch.perform(.importLegacyStore) == .imported)
        try await firstLaunch.terminate()
        let existingNames = try device.makeMovedAsideDirectories(count: 3)
        try device.makeSharedStatusUnreadable()
        let blockedLaunch = await device.launch(device.makeAssembly())

        // When
        let recheckedMode = await blockedLaunch.perform(.recheck)
        let namesAfterRecheck = try device.movedAsideDirectoryNames()
        try await blockedLaunch.terminate()
        let launch = await device.launch(device.makeAssembly())
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(blockedLaunch.preparedMode == .needsAttention(.tooManyMovedAsideCopies))
        #expect(recheckedMode == .needsAttention(.moveAsideUnfinished))
        #expect(namesAfterRecheck == existingNames)
        #expect(launch.preparedMode == .notImported)
        #expect(mode == .imported)
        #expect(try device.movedAsideDirectoryNames() == existingNames + [targetName])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / A move of the shared database did not finish
    /// 驗證移開做不完時不開始匯入，狀態頁不說成沒有問題，排除原因後的下次啟動做完
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_移開做不完_下次啟動再接著做() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await importWithRecordedIssue(on: device)
        try await moveAside(on: device, until: .directoryRenamed)
        // 共用資料庫目錄的位置有一個檔案，新的資料庫就建立不起來
        try Data().write(to: device.locations.sharedDatabaseDirectory)

        // When
        let blockedLaunch = await device.launch(device.makeAssembly())
        let blockedMode = await blockedLaunch.perform(.importLegacyStore)
        _ = await blockedLaunch.perform(.refreshReport)
        let statusPage = MigrationStatusFeature.State(
            mode: blockedLaunch.status.mode,
            report: blockedLaunch.status.report
        )
        try await blockedLaunch.terminate()
        try FileManager.default.removeItem(at: device.locations.sharedDatabaseDirectory)
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(blockedLaunch.preparedMode == .needsAttention(.moveAsideUnfinished))
        #expect(blockedMode == .needsAttention(.moveAsideUnfinished))
        #expect(statusPage.report != nil)
        #expect(statusPage.issuesContent == .unavailable)
        #expect(device.summaries.count == 1)
        #expect(launch.preparedMode == .notImported)
        #expect(try device.movedAsideDirectoryNames() == [targetName])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫已經存在而狀態檔不見時，記錄一筆狀態檔遺失並重新寫出狀態檔
    ///
    /// - Throws: 建立裝置、刪除狀態檔或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔遺失_重新寫出並記錄一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launch(device.makeAssembly())
        #expect(await firstLaunch.perform(.importLegacyStore) == .imported)
        try await firstLaunch.terminate()
        let stateURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        try FileManager.default.removeItem(at: stateURL)

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let status = try #require(await launch.operations.ledger.status())
        let expectedIssue = MigrationIssue(
            code: "migrationStateMissing",
            entity: "",
            reference: "",
            detail: ""
        )
        #expect(launch.preparedMode == .imported)
        #expect(status.issues == [expectedIssue])
        #expect(FileManager.default.fileExists(atPath: stateURL.path))
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔遺失又寫不出來時，仍然先記錄狀態檔遺失
    ///
    /// - Throws: 建立裝置、刪除狀態檔、修改權限或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔遺失且寫不出來_仍然記錄狀態檔遺失() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launch(device.makeAssembly())
        #expect(await firstLaunch.perform(.importLegacyStore) == .imported)
        try await firstLaunch.terminate()
        let directory = device.locations.rootDirectory
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        // 目錄不能新增檔案，共用資料庫在下一層，仍然可以寫入
        try MigrationStateStoreTestSupport.setPermissions(0o555, at: directory)

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        try MigrationStateStoreTestSupport.setPermissions(0o755, at: directory)
        let status = try #require(await launch.operations.ledger.status())
        #expect(launch.preparedMode == .needsAttention(.stateFileUnavailable))
        #expect(status.issues.map(\.code) == ["migrationStateMissing"])
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Nested Types

extension MigrationMoveAsideTests {

    /// 移開共用資料庫的步驟
    enum MoveAsideStep: CaseIterable, Sendable {

        /// 目標的目錄名寫進狀態檔
        case stateRecorded

        /// 共用資料庫的目錄改名
        case directoryRenamed

        /// 建立新的資料庫並複製遷移狀態
        case stateCopied
    }
}

// MARK: - Private Method

private extension MigrationMoveAsideTests {

    /// 移開後的目錄名，時間取自測試裝置的啟動時間
    var targetName: String {
        "BuyLedger-shared-retired-20261224T093015123Z"
    }

    /// 計算 SwiftData 帳本的 checksum，包含照片
    ///
    /// - Parameter device: SwiftData 所在的裝置
    /// - Returns: 整個帳本的 checksum
    /// - Throws: 讀取失敗時丟出錯誤
    func checksum(of device: MigrationTestDevice) throws -> String {
        let snapshot = try LegacyLedgerSnapshot(includingPhotoHashesIn: device.container)
        return LedgerDatasetChecksum(snapshot: snapshot).report().checksum
    }

    /// 完成一次匯入，並在共用資料庫記錄一筆問題
    ///
    /// - Parameter device: 要匯入的裝置
    /// - Throws: 關閉共用資料庫失敗時丟出錯誤
    func importWithRecordedIssue(on device: MigrationTestDevice) async throws {
        let launch = await device.launch(device.makeAssembly())
        #expect(await launch.perform(.importLegacyStore) == .imported)
        await launch.operations.ledger.recordIssue(MigrationIssue(.migrationStateMissing))
        try await launch.terminate()
    }

    /// 移開共用資料庫，做完指定的步驟就結束
    ///
    /// - Parameters:
    ///   - device: 要移開共用資料庫的裝置
    ///   - step: 最後完成的步驟
    /// - Throws: 寫狀態檔、改名或使用共用資料庫失敗時丟出錯誤
    func moveAside(on device: MigrationTestDevice, until step: MoveAsideStep) async throws {
        let operations = device.makeAssembly().makeOperations()
        try operations.stateStore.beginMoveAside(to: targetName, landedAt: nil)
        switch step {
        case .stateRecorded:
            break

        case .directoryRenamed:
            try FileManager.default.moveItem(
                at: device.locations.sharedDatabaseDirectory,
                to: device.locations.rootDirectory.appending(path: targetName)
            )

        case .stateCopied:
            #expect(await operations.ledger.moveAside(to: targetName))
        }
        try await operations.ledger.environment.object.close()
    }

    /// 列出被移開的共用資料庫裡的檔案
    ///
    /// - Parameter device: 移開過共用資料庫的裝置
    /// - Returns: 資料庫與照片目錄的名稱，不含資料庫的附屬檔案
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func movedAsideContentNames(on device: MigrationTestDevice) throws -> [String] {
        try device.entryNames(in: device.locations.rootDirectory.appending(path: targetName))
            .filter { !$0.hasSuffix("-wal") && !$0.hasSuffix("-shm") }
    }
}
