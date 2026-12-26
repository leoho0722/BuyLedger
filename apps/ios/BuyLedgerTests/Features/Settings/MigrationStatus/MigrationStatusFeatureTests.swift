//
//  MigrationStatusFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStatusFeature` 的單元測試，涵蓋各種模式的呈現內容、統計與每個按鈕送出的工作
@MainActor
struct MigrationStatusFeatureTests {

    // MARK: - Properties

    /// 一筆匯入記錄的問題
    nonisolated private static let issue = MigrationIssue(
        code: "duplicateOrderID",
        entity: "order",
        reference: "A0001",
        detail: ""
    )

    /// 各種模式與共用資料庫紀錄的組合
    nonisolated private static let contentCases: [ContentCase] = [
        ContentCase(mode: .notImported, ledger: .missing, orderCount: nil, issuesContent: .empty),
        ContentCase(
            mode: .notImported,
            ledger: .unreadable,
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: nil),
            issuesContent: .unavailable
        ),
        ContentCase(
            mode: .needsAttention(.insufficientSpace),
            ledger: .missing,
            orderCount: nil,
            issuesContent: .empty
        ),
        ContentCase(
            mode: .notImported,
            ledger: makeLedger(isImportCompleted: false, issues: [issue]),
            orderCount: nil,
            issuesContent: .items([issue])
        ),
        ContentCase(
            mode: .imported,
            ledger: makeLedger(isImportCompleted: true),
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: 120),
            issuesContent: .empty
        ),
        ContentCase(
            mode: .needsAttention(.repeatedFailures),
            ledger: makeLedger(isImportCompleted: false, issues: [issue]),
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: nil),
            issuesContent: .items([issue])
        ),
        ContentCase(
            mode: .needsAttention(.sharedDatabaseUnreadable),
            ledger: .unopenable,
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: nil),
            issuesContent: .unavailable
        ),
        ContentCase(
            mode: .needsAttention(.repeatedInterruptions),
            ledger: .notOpened,
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: nil),
            issuesContent: .unavailable
        ),
    ]

    // spectra-scenario: migration-diagnostics / Before any import
    // spectra-scenario: migration-diagnostics / The shared database cannot be read
    /// 驗證兩個區段分得出讀不到、還沒有內容與有內容，沒有完成的匯入不顯示共用資料庫的筆數
    ///
    /// - Parameter contentCase: 模式、共用資料庫的紀錄與預期的內容
    @Test(arguments: MigrationStatusFeatureTests.contentCases)
    func countsContent_各種模式與紀錄_分辨讀不到與沒有內容(contentCase: ContentCase) {
        // Given
        let state = MigrationStatusFeature.State(
            mode: contentCase.mode,
            report: MigrationReport(
                legacyRecordCounts: [.order: 121],
                ledger: contentCase.ledger
            )
        )

        // When
        let countsContent = state.countsContent

        // Then
        #expect(state.issuesContent == contentCase.issuesContent)
        guard let orderCount = contentCase.orderCount else {
            #expect(countsContent == .empty)
            return
        }
        guard case .items(let counts) = countsContent else {
            Issue.record("預期列出筆數，實際是 \(countsContent)")
            return
        }

        #expect(counts.map(\.entity) == DatasetEntity.allCases)
        #expect(counts.contains(orderCount))
    }

    /// 驗證還沒讀出內容時，兩個區段都是讀不到，不說成沒有問題
    @Test
    func issuesContent_還沒讀出內容_兩個區段都讀不到() {
        // Given
        let state = MigrationStatusFeature.State(mode: .importing, report: nil)

        // When
        let issuesContent = state.issuesContent

        // Then
        #expect(issuesContent == .unavailable)
        #expect(state.countsContent == .unavailable)
    }

    // spectra-scenario: migration-diagnostics / Viewing the shadow period
    /// 驗證雙重儲存開始滿 15 天時，顯示開始時間、天數與每一項次數
    @Test
    func statusReceived_雙重儲存滿十五天_顯示天數與次數() async {
        // Given
        let startTime = MigrationTestDevice.launchTime
        let shadow = ShadowStatistics(
            startedAt: EpochMilliseconds(startTime),
            writeCount: 128,
            checkCount: 40,
            mismatchCount: 0,
            queueLostCount: 0,
            lastCheckAt: EpochMilliseconds(startTime.addingTimeInterval(86_400 * 14)),
            lastCheckOutcome: .matched
        )
        let formula = FormulaCheckStatistics(checkCount: 41, mismatchCount: 1)
        let report = MigrationReport(
            legacyRecordCounts: [.order: 121],
            ledger: Self.makeLedger(isImportCompleted: true, shadow: shadow, formula: formula)
        )
        let receivedTime = startTime.addingTimeInterval(86_400 * 15)
        let store = TestStore(initialState: MigrationStatusFeature.State()) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.date.now = receivedTime
        }

        // When
        await store.send(
            .statusReceived(MigrationStatus(gate: .ready, mode: .imported, report: report))
        ) {
            $0.mode = .imported
            $0.report = report
            $0.receivedAt = receivedTime
        }

        // Then
        #expect(store.state.shadow == shadow)
        #expect(store.state.shadowDayCount == 15)
        #expect(store.state.formula == formula)
    }

    /// 驗證還沒開始雙重儲存，或讀不到共用資料庫時，不顯示統計
    ///
    /// - Parameter ledger: 共用資料庫的讀取結果
    @Test(arguments: [makeLedger(isImportCompleted: true), .missing, .unopenable])
    func shadow_還沒開始或讀不到_不顯示統計(ledger: SharedLedgerAccess) {
        // Given
        let report = MigrationReport(legacyRecordCounts: [.order: 121], ledger: ledger)

        // When
        let state = MigrationStatusFeature.State(
            mode: .imported,
            report: report,
            receivedAt: MigrationTestDevice.launchTime
        )

        // Then
        #expect(state.shadow == nil)
        #expect(state.shadowDayCount == nil)
        #expect(state.formula == nil)
        #expect(state.lastAlignment == nil)
    }

    /// 驗證只有匯入完成、正在比對，或切換之後仍在寫回時可以要求比對，其他模式下引擎不會執行
    ///
    /// - Parameters:
    ///   - mode: 引擎的模式
    ///   - isAvailable: 預期能不能要求比對
    @Test(
        arguments: [
            (nil, false),
            (.notImported, false),
            (.importing, false),
            (.imported, true),
            (.comparing, true),
            (.sharedPrimary, true),
            (.needsAttention(.photosMissing), true),
            (.needsAttention(.alignmentFailed), false),
            (.needsAttention(.repeatedInterruptions), false),
        ] as [(MigrationMode?, Bool)]
    )
    func isCheckAvailable_各種模式_只在引擎會執行時可以比對(
        mode: MigrationMode?,
        isAvailable: Bool
    ) {
        // Given
        let state = MigrationStatusFeature.State(mode: mode)

        // When
        let isCheckAvailable = state.isCheckAvailable

        // Then
        #expect(isCheckAvailable == isAvailable)
    }

    /// 驗證每次儲存是否寫入兩個資料庫：切換前看模式，切換後看有沒有寫回
    ///
    /// - Parameter example: 狀態頁收到的內容與預期的結果
    @Test(arguments: DualSavingExample.allCases)
    func isDualSaving_各種狀況_只在兩邊都寫入時成立(example: DualSavingExample) {
        // Given
        let state = MigrationStatusFeature.State(
            mode: example.mode,
            report: example.primary.map {
                MigrationReport(
                    legacyRecordCounts: nil,
                    ledger: Self.makeLedger(isImportCompleted: true),
                    primary: $0
                )
            }
        )

        // When
        let isDualSaving = state.isDualSaving

        // Then
        #expect(isDualSaving == example.isDualSaving)
        #expect(state.primaryStore == example.primary?.store)
    }

    // spectra-scenario: migration-diagnostics / A landing that removed records
    /// 驗證最近一次寫回刪除過紀錄時，顯示刪除的筆數與冷備份，問題清單列出編號
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func lastAlignment_寫回刪除過紀錄_顯示筆數備份與編號() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: ["A0001", "A0002", "A0003"].map {
                MigrationTestDevice.makeOrderRecord(id: $0)
            }
        )
        try await device.switchToSharedStore { orders in
            try await orders.removeOrder("A0002")
            try await orders.removeOrder("A0003")
        }
        let assembly = device.makeAssembly(at: MigrationTestDevice.landingTime)
        let service = assembly.makeRuntime().service
        await service.finishPreparing()

        // When
        let status = await service.refreshedStatus()
        let state = MigrationStatusFeature.State(mode: status.mode, report: status.report)

        // Then
        #expect(
            state.lastAlignment == SharedLedgerStatus.Alignment(
                completedAt: EpochMilliseconds(MigrationTestDevice.landingTime),
                counts: ReverseAlignment.Counts(removedCount: 2),
                backupName: "landing-20261225T093015123Z"
            )
        )
        guard case .items(let issues) = state.issuesContent else {
            Issue.record("預期列出問題，實際是 \(state.issuesContent)")
            return
        }
        #expect(
            issues.filter { $0.code == "alignmentRemoved" }.map(\.reference).sorted()
                == ["A0002", "A0003"]
        )
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / After a clean switch
    /// 驗證切換之後以共用資料庫為主，顯示切換時間、寫回進行中，而且可以換回前一個版本
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    nonisolated func primary_切換之後_寫回進行中且可以換回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )

        // When
        let state = await makeStateAfterLaunch(assembly)

        // Then
        #expect(state.mode == .sharedPrimary)
        #expect(
            state.report?.primary == PrimaryStoreStatus(
                store: .shared,
                switchedAt: EpochMilliseconds(MigrationTestDevice.switchTime),
                writeBack: .active
            )
        )
        #expect(state.report?.primary.isRollbackAvailable == true)
        #expect(state.orderIDsMissingPhotos == [])
        #expect(state.lastAlignment == nil)
        #expect(!state.isRecheckAvailable)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / An alignment removed a record
    /// 驗證對齊刪除過訂單時，顯示刪除的筆數與冷備份，問題清單列出編號
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    nonisolated func lastAlignment_對齊刪除過訂單_顯示筆數備份與編號() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: ["A0001", "A0002"].map { MigrationTestDevice.makeOrderRecord(id: $0) }
        )
        try await device.terminateBeforeWriteBack { orders in
            try await orders.removeOrder("A0002")
        }
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared
        )

        // When
        let state = await makeStateAfterLaunch(assembly)

        // Then
        #expect(state.mode == .sharedPrimary)
        #expect(
            state.lastAlignment == SharedLedgerStatus.Alignment(
                completedAt: EpochMilliseconds(MigrationTestDevice.landingTime),
                counts: ReverseAlignment.Counts(removedCount: 1),
                backupName: "alignment-20261225T093015123Z"
            )
        )
        #expect(state.report?.primary.writeBack == .active)
        #expect(state.report?.primary.isRollbackAvailable == true)
        guard case .items(let issues) = state.issuesContent else {
            Issue.record("預期列出問題，實際是 \(state.issuesContent)")
            return
        }
        #expect(
            issues.filter { $0.code == "alignmentRemoved" }.map(\.reference) == ["A0002"]
        )
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / A photo is missing from both stores
    /// 驗證照片在兩邊都找不到時列出訂單編號，仍然可以換回前一個版本
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    nonisolated func orderIDsMissingPhotos_照片在兩邊都找不到_列出編號且可以換回() async throws {
        // Given
        let photo = Data([1, 2, 3])
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(id: "A0005", photos: [photo])]
        )
        try await device.launchSharedBuild().terminate()
        try device.removeSharedPhotoFile(of: photo)
        try device.replaceLegacyPhotos(ofOrder: "A0005", with: [])
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared
        )

        // When
        let state = await makeStateAfterLaunch(assembly, sending: .compareStoresDaily)

        // Then
        #expect(state.mode == .needsAttention(.photosMissing))
        #expect(state.orderIDsMissingPhotos == ["A0005"])
        #expect(state.report?.primary.writeBack == .active)
        #expect(state.report?.primary.isRollbackAvailable == true)
        #expect(state.isCheckAvailable)
        #expect(state.isRecheckAvailable)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / An aborted switch
    // spectra-scenario: primary-store-switch / Opening the status screen from the blocking screen
    /// 驗證切換因為資料不同而中止時，狀態頁顯示和阻擋畫面相同的原因與兩邊的筆數，可以重新檢查、
    /// 不能比對，打開它不改變任何一邊
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    nonisolated func primary_切換中止_仍以SwiftData為主且可以重新檢查() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.changeSharedOrdersAfterEachImport()
        let checksum = try await device.legacyChecksum()
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )

        // When
        let state = await makeStateAfterLaunch(assembly)

        // Then
        let locale = Locale(identifier: "zh_TW")
        let orderCount = MigrationStatusFeature.State.RecordCount(
            entity: .order,
            legacyCount: 1,
            sharedCount: 1
        )
        #expect(state.mode == .needsAttention(.switchAborted))
        #expect(state.blockReason == .switchAborted(.switchAborted))
        #expect(
            state.attentionMessage(locale: locale)?.key
                == "launch.block.message.migrationSwitchAborted"
        )
        guard case .items(let counts) = state.countsContent else {
            Issue.record("筆數區段沒有列出紀錄：\(state.countsContent)")
            return
        }
        #expect(counts.contains(orderCount))
        #expect(state.report?.primary == PrimaryStoreStatus(store: .swiftData))
        #expect(state.isRecheckAvailable)
        #expect(!state.isCheckAvailable)
        // 第一次是 2.7.0 的匯入，第二次是切換時的重建；打開狀態頁不再匯入
        #expect(device.summaries.count == 2)
        #expect(try await device.legacyChecksum() == checksum)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Re-checking from the blocking screen
    /// 驗證匯入連續失敗三次而阻擋時，在狀態頁重新檢查只重試一次，失敗次數沒有先歸零，也不能比對
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("阻擋中在狀態頁重新檢查只重試一次", .timeLimit(.minutes(1)))
    func recheckButtonTapped_阻擋中_只重試一次() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        for _ in 1...3 {
            let launch = await device.launchSharedBuild()
            try await launch.terminate()
        }
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let state = makeState(from: await service.refreshedStatus())
        let summaryCount = device.summaries.count
        let store = makeStore(service: service, state: state)

        // When
        await store.send(.view(.recheckButtonTapped))

        // Then
        await store.finish()
        await service.waitUntilIdle()
        let status = await service.refreshedStatus()
        #expect(state.blockReason == .switchAborted(.repeatedFailures))
        #expect(!state.isCheckAvailable)
        #expect(device.summaries.count == summaryCount + 1)
        #expect(status.report?.ledger.status?.consecutiveImportFailures == 4)
        #expect(makeState(from: status).blockReason == .switchAborted(.repeatedFailures))
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證阻擋中收到狀態時帶出阻擋原因，列出讀得到的筆數、不能比對；主內容出現後清除
    @Test("阻擋中收到狀態時帶出阻擋原因且不能比對")
    func statusReceived_阻擋中_帶出阻擋原因且不能比對() async {
        // Given
        let report = MigrationReport(legacyRecordCounts: [.order: 121], ledger: .missing)
        let reason = LaunchBlockReason.switchAborted(.insufficientSpace)
        let receivedTime = MigrationTestDevice.launchTime
        let store = TestStore(initialState: MigrationStatusFeature.State()) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.date.now = receivedTime
        }

        // When
        await store.send(
            .statusReceived(
                MigrationStatus(
                    gate: .blocked(LaunchBlock(reason: reason)),
                    mode: .needsAttention(.insufficientSpace),
                    report: report
                )
            )
        ) {
            $0.mode = .needsAttention(.insufficientSpace)
            $0.report = report
            $0.receivedAt = receivedTime
            $0.blockReason = reason
        }

        // Then
        let locale = Locale(identifier: "zh_TW")
        let orderCount = MigrationStatusFeature.State.RecordCount(
            entity: .order,
            legacyCount: 121,
            sharedCount: nil
        )
        #expect(!store.state.isCheckAvailable)
        #expect(store.state.isRecheckAvailable)
        #expect(
            store.state.attentionMessage(locale: locale)?.key
                == "launch.block.message.migrationInsufficientSpace"
        )
        if case .items(let counts) = store.state.countsContent {
            #expect(counts.contains(orderCount))
        } else {
            Issue.record("筆數區段沒有列出紀錄：\(store.state.countsContent)")
        }
        await store.send(
            .statusReceived(MigrationStatus(gate: .ready, mode: .sharedPrimary, report: report))
        ) {
            $0.mode = .sharedPrimary
            $0.blockReason = nil
        }
        #expect(store.state.countsContent == .empty)
    }

    /// 驗證阻擋中按下重新檢查時送出目前原因的重試，和阻擋畫面的重試是同一件工作
    @Test("阻擋中按重新檢查送出目前原因的重試")
    func recheckButtonTapped_阻擋中_送出目前原因的重試() async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let reason = LaunchBlockReason.switchAborted(.switchAborted)
        var state = MigrationStatusFeature.State(mode: .needsAttention(.switchAborted))
        state.blockReason = reason
        let store = TestStore(initialState: state) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.migrationService.send = { request in
                requests.withValue {
                    $0.append(request)
                }
            }
        }

        // When
        await store.send(.view(.recheckButtonTapped))

        // Then
        await store.finish()
        #expect(requests.value == [.resolveBlock(.retry, reason: reason)])
    }

    // spectra-scenario: migration-diagnostics / SwiftData cannot be opened after the switch
    /// 驗證切換後 SwiftData 打不開時，不能寫回也不能換回；重新檢查不會有作用，因此不提供
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    nonisolated func primary_切換後SwiftData打不開_不能寫回也不能換回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchSharedBuild().terminate()
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared,
            isLegacyStoreAvailable: false
        )

        // When
        let state = await makeStateAfterLaunch(assembly)

        // Then
        #expect(state.mode == .needsAttention(.writeBackUnavailable))
        #expect(state.report?.primary.writeBack == .unavailable)
        #expect(state.report?.primary.isRollbackAvailable == false)
        #expect(!state.isCheckAvailable)
        #expect(!state.isRecheckAvailable)
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證對齊失敗而停止寫回時，不能換回前一個版本，但可以重新檢查
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    nonisolated func primary_對齊空間不足_停止寫回且可以重新檢查() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchSharedBuild().terminate()
        try device.changeSharedOrders()
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared,
            availableCapacity: 0
        )

        // When
        let state = await makeStateAfterLaunch(assembly, sending: .compareStoresDaily)

        // Then
        #expect(state.mode == .needsAttention(.insufficientSpace))
        #expect(state.report?.primary.writeBack == .stopped)
        #expect(state.report?.primary.isRollbackAvailable == false)
        #expect(!state.isCheckAvailable)
        #expect(state.isRecheckAvailable)
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證畫面出現後要求重新讀出內容一次，並依序顯示引擎的每個狀態
    @Test
    func task_引擎的狀態改變_要求內容並顯示每個狀態() async {
        // Given
        let (statuses, continuation) = AsyncStream.makeStream(of: MigrationStatus.self)
        let requests = LockIsolated<[MigrationRequest]>([])
        let report = MigrationReport(legacyRecordCounts: [.order: 121], ledger: .missing)
        let receivedTime = MigrationTestDevice.launchTime
        let store = TestStore(initialState: MigrationStatusFeature.State()) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.date.now = receivedTime
            $0.migrationService.statuses = { statuses }
            $0.migrationService.send = { request in
                requests.withValue {
                    $0.append(request)
                }
            }
        }

        // When
        await store.send(.view(.task))

        // Then
        continuation.yield(MigrationStatus(gate: .ready, mode: .importing))
        await store.receive(\.statusReceived) {
            $0.mode = .importing
            $0.receivedAt = receivedTime
        }
        continuation.yield(MigrationStatus(gate: .ready, mode: .imported, report: report))
        await store.receive(\.statusReceived) {
            $0.mode = .imported
            $0.report = report
        }
        continuation.finish()
        await store.finish()
        #expect(requests.value == [.refreshReport])
    }

    /// 驗證兩個視窗都在顯示時，關掉其中一個，另一個仍然收到之後的狀態
    @Test
    func task_兩個視窗關掉其中一個_另一個繼續收到狀態() async {
        // Given
        let streams = [
            AsyncStream.makeStream(of: MigrationStatus.self),
            AsyncStream.makeStream(of: MigrationStatus.self),
        ]
        let pendingStreams = LockIsolated(streams.map(\.stream))
        let receivedTime = MigrationTestDevice.launchTime
        let store = TestStore(initialState: MigrationStatusFeature.State()) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.date.now = receivedTime
            $0.migrationService.statuses = {
                pendingStreams.withValue {
                    $0.removeFirst()
                }
            }
            $0.migrationService.send = { _ in }
        }
        await store.send(.view(.task))
        let secondWindow = await store.send(.view(.task))

        // When
        await secondWindow.cancel()

        // Then
        for stream in streams {
            stream.continuation.yield(MigrationStatus(gate: .ready, mode: .imported))
        }
        await store.receive(\.statusReceived) {
            $0.mode = .imported
            $0.receivedAt = receivedTime
        }
        for stream in streams {
            stream.continuation.finish()
        }
        await store.finish()
    }

    // spectra-scenario: migration-diagnostics / Re-checking after three failures
    /// 驗證連續失敗三次後按下重新檢查，會再匯入一次，失敗次數從零重新計算
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func recheckButtonTapped_連續失敗三次之後_失敗次數歸零並再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        for _ in 1...3 {
            let assembly = device.makeAssembly()
            let service = assembly.makeRuntime().service
            await service.finishPreparing()
            service.send(.importLegacyStore)
            await service.waitUntilIdle()
            try await assembly.environment.close()
        }
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let statusBeforeRecheck = await service.refreshedStatus().report?.ledger.status
        let store = makeStore(service: service)

        // When
        await store.send(.view(.recheckButtonTapped))

        // Then
        await store.finish()
        await service.waitUntilIdle()
        let status = await service.currentStatus().report?.ledger.status
        #expect(statusBeforeRecheck?.consecutiveImportFailures == 3)
        #expect(status?.consecutiveImportFailures == 1)
        #expect(device.summaries.count == 4)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Tapping re-check repeatedly
    /// 驗證連按兩次重新檢查時，匯入依序執行，不會有兩個匯入同時讀取資料，也不會重複匯入
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func recheckButtonTapped_連按兩次_只匯入一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let store = makeStore(service: service)

        // When
        await store.send(.view(.recheckButtonTapped))
        await store.send(.view(.recheckButtonTapped))

        // Then
        await store.finish()
        await service.waitUntilIdle()
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(
            await service.currentStatus().report?.ledger.status?.recordCounts[.order] == 1
        )
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Running a comparison on demand
    /// 驗證按下立即比對後比對一次，結束時更新最後比對的時間與結果，也對照一次公式
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func compareButtonTapped_匯入完成之後_更新最後比對的時間與結果() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let store = makeStore(service: service)

        // When
        await store.send(.view(.compareButtonTapped))

        // Then
        await store.finish()
        await service.waitUntilIdle()
        let status = try #require(await service.currentStatus().report?.ledger.status)
        #expect(status.shadow.checkCount == 1)
        #expect(status.shadow.lastCheckAt == EpochMilliseconds(MigrationTestDevice.launchTime))
        #expect(status.shadow.lastCheckOutcome == .matched)
        #expect(status.formula.checkCount == 1)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Tapping compare-now during a comparison
    /// 驗證比對途中連按兩次立即比對，結束後只再比對一次
    @Test(.timeLimit(.minutes(1)))
    func compareButtonTapped_比對途中連按兩次_只再比對一次() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.compareStores)
        _ = await starts.next()
        let store = TestStore(initialState: MigrationStatusFeature.State(mode: .comparing)) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.migrationService.send = { engine.send($0) }
        }

        // When
        await store.send(.view(.compareButtonTapped)).finish()
        await store.send(.view(.compareButtonTapped)).finish()
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let performedRequests = await probe.performedRequests
        #expect(performedRequests == [.compareStores, .compareStores])
    }

    /// 驗證按下立即對照後只對照公式，不比對資料庫
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func checkFormulasButtonTapped_匯入完成之後_只對照公式() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let store = makeStore(service: service)

        // When
        await store.send(.view(.checkFormulasButtonTapped))

        // Then
        await store.finish()
        await service.waitUntilIdle()
        let status = try #require(await service.currentStatus().report?.ledger.status)
        #expect(status.formula.checkCount == 1)
        #expect(status.shadow.checkCount == 0)
        try await assembly.environment.close()
        try device.remove()
    }
}

// MARK: - Nested Types

extension MigrationStatusFeatureTests {

    /// 模式與共用資料庫的紀錄，以及兩個區段預期的內容
    struct ContentCase: Sendable {

        /// 引擎的模式
        let mode: MigrationMode

        /// 共用資料庫的讀取結果
        let ledger: SharedLedgerAccess

        /// 預期的訂單筆數；筆數區段只顯示說明時為 `nil`
        let orderCount: MigrationStatusFeature.State.RecordCount?

        /// 預期的問題區段內容
        let issuesContent: MigrationStatusFeature.State.SectionContent<MigrationIssue>
    }

    /// 是否寫入兩個資料庫的一種狀況
    enum DualSavingExample: CaseIterable, Sendable {

        /// 還沒讀出內容
        case notLoaded

        /// 還沒匯入
        case notImported

        /// 匯入完成
        case imported

        /// 切換中止，只寫 SwiftData
        case switchAborted

        /// 已經切換，每次寫入都寫回
        case writingBack

        /// 已經切換，有照片在兩邊都找不到，仍然寫回
        case photosMissing

        /// 已經切換，停止寫回
        case writeBackStopped

        /// 已經切換，SwiftData 打不開
        case writeBackUnavailable

        /// 引擎的模式
        var mode: MigrationMode? {
            switch self {
            case .notLoaded:
                nil

            case .notImported:
                .notImported

            case .imported:
                .imported

            case .switchAborted:
                .needsAttention(.switchAborted)

            case .writingBack:
                .sharedPrimary

            case .photosMissing:
                .needsAttention(.photosMissing)

            case .writeBackStopped:
                .needsAttention(.alignmentFailed)

            case .writeBackUnavailable:
                .needsAttention(.writeBackUnavailable)
            }
        }

        /// 目前以哪一個資料庫為主，還沒讀出時為 `nil`
        var primary: PrimaryStoreStatus? {
            switch self {
            case .notLoaded:
                nil

            case .notImported, .imported, .switchAborted:
                PrimaryStoreStatus(store: .swiftData)

            case .writingBack, .photosMissing:
                PrimaryStoreStatus(store: .shared, writeBack: .active)

            case .writeBackStopped:
                PrimaryStoreStatus(store: .shared, writeBack: .stopped)

            case .writeBackUnavailable:
                PrimaryStoreStatus(store: .shared, writeBack: .unavailable)
            }
        }

        /// 預期是否寫入兩個資料庫
        var isDualSaving: Bool {
            switch self {
            case .imported, .writingBack, .photosMissing:
                true

            case .notLoaded, .notImported, .switchAborted, .writeBackStopped,
                 .writeBackUnavailable:
                false
            }
        }
    }
}

// MARK: - Private Method

private extension MigrationStatusFeatureTests {

    /// 組出訂單有 120 筆的共用資料庫紀錄
    ///
    /// - Parameters:
    ///   - isImportCompleted: 匯入是否完成
    ///   - issues: 記錄過的問題
    ///   - shadow: 雙重儲存與比對的統計
    ///   - formula: 公式對照的統計
    /// - Returns: 讀得出狀態的讀取結果
    nonisolated static func makeLedger(
        isImportCompleted: Bool,
        issues: [MigrationIssue] = [],
        shadow: ShadowStatistics = ShadowStatistics(),
        formula: FormulaCheckStatistics = FormulaCheckStatistics()
    ) -> SharedLedgerAccess {
        .readable(
            SharedLedgerStatus(
                importCompletedAt: isImportCompleted ? EpochMilliseconds(1_000) : nil,
                lastImportOutcome: nil,
                consecutiveImportFailures: 0,
                switchedAt: nil,
                landedAt: nil,
                recordCounts: [.order: 120],
                issues: issues,
                shadow: shadow,
                formula: formula
            )
        )
    }

    /// 啟動 App 並做完一件工作，取得狀態頁收到的內容
    ///
    /// - Parameters:
    ///   - assembly: 這次啟動的組裝
    ///   - request: 進入主內容之後執行的工作，`nil` 時只重新讀出內容
    /// - Returns: 狀態頁的內容
    nonisolated func makeStateAfterLaunch(
        _ assembly: MigrationAssembly,
        sending request: MigrationRequest? = nil
    ) async -> MigrationStatusFeature.State {
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        if let request {
            service.send(request)
        }
        await service.waitUntilIdle()
        return makeState(from: await service.refreshedStatus())
    }

    /// 依引擎的狀態組出狀態頁的內容，阻擋中時帶著阻擋原因
    ///
    /// - Parameter status: 引擎目前的狀態
    /// - Returns: 狀態頁的內容
    nonisolated func makeState(from status: MigrationStatus) -> MigrationStatusFeature.State {
        var state = MigrationStatusFeature.State(mode: status.mode, report: status.report)
        if case .blocked(let block) = status.gate {
            state.blockReason = block.reason
        }
        return state
    }

    /// 建立使用指定遷移服務的狀態頁 store
    ///
    /// - Parameters:
    ///   - service: 遷移服務
    ///   - state: 狀態頁一開始的內容
    /// - Returns: 狀態頁的 `TestStore`
    func makeStore(
        service: MigrationService,
        state: MigrationStatusFeature.State = MigrationStatusFeature.State()
    ) -> TestStoreOf<MigrationStatusFeature> {
        TestStore(initialState: state) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.migrationService = service
        }
    }
}
