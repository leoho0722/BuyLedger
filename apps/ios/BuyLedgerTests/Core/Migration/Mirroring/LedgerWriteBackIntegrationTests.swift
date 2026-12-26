//
//  LedgerWriteBackIntegrationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import ComposableArchitecture
import Foundation
import KotlinRuntime
import Testing

@testable import BuyLedger

/// 切換後的寫入從 Service 與共用模組兩條路徑進來時，依提交的順序寫回 SwiftData 的整合測試
struct LedgerWriteBackIntegrationTests {

    // MARK: - Properties

    /// 新訂單的照片
    private let photo = Data([1, 2, 3])

    // MARK: - 寫回的順序

    // spectra-scenario: primary-store-switch / Two concurrent writes from different paths
    /// 驗證兩條路徑同時儲存同一筆訂單時逐筆提交，寫回的順序相同，兩邊最後留下同一次的內容
    ///
    /// 基底過時的存檔被拒絕而沒有寫入，重讀後再存，所以 20 次存檔各提交一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func saveOrder_兩條路徑同時儲存同一筆_依提交的順序寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        let recorder = OrderWriteRecordingDatabase(device.makeDatabase())
        let services = makeOrderServices(for: launch, writingBackTo: recorder)

        // When
        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 1...20 {
                group.addTask {
                    try await saveNotes("第 \(index) 次", through: services[index % 2])
                }
            }
            try await group.waitForAll()
        }
        await launch.operations.coordinator.waitUntilIdle()

        // Then
        #expect(recorder.writes.map(\.updatedOrderIDs) == Array(repeating: ["A0001"], count: 20))
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A write-back does not return
    /// 驗證前一筆寫回還沒返回時新的存檔照常返回，它的寫回排在後面
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_前一筆寫回還沒返回_立刻返回而寫回排在後面() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [])
        let launch = await device.launchSharedBuild()
        let hasWritten = Signal()
        let canReturn = Signal()
        let database = LegacyDatabaseSpy(
            device.makeDatabase(),
            afterWrite: {
                hasWritten.send()
                await canReturn.wait()
            }
        )
        let orders = launch.makeOrderService(for: database)
        try await orders.createOrder(.fixture(id: "A0001", photos: [photo]))
        await hasWritten.wait()

        // When
        try await orders.createOrder(.fixture(id: "A0002"))
        let writeCountAtReturn = database.writeCount
        canReturn.send()
        await launch.operations.coordinator.waitUntilIdle()

        // Then
        #expect(writeCountAtReturn == 1)
        #expect(database.writeCount == 2)
        #expect(try device.legacyPhotos() == ["A0001": [photo], "A0002": []])
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // MARK: - 比對與對齊期間的寫入

    // spectra-scenario: primary-store-switch / Writes during a comparison
    /// 驗證比對期間每 50 毫秒寫入一筆時，比對仍然相同，寫回在比對之後做完
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func perform_比對期間每50毫秒寫入一筆_相同而且沒有不符() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchSharedBuild().terminate()
        let createOrders = OneTimeAction()
        // 共用資料庫的快照已經讀完，SwiftData 剛讀完
        let database = LegacyDatabaseSpy(device.makeDatabase(), afterRead: createOrders.run)
        let launch = await device.launchSharedBuildNextDay(database: database)
        let services = makeOrderServices(for: launch, writingBackTo: device.makeDatabase())
        createOrders.set {
            for index in 1...20 {
                try await services[index % 2].createOrder(.fixture(id: "B\(1_000 + index)"))
                try await Task.sleep(for: .milliseconds(50))
            }
        }

        // When
        let mode = await launch.perform(.compareStoresDaily)
        let shadow = try await launch.sharedStatus().shadow
        await launch.operations.coordinator.waitUntilIdle()

        // Then
        #expect(mode == .sharedPrimary)
        #expect(shadow.lastCheckOutcome == .matched)
        #expect(shadow.mismatchCount == 0)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["matched"])
        #expect(try device.legacyPhotos().count == 21)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A write during an alignment
    /// 驗證對齊正在寫入 SwiftData 時存檔立刻返回，寫回在恢復之後才執行，兩邊最後相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_對齊正在寫入SwiftData_立刻返回並在恢復後寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchSharedBuild().terminate()
        let createOrder = OneTimeAction()
        let database = LegacyDatabaseSpy(device.makeDatabase(), afterWrite: createOrder.run)
        let launch = await device.launchSharedBuildNextDay(database: database)
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "B0001", photos: [photo])],
            in: launch.operations.ledger.environment
        )
        let orders = launch.makeOrderService(for: device.makeDatabase())
        let legacyIDsAtReturn = LockIsolated<[String]>([])
        createOrder.set { [photo] in
            try await orders.createOrder(.fixture(id: "C0001", photos: [photo]))
            let legacyIDs = try device.legacyPhotos().keys.sorted()
            legacyIDsAtReturn.setValue(legacyIDs)
        }

        // When
        let mode = await launch.perform(.compareStoresDaily)
        await launch.operations.coordinator.waitUntilIdle()

        // Then
        #expect(mode == .sharedPrimary)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(legacyIDsAtReturn.value == ["A0001", "B0001"])
        #expect(
            try device.legacyPhotos() == ["A0001": [], "B0001": [photo], "C0001": [photo]]
        )
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Work that a section started requests a comparison
    /// 驗證比對期間留下的寫回在恢復後失敗，引擎已經閒置時再要求的比對仍然做完
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func send_恢復之後寫回才失敗_引擎閒置時再比對一次() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)
        let writer = KotlinReference(environment.ledgerWriter())
        let coordinator = LedgerWriteCoordinator(
            stateStore: MigrationStateStoreTestSupport.makeStore(
                in: directory.locations.rootDirectory
            ),
            writer: writer,
            writeBackPriority: .userInitiated
        )
        let log = EventLog()
        let writeDuringComparison = OneTimeAction()
        let engine = MigrationEngine(initialGate: .ready) { _, _ in
            log.append("比對")
            let snapshot = await coordinator.takeSnapshot {}
            await writeDuringComparison.run()
            await coordinator.resume(settlingThrough: snapshot.baseline)
        }
        writeDuringComparison.set {
            await writer.performExclusively {
                let sequence = coordinator.beginWrite()
                coordinator.finishWrite(sequence) {
                    await engine.waitUntilIdle()
                    engine.send(.compareStores)
                    return .unknown
                }
            }
        }

        // When
        engine.send(.compareStores)
        await engine.waitUntilIdle()
        await coordinator.waitUntilIdle()
        await engine.waitUntilIdle()

        // Then
        #expect(log.events == ["比對", "比對"])
        #expect(coordinator.permission == .shadow)
        #expect(coordinator.suspicion == nil)
        try directory.remove()
    }

    // MARK: - 寫回之前終止

    // spectra-scenario: primary-store-switch / The app is terminated before a write-back
    /// 驗證提交之後、排入寫回之前終止時，下次啟動看得出兩邊可能不同，對齊一次後相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_提交後還沒排入寫回就終止_下次啟動對齊() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        let environment = launch.operations.ledger.environment
        let writeBack = InterruptedWriteBack(coordinator: launch.operations.coordinator)
        #expect(environment.object.ledgerWriter().attachWriteBack(writeBack: writeBack))
        try await SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
            .createOrder(.fixture(id: "B0001", photos: [photo]))
        try await launch.terminate()
        let photosBeforeRelaunch = try device.legacyPhotos()

        // When
        let relaunch = await device.launchSharedBuild(at: relaunchTime)

        // Then
        #expect(photosBeforeRelaunch == ["A0001": []])
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(try device.legacyPhotos() == ["A0001": [], "B0001": [photo]])
        #expect(try await relaunch.sharedChecksum() == device.legacyChecksum())
        #expect(relaunch.operations.coordinator.suspicion == nil)
        try await relaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The app is terminated after SwiftData was written
    /// 驗證 SwiftData 寫完、序號存檔之前終止時，下次啟動看得出兩邊可能不同，確認一次後相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_寫完SwiftData而序號還沒存檔就終止_下次啟動再確認() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        let hasWritten = Signal()
        let canReturn = Signal()
        let orders = launch.makeOrderService(
            for: LegacyDatabaseSpy(
                device.makeDatabase(),
                afterWrite: {
                    hasWritten.send()
                    await canReturn.wait()
                }
            )
        )
        try await orders.createOrder(.fixture(id: "B0001", photos: [photo]))
        await hasWritten.wait()
        try await launch.terminate()
        let photosBeforeRelaunch = try device.legacyPhotos()

        // When
        let relaunch = await device.launchSharedBuild(at: relaunchTime)

        // Then
        #expect(photosBeforeRelaunch == ["A0001": [], "B0001": [photo]])
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["matched"])
        #expect(try await relaunch.sharedChecksum() == device.legacyChecksum())
        #expect(relaunch.operations.coordinator.suspicion == nil)
        try await relaunch.terminate()
        // 終止的那次啟動不再改變檔案之後才刪除目錄
        canReturn.send()
        await launch.operations.coordinator.waitUntilIdle()
        try device.remove()
    }

    // MARK: - 寫回失敗

    // spectra-scenario: primary-store-switch / A write-back that is lost before a successful one
    /// 驗證前一筆寫回結果不明、下一筆成功時，已套用的序號不越過前一筆，下次啟動仍然對齊
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_前一筆寫回結果不明_已套用的序號不越過它() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        let coordinator = launch.operations.coordinator
        let orders = launch.makeOrderService(for: device.makeDatabase())
        let sequencesBeforeWrites = try #require(launch.operations.stateStore.sequences)
        _ = await coordinator.takeSnapshot {}
        try await orders.createOrder(.fixture(id: "B0001", photos: [photo]))
        try await orders.createOrder(.fixture(id: "B0002"))
        try device.removeSharedPhotoFile(of: photo)

        // When
        await coordinator.resume(settlingThrough: nil)
        await coordinator.waitUntilIdle()
        let sequences = try #require(launch.operations.stateStore.sequences)
        let photosAfterWriteBack = try device.legacyPhotos()
        try await launch.terminate()
        try device.restoreSharedPhotoFile(of: photo)
        let relaunch = await device.launchSharedBuild(at: relaunchTime)

        // Then
        #expect(sequences.writeIntent == sequencesBeforeWrites.writeIntent + 2)
        #expect(sequences.secondaryApplied == sequencesBeforeWrites.secondaryApplied)
        #expect(photosAfterWriteBack == ["A0001": [], "B0002": []])
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(try device.legacyPhotos() == ["A0001": [], "B0001": [photo], "B0002": []])
        try await relaunch.terminate()
        try device.remove()
    }

    /// 驗證寫回丟出取消錯誤之後，下一筆寫入與寫回照常完成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_前一筆寫回丟出取消錯誤_下一筆照常寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [])
        let launch = await device.launchSharedBuild()
        let orders = launch.makeOrderService(
            for: OrderWriteRecordingDatabase(
                device.makeDatabase(),
                failingWrite: 1,
                failure: CancellationError()
            )
        )

        // When
        try await orders.createOrder(.fixture(id: "A0001"))
        try await orders.createOrder(.fixture(id: "A0002", photos: [photo]))
        await launch.operations.coordinator.waitUntilIdle()

        // Then
        #expect(try await orders.fetchOrders().map(\.id).sorted() == ["A0001", "A0002"])
        #expect(try device.legacyPhotos() == ["A0002": [photo]])
        #expect(launch.operations.coordinator.suspicion != nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The photo file is gone before the write-back
    /// 驗證新增的訂單在寫回之前刪除，照片檔已經不在時不寫入 SwiftData，比對後兩邊都沒有這筆訂單
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func removeOrder_新增還沒寫回_不寫入SwiftData而且比對後相同() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        let coordinator = launch.operations.coordinator
        let recorder = OrderWriteRecordingDatabase(device.makeDatabase())
        let orders = launch.makeOrderService(for: recorder)
        _ = await coordinator.takeSnapshot {}
        try await orders.createOrder(.fixture(id: "B0001", photos: [photo]))
        try await orders.removeOrder("B0001")

        // When
        await coordinator.resume(settlingThrough: nil)
        await coordinator.waitUntilIdle()
        let suspicion = coordinator.suspicion
        let mode = await launch.perform(.compareStores)

        // Then
        #expect(recorder.writes.flatMap(\.insertedOrderIDs) == [])
        #expect(suspicion == .lostWrites)
        #expect(mode == .sharedPrimary)
        #expect(coordinator.suspicion == nil)
        #expect(try device.legacyPhotos() == ["A0001": []])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The photo file is damaged before the write-back
    /// 驗證寫回之前照片檔的內容毀損時不改變 SwiftData 的照片，比對後由 SwiftData 補回照片檔
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func saveOrder_寫回之前照片檔毀損_SwiftData的照片不變並補回檔案() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [photo])]
        )
        let launch = await device.launchSharedBuild()
        let coordinator = launch.operations.coordinator
        let orders = launch.makeOrderService(for: device.makeDatabase())
        _ = await coordinator.takeSnapshot {}
        try await orders.upsertOrderPersistingPhotos(
            .fixture(id: "A0001", notes: "改過的備註", photos: [photo])
        )
        try device.damageSharedPhotoFile(of: photo)

        // When
        await coordinator.resume(settlingThrough: nil)
        await coordinator.waitUntilIdle()
        let photosAfterWriteBack = try device.legacyPhotos()
        let suspicion = coordinator.suspicion
        let mode = await launch.perform(.compareStores)

        // Then
        #expect(photosAfterWriteBack == ["A0001": [photo]])
        #expect(suspicion == .lostWrites)
        #expect(mode == .sharedPrimary)
        #expect(try await orders.fetchOrderPhotos("A0001") == [photo])
        #expect(try device.legacyPhotos() == ["A0001": [photo]])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The result of a committed write cannot be read
    /// 驗證已經寫入而讀不懂結果時回報失敗，SwiftData 仍收到這一筆；比對之前重新啟動仍然對齊一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func applyPaymentMethodEdit_已經寫入而讀不懂結果_仍寫回並要求比對() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [])
        let launch = await device.launchSharedBuild()
        let database = device.makeDatabase()
        let orders = launch.makeOrderService(for: database)
        let requests = EventLog()
        let mirroring = LedgerMirroring(
            coordinator: launch.operations.coordinator,
            requestComparison: { requests.append("比對") },
            requestPhotoRepair: { _ in }
        )
        let lookups = SharedLookupAdapter(
            environment: launch.operations.ledger.environment,
            writeRunner: mirroring.writeRunner
        ).service
        _ = try await lookups.addItem(
            .paymentMethod,
            LookupItemAddition(name: "轉帳", flags: .none)
        )
        let itemID = UUID()
        try await orders.createOrder(
            .fixture(
                items: [LedgerOrderItem(id: itemID, name: "外套", quantity: 1, unitPrice: 100)],
                orderSource: "",
                paymentMethod: "轉帳"
            )
        )
        try device.setSharedOrderItemID(to: "不是識別碼")

        // When
        let error = await #expect(throws: PersistenceError.self) {
            try await lookups.applyPaymentMethodEdit("轉帳", "匯款", .none)
        }
        await launch.operations.coordinator.waitUntilIdle()
        let suspicion = launch.operations.coordinator.suspicion
        let legacyOrders = try await OrderService.swiftData(database: database).fetchOrders()
        try device.setSharedOrderItemID(to: itemID.uuidString)
        try await launch.terminate()
        let relaunch = await device.launchSharedBuild(at: relaunchTime)

        // Then
        #expect(error?.isOutcomeUnknown == true)
        #expect(legacyOrders.map(\.paymentMethod) == ["匯款"])
        #expect(suspicion == .lostWrites)
        #expect(requests.events == ["比對"])
        #expect(device.alignmentSummaries.count == 1)
        #expect(relaunch.operations.coordinator.suspicion == nil)
        try await relaunch.terminate()
        try device.remove()
    }

    // MARK: - 沒有寫入

    // spectra-scenario: primary-store-switch / A write that changes nothing
    /// 驗證編號已經存在時呼叫端收到衝突，SwiftData 沒有寫入，兩個序號又相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func createOrder_編號已經存在_不寫回而且序號相同() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        let recorder = OrderWriteRecordingDatabase(device.makeDatabase())
        let orders = launch.makeOrderService(for: recorder)

        // When
        let error = await #expect(throws: OrderError.self) {
            try await orders.createOrder(.fixture(id: "A0001", notes: "另一筆"))
        }
        await launch.operations.coordinator.waitUntilIdle()

        // Then
        let sequences = try #require(launch.operations.stateStore.sequences)
        guard case .identifierCollision(let id) = error else {
            Issue.record("預期編號衝突，實際是 \(String(describing: error))")
            return
        }
        #expect(id == "A0001")
        #expect(recorder.writeCount == 0)
        #expect(sequences.writeIntent == sequences.secondaryApplied)
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Writing while the shared database is closed
    /// 驗證共用資料庫關閉後寫入立刻失敗，SwiftData 不變，兩個序號仍然相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_共用資料庫已經關閉_立刻失敗而且沒有寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        let recorder = OrderWriteRecordingDatabase(device.makeDatabase())
        let orders = launch.makeOrderService(for: recorder)
        try await launch.terminate()

        // When
        let error = await #expect(throws: OrderError.self) {
            try await orders.createOrder(.fixture(id: "B0001"))
        }
        await launch.operations.coordinator.waitUntilIdle()
        let sequences = try #require(launch.operations.stateStore.sequences)

        // Then
        #expect(error?.resultCode == "databaseUnavailable")
        #expect(recorder.writeCount == 0)
        #expect(sequences.writeIntent == sequences.secondaryApplied)
        #expect(launch.operations.coordinator.suspicion == nil)
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A failed write before a termination
    /// 驗證共用資料庫寫入失敗後終止，同一天再次啟動不因此比對
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func createOrder_共用資料庫寫入失敗後終止_再次啟動不比對() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        let recorder = OrderWriteRecordingDatabase(device.makeDatabase())
        let orders = launch.makeOrderService(for: recorder)
        let checkCount = try await launch.sharedStatus().shadow.checkCount
        try device.rejectSharedOrders()

        // When
        let error = await #expect(throws: OrderError.self) {
            try await orders.createOrder(.fixture(id: "B0001"))
        }
        await launch.operations.coordinator.waitUntilIdle()
        try await launch.terminate()
        let relaunch = await device.launchSharedBuild(at: relaunchTime)

        // Then
        #expect(error?.isOutcomeUnknown == false)
        #expect(recorder.writeCount == 0)
        #expect(relaunch.modes == [.notImported, .sharedPrimary])
        #expect(try await relaunch.sharedStatus().shadow.checkCount == checkCount)
        try await relaunch.terminate()
        try device.remove()
    }

    // MARK: - 排他區段

    // spectra-scenario: primary-store-switch / The caller of an exclusive section is cancelled
    /// 驗證等待進行中的寫入時取消取快照的呼叫端，快照照樣交出，下一筆寫入照常提交
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func takeSnapshot_等待寫入時取消呼叫端_照樣交出快照並放開鎖() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [])
        let launch = await device.launchSharedBuild()
        let coordinator = launch.operations.coordinator
        let writer = KotlinReference(launch.operations.ledger.environment.object.ledgerWriter())
        let orders = launch.makeOrderService(for: device.makeDatabase())
        let hasStarted = Signal()
        let canFinish = Signal()
        let runningWrite = Task {
            await writer.performExclusively {
                hasStarted.send()
                await canFinish.wait()
            }
        }
        await hasStarted.wait()

        // When
        let snapshot = Task {
            await coordinator.takeSnapshot { "內容" }
        }
        // 讓它先開始等待；還沒開始就取消時，下面的結果也相同
        try await Task.sleep(for: .milliseconds(50))
        snapshot.cancel()
        canFinish.send()
        await runningWrite.value
        let content = await snapshot.value.content
        await coordinator.resume(settlingThrough: nil)
        try await orders.createOrder(.fixture(id: "A0001"))
        await coordinator.waitUntilIdle()

        // Then
        #expect(content == "內容")
        #expect(try device.legacyPhotos() == ["A0001": []])
        #expect(coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證在排他區段內寫入帳本時回報誤用，不會無聲卡住
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_在排他區段內呼叫_回報誤用() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [])
        let launch = await device.launchSharedBuild()
        let writer = KotlinReference(launch.operations.ledger.environment.object.ledgerWriter())
        let orders = launch.makeOrderService(for: device.makeDatabase())
        let misuses = EventLog()
        let write = LockIsolated<Task<Void, any Error>?>(nil)

        // When
        await writer.performExclusively {
            // 不在區段內等待：測試的回報不會中止，等下去才會卡住
            write.setValue(
                Task {
                    try await LedgerExclusiveWork.$reportMisuse.withValue({ misuses.append($0) }) {
                        try await orders.createOrder(.fixture(id: "A0001"))
                    }
                }
            )
        }
        try await write.value?.value

        // Then
        #expect(misuses.events == ["排他區段內不可以呼叫 寫入帳本，它在等同一個鎖"])
        await launch.operations.coordinator.waitUntilIdle()
        try await launch.terminate()
        try device.remove()
    }

    // MARK: - 以 SwiftData 為主

    /// 驗證以 SwiftData 為主時只寫 SwiftData 並記下缺口，改用共用資料庫的版本重新匯入後才切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func createOrder_以SwiftData為主_只寫SwiftData而且切換時重新匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()

        // When
        try await launch.saveToLegacyStore(device.makeDatabase()) { orders in
            try await orders.createOrder(.fixture(id: "B0001", photos: [photo]))
        }
        await launch.operations.coordinator.waitUntilIdle()
        let suspicion = launch.operations.coordinator.suspicion
        let sharedOrderCount = try await launch.sharedStatus().recordCounts[.order]
        try await launch.terminate()
        let sharedLaunch = await device.launchSharedBuild()

        // Then
        #expect(suspicion == .lostWrites)
        #expect(sharedOrderCount == 1)
        #expect(sharedLaunch.preparedMode == .sharedPrimary)
        #expect(try await sharedLaunch.sharedStatus().recordCounts[.order] == 2)
        #expect(try await sharedLaunch.sharedChecksum() == device.legacyChecksum())
        try await sharedLaunch.terminate()
        try device.remove()
    }
}

// MARK: - Nested Types

private extension LedgerWriteBackIntegrationTests {

    /// 只執行一次的動作，還沒指定或已經執行過時什麼都不做
    struct OneTimeAction: Sendable {

        /// 還沒執行的動作
        private let action = LockIsolated<(@Sendable () async throws -> Void)?>(nil)

        /// 指定要執行的動作
        ///
        /// - Parameter action: 要執行的動作
        func set(_ action: @escaping @Sendable () async throws -> Void) {
            self.action.setValue(action)
        }

        /// 執行指定的動作，失敗時記為測試失敗
        @Sendable func run() async {
            let action = action.withValue { action in
                defer { action = nil }
                return action
            }
            do {
                try await action?()
            } catch {
                Issue.record("動作失敗：\(String(describing: error))")
            }
        }
    }

    /// 寫入提交之後就停下的掛勾，不排入寫回，代表 App 在這時終止
    final class InterruptedWriteBack: KotlinBase, SharedData.LegacyWriteBack {

        /// 記住序號的協調者
        private let coordinator: LedgerWriteCoordinator

        /// 指定記住序號的協調者
        ///
        /// - Parameter coordinator: 記住序號的協調者
        init(coordinator: LedgerWriteCoordinator) {
            self.coordinator = coordinator
            super.init()
        }

        /// 和正式的掛勾一樣取得序號並存檔
        ///
        /// - Returns: 這一筆寫入的序號
        func beginWrite() -> Int64 {
            coordinator.beginWrite()
        }

        /// 什麼都不做
        ///
        /// - Parameters:
        ///   - sequence: 寫入的序號
        ///   - operation: 要重做的寫入
        ///   - resultCode: 寫入的結果
        func finishWrite(
            sequence: Int64,
            operation: (any SharedData.WriteBackOperation)?,
            resultCode: SharedData.WriteResultCode
        ) {}
    }
}

// MARK: - Computed Properties

private extension LedgerWriteBackIntegrationTests {

    /// 切換之後一分鐘再次啟動的時間
    var relaunchTime: Date {
        MigrationTestDevice.switchTime.addingTimeInterval(60)
    }
}

// MARK: - Private Method

private extension LedgerWriteBackIntegrationTests {

    /// 建立兩條寫入的路徑：畫面使用的 Service，以及不經過它、直接呼叫共用模組的操作
    ///
    /// - Parameters:
    ///   - launch: 已經切換的啟動
    ///   - database: 要寫回的 SwiftData 資料庫
    /// - Returns: 兩條路徑的訂單操作
    func makeOrderServices(
        for launch: MigrationTestLaunch,
        writingBackTo database: any BuyLedgerDatabaseProtocol
    ) -> [OrderService] {
        let environment = launch.operations.ledger.environment
        return [
            launch.makeOrderService(for: database),
            SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service,
        ]
    }

    /// 以最新的內容為基底改第一筆訂單的備註；基底在送出前過時就重讀再存
    ///
    /// - Parameters:
    ///   - notes: 新的備註
    ///   - service: 寫入使用的訂單操作
    /// - Throws: 讀取或寫入失敗時丟出錯誤
    func saveNotes(_ notes: String, through service: OrderService) async throws {
        // 每次衝突代表另一筆存檔已經提交，20 筆裡最多衝突 19 次
        for _ in 1...20 {
            let stored = try #require(try await service.fetchOrders().first)
            do throws(OrderError) {
                try await service.saveOrder(stored.rebuilt(notes: notes), stored)
                return
            } catch {
                guard case .conflict = error else {
                    throw error
                }
            }
        }
        Issue.record("存檔一直衝突：\(notes)")
    }
}
