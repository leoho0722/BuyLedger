//
//  SharedPrimaryAlignmentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 以共用資料庫為主時，比對並對齊 SwiftData 的單元測試，使用真正的兩個資料庫與狀態檔
struct SharedPrimaryAlignmentTests {

    // MARK: - Properties

    /// 切換之前就有的照片
    private let photo = Data([1, 2, 3])

    /// 切換之後才加入的照片
    private let newPhoto = Data([4, 5, 6])

    /// 對齊之前的冷備份
    private let backupName = "alignment-20261225T093015123Z"

    // spectra-scenario: primary-store-switch / A missed write-back
    // spectra-scenario: primary-store-switch / A storage failure on SwiftData after the switch
    // spectra-scenario: shadow-dual-write / A mismatch after the switch
    /// 驗證寫回失敗之後，每日比對先備份再對齊 SwiftData，共用資料庫不變，之後的寫入繼續寫回
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_寫回失敗_備份後對齊並繼續寫回() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let launch = await device.launchSharedBuildNextDay()
        let failingDatabase = OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 1)
        try await launch.makeOrderService(for: failingDatabase)
            .upsertOrderPersistingPhotos(.fixture(id: "B0001", photos: [newPhoto]))
        await launch.operations.coordinator.waitUntilIdle()
        let photosBeforeAlignment = try device.legacyPhotos()
        let sharedChecksum = try await launch.sharedChecksum()
        let originalBackupName = try #require(try device.backupNames(withPrefix: "original-").first)

        // When
        let mode = await launch.perform(.compareStoresDaily)

        // Then
        let status = try await launch.sharedStatus()
        #expect(photosBeforeAlignment == ["A0001": [photo]])
        #expect(launch.modes == [.notImported, .sharedPrimary, .comparing, .sharedPrimary])
        #expect(mode == .sharedPrimary)
        #expect(try device.alignmentBackupNames() == [backupName])
        #expect(try device.backupPhotos(named: backupName) == photosBeforeAlignment)
        #expect(try device.backupPhotos(named: originalBackupName) == photosBeforeAlignment)
        #expect(try await launch.sharedChecksum() == sharedChecksum)
        #expect(try await device.legacyChecksum() == sharedChecksum)
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(
            status.lastAlignment == SharedLedgerStatus.Alignment(
                completedAt: EpochMilliseconds(MigrationTestDevice.landingTime),
                counts: ReverseAlignment.Counts(insertedCount: 1),
                backupName: backupName
            )
        )
        #expect(status.alignmentBackupName == nil)
        #expect(
            status.issues.last
                == MigrationIssue(
                    code: "shadowRecordMismatch",
                    entity: "order",
                    reference: "B0001",
                    detail: "missingInSource"
                )
        )
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(launch.operations.coordinator.suspicion == nil)

        try await launch.makeOrderService(for: device.makeDatabase())
            .upsertOrder(.fixture(id: "B0002"))
        await launch.operations.coordinator.waitUntilIdle()
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "B0001", "B0002"])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證兩邊相同時每日比對只記下結果，不備份；同一天不再比對第二次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_兩邊相同_一天只比對一次且不備份() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(.compareStoresDaily)
        _ = await launch.perform(.compareStoresDaily)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .sharedPrimary)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["matched"])
        #expect(try device.alignmentBackupNames() == [])
        #expect(status.lastAlignment == nil)
        #expect(status.shadow.lastCheckAt == EpochMilliseconds(MigrationTestDevice.landingTime))
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A missing photo file in the shared database
    /// 驗證共用資料庫的照片檔不見而 SwiftData 有相同內容時，補回檔案並留下紀錄，不備份也不對齊
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫的照片檔不見_由SwiftData補回() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try device.removeSharedPhotoFile(of: photo)
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(.compareStoresDaily)

        // Then
        let issues = try await launch.sharedStatus().issues
        #expect(mode == .sharedPrimary)
        #expect(device.hasSharedPhotoFile(of: photo))
        #expect(issues.map { [$0.code, $0.reference] } == [["photoFileRestored", "A0001"]])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(try device.alignmentBackupNames() == [])
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A photo file whose content changed without changing its size
    /// 驗證共用資料庫的照片內容毀損而大小相同時，每日比對只看大小，要求比對才讀出內容並由 SwiftData 補回
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_照片內容毀損而大小相同_要求比對時由SwiftData補回() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try device.damageSharedPhotoFile(of: photo)
        let launch = await device.launchSharedBuildNextDay()

        // When
        _ = await launch.perform(.compareStoresDaily)
        let checksumAfterDailyCheck = try await launch.sharedChecksum()
        let mode = await launch.perform(.compareStores)

        // Then
        let issues = try await launch.sharedStatus().issues
        #expect(checksumAfterDailyCheck == nil)
        #expect(mode == .sharedPrimary)
        #expect(issues.map { [$0.code, $0.reference] } == [["photoFileRestored", "A0001"]])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(try device.alignmentBackupNames() == [])
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A damaged photo that SwiftData does not hold
    /// 驗證共用資料庫的照片內容毀損而 SwiftData 沒有這張照片時，不備份並繼續寫回，隔天也不會再對齊一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_照片內容毀損而SwiftData沒有_每天都不備份並記下訂單() async throws {
        // Given
        let device = try await makeSwitchedDevice(orderIDs: ["A0001", "A0005"])
        try device.damageSharedPhotoFile(of: photo(of: "A0005"))
        try device.replaceLegacyPhotos(ofOrder: "A0005", with: [])
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(.compareStoresDaily)

        // Then
        #expect(mode == .needsAttention(.photosMissing))
        #expect(try await launch.sharedStatus().orderIDsMissingPhotos == ["A0005"])
        #expect(try device.legacyPhotos() == ["A0001": [photo], "A0005": []])
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()

        let nextLaunch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(86_400)
        )
        let nextMode = await nextLaunch.perform(.compareStoresDaily)
        #expect(nextMode == .needsAttention(.photosMissing))
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["matched", "matched"])
        #expect(try device.alignmentBackupNames() == [])
        try await nextLaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A photo missing from both stores
    /// 驗證照片在兩邊都找不到而其他紀錄相同時，不備份並繼續寫回，需要處理的狀態在重新啟動後仍然保留
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_照片在兩邊都找不到_繼續寫回並記下訂單() async throws {
        // Given
        let device = try await makeSwitchedDevice(orderIDs: ["A0001", "A0005"])
        try device.removeSharedPhotoFile(of: photo(of: "A0005"))
        try device.replaceLegacyPhotos(ofOrder: "A0005", with: [])
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(.compareStoresDaily)

        // Then
        #expect(mode == .needsAttention(.photosMissing))
        #expect(try await launch.sharedStatus().orderIDsMissingPhotos == ["A0005"])
        #expect(try device.alignmentBackupNames() == [])
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()

        let nextLaunch = await device.launchSharedBuildNextDay()
        #expect(nextLaunch.preparedMode == .needsAttention(.photosMissing))
        #expect(nextLaunch.operations.coordinator.permission == .shadow)
        try await nextLaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The shared database has no order
    /// 驗證共用資料庫沒有訂單時拒絕對齊，不備份也不改動 SwiftData，並停止寫回
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫沒有訂單_拒絕對齊並停止寫回() async throws {
        // Given
        let device = try await makeSwitchedDevice(
            orderIDs: (1...300).map { "A" + String($0 + 1_000) }
        )
        let checksum = try await device.legacyChecksum()
        let launch = await device.launchSharedBuildNextDay()
        // 啟動之前就沒有訂單時會先顯示阻擋畫面，所以在啟動之後才刪除
        try device.executeOnSharedDatabase("DELETE FROM LedgerOrder")

        // When
        let mode = await launch.perform(.compareStoresDaily)

        // Then
        #expect(mode == .needsAttention(.alignmentFailed))
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["sharedOrdersMissing"])
        #expect(try device.alignmentBackupNames() == [])
        #expect(try device.legacyPhotos().count == 300)
        #expect(try await device.legacyChecksum() == checksum)
        #expect(launch.operations.coordinator.permission == .primaryOnly)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證讀不出共用資料庫時停止寫回，不備份也不改動 SwiftData
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_讀不出共用資料庫_停止寫回且不對齊() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let checksum = try await device.legacyChecksum()
        let launch = await device.launchSharedBuildNextDay()
        try device.changeSharedOrders()
        try device.makeSharedStatusUnreadable()

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        #expect(mode == .needsAttention(.sharedDatabaseUnreadable))
        #expect(launch.operations.coordinator.permission == .primaryOnly)
        #expect(try device.alignmentBackupNames() == [])
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證對齊兩次仍然不同時停止寫回，每日比對不再執行；使用者重新檢查才再對齊一次，成功後繼續寫回
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_對齊兩次仍然不同_重新檢查才再對齊() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try device.changeSharedOrders()
        let isInterfering = LockedValue(true)
        let database = device.makeDatabase()
        let spy = LegacyDatabaseSpy(
            database,
            afterWrite: {
                guard isInterfering.value else {
                    return
                }
                await insertUnrelatedOrder(into: database)
            }
        )
        let launch = await device.launchSharedBuildNextDay(database: spy)

        // When
        let mode = await launch.perform(.compareStoresDaily)
        let writeCount = spy.writeCount
        let permission = launch.operations.coordinator.permission
        _ = await launch.perform(.compareStoresDaily)
        let skippedWriteCount = spy.writeCount
        isInterfering.setValue(false)
        let recheckedMode = await launch.perform(.recheck)

        // Then
        #expect(mode == .needsAttention(.alignmentFailed))
        #expect(writeCount == 2)
        #expect(permission == .primaryOnly)
        #expect(skippedWriteCount == 2)
        #expect(recheckedMode == .sharedPrimary)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["notEqual", "aligned"])
        #expect(try device.alignmentBackupNames() == [backupName])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A read differs while the data is equal
    /// 驗證資料相同而讀取的順序不同時，只記下一次不符，不對齊並繼續寫回
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_讀取的順序不同_記下不符但不對齊() async throws {
        // Given
        let device = try await makeSwitchedDevice(orderIDs: ["A0001", "A0002"])
        let launch = await launchReadingOrdersReversed(on: device)

        // When
        let mode = await launch.perform(.compareStoresDaily)

        // Then
        let shadow = try await launch.sharedStatus().shadow
        #expect(mode == .sharedPrimary)
        #expect(shadow.mismatchCount == 1)
        #expect(shadow.lastCheckOutcome == .resultMismatched)
        #expect(try device.alignmentBackupNames() == [])
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The catalog order differs after a write
    /// 驗證共用資料庫讀出的類別順序不同時，寫入本身不記問題，之後的比對記下是目錄的類別不同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_新增類別而目錄的順序不同_只記下讀取的不符() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let launch = await launchReadingCategoriesReversed(on: device)
        let lookups = launch.makeLookupService(for: device.makeDatabase())
        for name in ["服飾", "零食"] {
            _ = try await lookups.addItem(
                .category,
                LookupItemAddition(name: name, flags: .none)
            )
        }
        await launch.operations.coordinator.waitUntilIdle()

        // When
        _ = await launch.perform(.compareStoresDaily)

        // Then
        let issues = try await launch.sharedStatus().issues
        #expect(issues.map(\.code) == ["shadowReadMismatch"])
        #expect(
            issues.map(\.detail)
                == ["fetchCatalog source=succeeded shared=succeeded fields=categories"]
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證資料與讀取的順序都不同時，對齊之後記下讀取的不符，並繼續寫回
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_資料與讀取的順序都不同_對齊後記下讀取的不符() async throws {
        // Given
        let device = try await makeSwitchedDevice(orderIDs: ["A0001", "A0002"])
        try device.changeSharedOrders()
        let launch = await launchReadingOrdersReversed(on: device)

        // When
        let mode = await launch.perform(.compareStoresDaily)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .sharedPrimary)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(status.shadow.lastCheckOutcome == .resultMismatched)
        #expect(status.issues.contains { $0.code == "shadowReadMismatch" })
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證對齊途中使用者換掉照片時，留在佇列的寫入在恢復後補上，兩邊最後相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_對齊途中換掉照片_恢復後兩邊相同() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let replacedPhoto = Data([7, 8, 9])
        let changeOrder = LockedValue<(@Sendable () async throws -> Void)?>(nil)
        let spy = LegacyDatabaseSpy(
            device.makeDatabase(),
            // 比對讀完 SwiftData 之後、寫入之前，換掉還沒寫回的照片
            afterRead: {
                do {
                    try await changeOrder.value?()
                } catch {
                    Issue.record("換不掉照片：\(String(describing: error))")
                }
            }
        )
        let launch = await device.launchSharedBuildNextDay(database: spy)
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "B0001", photos: [newPhoto])],
            in: launch.operations.ledger.environment
        )
        let orders = launch.makeOrderService(for: device.makeDatabase())
        changeOrder.setValue {
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "B0001", photos: [replacedPhoto])
            )
        }

        // When
        let mode = await launch.perform(.compareStoresDaily)
        await launch.operations.coordinator.waitUntilIdle()

        // Then
        #expect(mode == .sharedPrimary)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(
            try device.legacyPhotos() == ["A0001": [photo], "B0001": [replacedPhoto]]
        )
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A photo changes during the comparison
    /// 驗證比對途中才換照片與新增訂單時不算不符也不對齊，比對結束後才寫回，兩邊最後相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_比對途中換照片與新增訂單_不算不符() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let changeOrders = LockedValue<(@Sendable () async throws -> Void)?>(nil)
        let spy = LegacyDatabaseSpy(
            device.makeDatabase(),
            // 共用資料庫的快照已經讀完，SwiftData 剛讀完
            afterRead: {
                do {
                    try await changeOrders.value?()
                } catch {
                    Issue.record("改不了訂單：\(String(describing: error))")
                }
            }
        )
        let launch = await device.launchSharedBuildNextDay(database: spy)
        let orders = launch.makeOrderService(for: device.makeDatabase())
        changeOrders.setValue { [newPhoto] in
            try await orders.upsertOrderPersistingPhotos(.fixture(id: "A0001", photos: [newPhoto]))
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }

        // When
        let mode = await launch.perform(.compareStoresDaily)
        await launch.operations.coordinator.waitUntilIdle()

        // Then
        let shadow = try await launch.sharedStatus().shadow
        #expect(mode == .sharedPrimary)
        #expect(shadow.lastCheckOutcome == .matched)
        #expect(shadow.mismatchCount == 0)
        #expect(try device.alignmentBackupNames() == [])
        #expect(try device.legacyPhotos() == ["A0001": [newPhoto], "A0002": []])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension SharedPrimaryAlignmentTests {

    /// 一筆訂單的照片，每筆訂單各不相同
    ///
    /// - Parameter orderID: 訂單編號
    /// - Returns: 照片的內容；`A0001` 使用共用的照片
    func photo(of orderID: String) -> Data {
        orderID == "A0001" ? photo : Data(orderID.utf8)
    }

    /// 建立已經改以共用資料庫為主的裝置，兩邊都有相同的訂單與照片
    ///
    /// - Parameter orderIDs: 訂單編號
    /// - Returns: 已經切換的裝置
    /// - Throws: 建立裝置或關閉共用資料庫失敗時丟出錯誤
    func makeSwitchedDevice(orderIDs: [String] = ["A0001"]) async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(
            inserting: orderIDs.map {
                MigrationTestDevice.makeOrderRecord(id: $0, photos: [photo(of: $0)])
            }
        )
        let launch = await device.launchSharedBuild()
        #expect(launch.preparedMode == .sharedPrimary)
        try await launch.terminate()
        return device
    }

    /// 隔天啟動以共用資料庫為主的版本，比對時從共用資料庫讀出的訂單順序相反
    ///
    /// - Parameter device: 已經切換的裝置
    /// - Returns: 準備完成的啟動
    func launchReadingOrdersReversed(on device: MigrationTestDevice) async -> MigrationTestLaunch {
        let operations = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared
        )
        .makeOperations()
        let sharedOrders = SharedOrderReader(environment: operations.ledger.environment)
        let mirror = OrderMirror(
            pair: MirroredPair(
                legacy: OrderMirror.Reads(
                    fetchOrders: OrderService.swiftData(database: device.makeDatabase()).fetchOrders
                ),
                shared: OrderMirror.Reads(
                    fetchOrders: { () async throws(PersistenceError) -> [LedgerOrder] in
                        try await sharedOrders.fetchOrders().reversed()
                    }
                ),
                mirroring: LedgerMirroring(
                    coordinator: operations.coordinator,
                    requestComparison: {},
                    requestPhotoRepair: { _ in }
                )
            )
        )
        return await MigrationTestLaunch(operations.replacing(readProbes: mirror.readProbes))
    }

    /// 隔天啟動以共用資料庫為主的版本，比對時從共用資料庫讀出的類別順序相反
    ///
    /// - Parameter device: 已經切換的裝置
    /// - Returns: 準備完成的啟動
    func launchReadingCategoriesReversed(
        on device: MigrationTestDevice
    ) async -> MigrationTestLaunch {
        let operations = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared
        )
        .makeOperations()
        let sharedLookups = SharedLookupReader(environment: operations.ledger.environment)
        let legacyLookups = LookupService.swiftData(database: device.makeDatabase())
        let mirror = LookupMirror(
            pair: MirroredPair(
                legacy: LookupMirror.Reads(
                    fetchCatalog: legacyLookups.fetchCatalog,
                    countOrders: legacyLookups.countOrders
                ),
                shared: LookupMirror.Reads(
                    fetchCatalog: {
                        let read = await sharedLookups.fetchCatalog()
                        var catalog = read.catalog
                        catalog.categories.reverse()
                        return LookupCatalogReadResult(
                            catalog: catalog,
                            failedKinds: read.failedKinds
                        )
                    },
                    countOrders: sharedLookups.countOrders
                ),
                mirroring: LedgerMirroring(
                    coordinator: operations.coordinator,
                    requestComparison: {},
                    requestPhotoRepair: { _ in }
                )
            )
        )
        return await MigrationTestLaunch(operations.replacing(readProbes: mirror.readProbes))
    }

    /// 在 SwiftData 多寫一筆共用資料庫沒有的訂單
    ///
    /// - Parameter database: SwiftData 的資料庫
    func insertUnrelatedOrder(into database: BuyLedgerDatabase) async {
        do throws(PersistenceError) {
            try await database.write { context throws(PersistenceError) in
                context.insert(OrderRecord(order: .fixture(id: UUID().uuidString)))
            }
        } catch {
            Issue.record("寫不進干擾用的訂單：\(String(describing: error))")
        }
    }
}
