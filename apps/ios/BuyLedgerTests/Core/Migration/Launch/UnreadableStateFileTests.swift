//
//  UnreadableStateFileTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// 狀態檔存在但讀不到時，由使用者確認才依這台裝置的資料繼續的單元測試，使用真正的兩個資料庫與狀態檔
struct UnreadableStateFileTests {

    // MARK: - Properties

    /// 隔天啟動時，讀不到的狀態檔改名保留的名稱
    private let retainedFileName = "BuyLedger-migration-state-unreadable-20261225T093015123Z.json"

    // spectra-scenario: primary-store-switch / The migration state file cannot be read on a retired device
    // spectra-scenario: legacy-store-import / The state file exists but cannot be read
    /// 驗證退役裝置讀得到共用資料庫的紀錄時，確認之前不改變任何檔案；確認之後由紀錄重建狀態檔，顯示共用資料庫的訂單，
    /// 不開啟 SwiftData
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_退役裝置的狀態檔讀不到_確認後由共用資料庫的紀錄重建() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger { orders in
            try await orders.putOrder(.fixture(id: "B0001"))
        }
        let state = try #require(device.state)
        try replaceStateFileWithUnreadableOne(on: device)
        let filePaths = try device.filePaths()
        let launch = await device.launchNextDay()
        let gate = launch.status.gate
        let filePathsWhileBlocked = try device.filePaths()

        // When
        let mode = await launch.perform(
            .resolveBlock(
                .continueWithLocalData,
                reason: .stateFileUnreadable(canRebuildFromLedger: true)
            )
        )

        // Then
        let block = LaunchBlock(
            reason: .stateFileUnreadable(canRebuildFromLedger: true),
            legacyStore: .retired(
                dataThrough: EpochMilliseconds(MigrationTestDevice.switchTime),
                isStored: true
            ),
            sharedOrderCount: 2
        )
        #expect(gate == .blocked(block))
        #expect(block.resolutions == [.retry, .continueWithLocalData])
        #expect(filePathsWhileBlocked == filePaths)
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.switchedAt == state.switchedAt)
        #expect(device.state?.retirement == state.retirement)
        #expect(try rootEntryNames(of: device).contains(retainedFileName))
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == ["A0001", "B0001"])
        #expect(device.summaries.count == 1)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The user continues with the data on this device
    /// 驗證沒有切換也沒有退役的裝置確認之後，同一次啟動移開共用資料庫保留、匯入 300 筆訂單並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有切換過的狀態檔讀不到_確認後保留共用資料庫並匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: (1...300).map {
                MigrationTestDevice.makeOrderRecord(id: "A" + String($0 + 1_000))
            }
        )
        try await device.importLegacyStore()
        try replaceStateFileWithUnreadableOne(on: device)
        let checksum = try await device.legacyChecksum()
        let launch = await device.launchNextDay()
        let blockReason = launch.blockReason
        let countWhileBlocked = device.summaries.count

        // When
        _ = await launch.perform(
            .resolveBlock(
                .continueWithLocalData,
                reason: .stateFileUnreadable(canRebuildFromLedger: false)
            )
        )

        // Then
        #expect(blockReason == .stateFileUnreadable(canRebuildFromLedger: false))
        #expect(countWhileBlocked == 1)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(
            try device.movedAsideDirectoryNames()
                == ["BuyLedger-shared-retired-20261225T093015123Z"]
        )
        #expect(try rootEntryNames(of: device).contains(retainedFileName))
        #expect(try await launch.orders.fetchOrders().count == 300)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Neither record can be read
    /// 驗證狀態檔與共用資料庫都讀不到時，確認之前不匯入也不改變檔案，也不開啟 SwiftData；確認之後兩者都保留，再匯入並切換
    ///
    /// - Parameter isSwitched: 裝置之前是否切換過
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_狀態檔與共用資料庫都讀不到_確認後才匯入(isSwitched: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        if isSwitched {
            try await device.switchToSharedLedger()
        } else {
            try await device.importLegacyStore()
        }
        try SharedLedgerDamage.fileTruncated.apply(to: device)
        try replaceStateFileWithUnreadableOne(on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let filePaths = try device.filePaths()
        let reason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: false)
        let launch = await device.launchNextDay()
        let gate = launch.status.gate
        let filePathsWhileBlocked = try device.filePaths()
        let openingsWhileBlocked = device.legacyStoreOpenings.last
        let countWhileBlocked = device.summaries.count

        // When
        _ = await launch.perform(.resolveBlock(.continueWithLocalData, reason: reason))

        // Then
        let movedName = try #require(try device.movedAsideDirectoryNames().first)
        let movedDatabaseURL = device.locations.rootDirectory
            .appending(path: movedName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(
            gate == .blocked(
                LaunchBlock(reason: reason, legacyStore: .pending(orderCount: nil))
            )
        )
        #expect(filePathsWhileBlocked == filePaths)
        #expect(openingsWhileBlocked == 0)
        #expect(countWhileBlocked == 1)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(try Data(contentsOf: movedDatabaseURL) == databaseData)
        #expect(try rootEntryNames(of: device).contains(retainedFileName))
        #expect(try await launch.orders.fetchOrders().map(\.id) == ["A0001"])
        #expect(device.legacyStoreOpenings.last == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Continuing while only the shared database has orders
    /// 驗證只有共用資料庫有訂單時，確認之後不移開它，由使用者選擇要不要還原；選擇之前不匯入
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_只有共用資料庫有訂單_確認後由使用者選擇() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try device.removeLegacyRecords(of: OrderRecord.self)
        try replaceStateFileWithUnreadableOne(on: device)
        let reason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: false)
        let launch = await device.launchNextDay()
        let blockReason = launch.blockReason

        // When
        _ = await launch.perform(.resolveBlock(.continueWithLocalData, reason: reason))

        // Then
        #expect(blockReason == reason)
        #expect(
            launch.status.gate == .blocked(
                LaunchBlock(
                    reason: .legacyStoreEmpty(canRestore: true),
                    legacyStore: .pending(orderCount: 0),
                    sharedOrderCount: 1
                )
            )
        )
        #expect(device.state?.primaryStore == .swiftData)
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(try rootEntryNames(of: device).contains(retainedFileName))
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Continuing while only the shared database has orders
    /// 驗證 SwiftData 打不開時，確認之後不移開共用資料庫；之後 SwiftData 又打得開而且和它不同時，先移開保留才重新匯入
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData打不開_確認後不移開共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "A0002")])
        try replaceStateFileWithUnreadableOne(on: device)
        let reason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: false)
        let blockedLaunch = await device.launchNextDay(isLegacyStoreAvailable: false)

        // When
        _ = await blockedLaunch.perform(.resolveBlock(.continueWithLocalData, reason: reason))

        // Then
        let gate = blockedLaunch.status.gate
        let movedNamesWhileBlocked = try device.movedAsideDirectoryNames()
        try await blockedLaunch.terminate()
        #expect(gate == .legacyStoreUnavailable)
        #expect(movedNamesWhileBlocked == [])
        #expect(try rootEntryNames(of: device).contains(retainedFileName))

        let launch = await device.launch(
            at: MigrationTestDevice.nextDayTime.addingTimeInterval(60)
        )
        #expect(launch.status.gate == .ready)
        #expect(try device.movedAsideDirectoryNames().count == 1)
        #expect(
            try await launch.orders.fetchOrders().map(\.id).sorted() == ["A0001", "A0002"]
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Continuing while only the shared database has orders
    /// 驗證狀態檔寫得出來、只有「重建之前要先保留」記不下時不改變任何檔案，維持同一個原因並說明沒有做成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_記不下要保留共用資料庫_不改變任何檔案() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try device.removeLegacyRecords(of: OrderRecord.self)
        try replaceStateFileWithUnreadableOne(on: device)
        let filePaths = try device.filePaths()
        let reason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: false)
        var assembly = device.makeAssembly(at: MigrationTestDevice.nextDayTime)
        assembly.makeStateStore = { directory, writerBuild in
            makeStoreFailingSequenceWrite(
                in: directory,
                writerBuild: writerBuild
            )
        }
        let launch = await device.launch(assembly)

        // When
        _ = await launch.perform(.resolveBlock(.continueWithLocalData, reason: reason))

        // Then
        guard case .blocked(let block) = launch.status.gate else {
            Issue.record("沒有記下要保留卻繼續了")
            return
        }
        #expect(block.reason == reason)
        #expect(block.hasFailedResolution)
        #expect(try device.filePaths() == filePaths)
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔讀不到而裝置上沒有任何資料庫時，確認之後保留原本的檔案，以空白帳本開始
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔讀不到而沒有任何資料庫_確認後從空白開始() async throws {
        // Given
        let device = try MigrationTestDevice()
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(
            in: device.locations.rootDirectory
        )
        let reason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: false)
        let launch = await device.launchNextDay()
        let gate = launch.status.gate

        // When
        _ = await launch.perform(.resolveBlock(.continueWithLocalData, reason: reason))

        // Then
        #expect(gate == .blocked(LaunchBlock(reason: reason)))
        #expect(launch.status.gate == .ready)
        #expect(launch.status.legacyData == .absent)
        #expect(try rootEntryNames(of: device).contains(retainedFileName))
        #expect(try await launch.sharedStatus().isEmpty)
        #expect(!device.hasLegacyStoreFile)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔不能改名保留時不改變任何檔案，維持同一個原因並說明沒有做成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔不能改名保留_不改變任何檔案() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try replaceStateFileWithUnreadableOne(on: device)
        let filePaths = try device.filePaths()
        let reason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: false)
        let launch = await device.launchNextDay()
        let root = device.locations.rootDirectory
        try MigrationStateStoreTestSupport.setPermissions(0o555, at: root)

        // When
        _ = await launch.perform(.resolveBlock(.continueWithLocalData, reason: reason))

        // Then
        try MigrationStateStoreTestSupport.setPermissions(0o755, at: root)
        guard case .blocked(let block) = launch.status.gate else {
            Issue.record("狀態檔沒有保留卻繼續了")
            return
        }
        #expect(block.reason == reason)
        #expect(block.hasFailedResolution)
        #expect(try device.filePaths() == filePaths)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證確認之後新的狀態檔寫不出來時，讀不到的檔案維持原本的名稱，共用資料庫沒有移開，畫面說明沒有做成；
    /// 下次啟動仍是同一個原因
    ///
    /// - Parameters:
    ///   - isSwitched: 裝置之前是否切換過；切換過時由共用資料庫的紀錄重建，沒有切換過時記下要移開
    ///   - failure: 寫不出來的方式
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false], StateFileFailure.allCases)
    func perform_確認之後狀態檔寫不出來_原本的檔案維持原狀(
        isSwitched: Bool,
        failure: StateFileFailure
    ) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        if isSwitched {
            try await device.switchToSharedLedger()
        } else {
            try await device.importLegacyStore()
        }
        try replaceStateFileWithUnreadableOne(on: device)
        let filePaths = try device.filePaths()
        let reason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: isSwitched)
        var assembly = device.makeAssembly(at: MigrationTestDevice.nextDayTime)
        assembly.makeStateStore = { directory, writerBuild in
            failure.makeStore(in: directory, writerBuild: writerBuild)
        }
        let launch = await device.launch(assembly)

        // When
        _ = await launch.perform(.resolveBlock(.continueWithLocalData, reason: reason))

        // Then
        guard case .blocked(let block) = launch.status.gate else {
            Issue.record("狀態檔沒有寫出來卻繼續了")
            return
        }
        #expect(block.reason == reason)
        #expect(block.hasFailedResolution)
        #expect(device.stateAccess == .unreadable)
        #expect(try device.filePaths() == filePaths)
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(device.summaries.count == 1)
        try await launch.terminate()

        let nextLaunch = await device.launch(
            at: MigrationTestDevice.nextDayTime.addingTimeInterval(60)
        )
        #expect(nextLaunch.blockReason == reason)
        #expect(try device.filePaths() == filePaths)
        try await nextLaunch.terminate()
        try device.remove()
    }

    /// 驗證確認之後在換上新的狀態檔之後終止時，下次啟動不必再確認，接著做到可以顯示主內容
    ///
    /// - Parameter isSwitched: 裝置之前是否切換過；切換過時由共用資料庫的紀錄重建，沒有切換過時記下要移開
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_確認之後終止_下次啟動接著做完(isSwitched: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        if isSwitched {
            try await device.switchToSharedLedger()
        } else {
            try await device.importLegacyStore()
        }
        try replaceStateFileWithUnreadableOne(on: device)
        let interrupted = await device.launchNextDay()
        let stateStore = interrupted.operations.stateStore
        let preparer = interrupted.operations.preparer
        if isSwitched {
            try stateStore.discardUnreadableFile(retainingAs: retainedFileName)
            await preparer.establishState(from: await interrupted.operations.ledger.open())
        } else {
            try stateStore.replaceUnusableState(
                movingAsideTo: preparer.makeMovedAsideDirectoryName(),
                retainingFileAs: retainedFileName
            )
        }
        try await interrupted.terminate()

        // When
        let launch = await device.launch(
            at: MigrationTestDevice.nextDayTime.addingTimeInterval(60)
        )

        // Then
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try device.movedAsideDirectoryNames().count == (isSwitched ? 0 : 1))
        #expect(try rootEntryNames(of: device).contains(retainedFileName))
        #expect(try await launch.orders.fetchOrders().map(\.id) == ["A0001"])
        #expect(device.legacyStoreOpenings.last == (isSwitched ? 0 : 1))
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Nested Types

extension UnreadableStateFileTests {

    /// 換上新的狀態檔時失敗的動作
    enum StateFileFailure: CaseIterable, Sendable {

        /// 新的內容寫不出來
        case contentNotWritten

        /// 新的內容寫出來，還沒換上之前存不進儲存裝置
        case contentNotSynchronized

        /// 已經換上，所在的資料夾存不進儲存裝置，要換回來
        case directoryNotSynchronized

        /// 建立會在這個動作失敗的狀態檔儲存
        ///
        /// - Parameters:
        ///   - directory: 放狀態檔與序號檔的目錄
        ///   - writerBuild: 目前 App 的組建版號
        /// - Returns: 讀取過該目錄的儲存
        func makeStore(in directory: URL, writerBuild: String) -> MigrationStateStore {
            switch self {
            case .contentNotWritten:
                MigrationStateStoreTestSupport.makeStoreFailingStateWrite(
                    in: directory,
                    writerBuild: writerBuild,
                    isFailing: { true }
                )

            case .contentNotSynchronized:
                makeStoreFailingSynchronization(
                    in: directory,
                    writerBuild: writerBuild,
                    isFailing: { !$0.hasDirectoryPath }
                )

            case .directoryNotSynchronized:
                makeStoreFailingSynchronization(
                    in: directory,
                    writerBuild: writerBuild,
                    isFailing: { $0.hasDirectoryPath }
                )
            }
        }

        /// 建立指定的檔案或資料夾沒辦法存到儲存裝置、其他動作照常的儲存
        ///
        /// - Parameters:
        ///   - directory: 放狀態檔與序號檔的目錄
        ///   - writerBuild: 目前 App 的組建版號
        ///   - isFailing: 收到檔案或資料夾的位置，存不進去時為 `true`
        /// - Returns: 讀取過該目錄的儲存
        private func makeStoreFailingSynchronization(
            in directory: URL,
            writerBuild: String,
            isFailing: @escaping @Sendable (URL) -> Bool
        ) -> MigrationStateStore {
            MigrationStateStore(
                directory: directory,
                writerBuild: writerBuild,
                synchronize: { url in
                    guard !isFailing(url) else {
                        throw MigrationStateStoreTestSupport.WriteFailure()
                    }
                    try url.synchronizeToStorage()
                }
            )
        }
    }
}

// MARK: - Private Method

private extension UnreadableStateFileTests {

    /// 把狀態檔換成存在但讀不到的內容
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 刪除或建立失敗時丟出錯誤
    func replaceStateFileWithUnreadableOne(on device: MigrationTestDevice) throws {
        let root = device.locations.rootDirectory
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: root)
        )
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: root)
    }

    /// 列出根目錄裡的項目名稱
    ///
    /// - Parameter device: 執行的裝置
    /// - Returns: 依字母順序排列的名稱
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func rootEntryNames(of device: MigrationTestDevice) throws -> [String] {
        try device.entryNames(in: device.locations.rootDirectory)
    }

    /// 建立序號檔寫不進去、狀態檔照常寫入的儲存
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    /// - Returns: 讀取過該目錄的儲存
    func makeStoreFailingSequenceWrite(
        in directory: URL,
        writerBuild: String
    ) -> MigrationStateStore {
        let sequenceFileURL = MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                guard url != sequenceFileURL else {
                    throw MigrationStateStoreTestSupport.WriteFailure()
                }
                try data.write(to: url, options: .atomic)
            }
        )
    }
}
