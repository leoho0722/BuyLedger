//
//  MigrationStatusViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStatusViewState` 的單元測試，涵蓋各種模式的呈現內容、說明、阻擋原因與可以使用的按鈕
struct MigrationStatusViewStateTests {

    // MARK: - Properties

    /// 一筆匯入記錄的問題
    private static let issue = MigrationIssue(
        code: "duplicateOrderID",
        entity: "order",
        reference: "A0001",
        detail: ""
    )

    /// 各種模式與共用資料庫紀錄的組合
    private static let contentCases: [ContentCase] = [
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
            ledger: .readable(SharedLedgerStatus(isImportCompleted: false, issues: [issue])),
            orderCount: nil,
            issuesContent: .items([issue])
        ),
        ContentCase(
            mode: .sharedPrimary,
            ledger: .readable(SharedLedgerStatus(isImportCompleted: true)),
            orderCount: .init(entity: .order, legacyCount: 120, sharedCount: 120),
            issuesContent: .empty
        ),
        ContentCase(
            mode: .sharedPrimary,
            ledger: .readable(SharedLedgerStatus(isImportCompleted: true, importedOrderCount: nil)),
            orderCount: .init(entity: .order, legacyCount: nil, sharedCount: nil),
            issuesContent: .empty
        ),
        ContentCase(
            mode: .needsAttention(.switchAborted),
            ledger: .readable(SharedLedgerStatus(isImportCompleted: true, issues: [issue])),
            orderCount: .init(entity: .order, legacyCount: 120, sharedCount: 120),
            issuesContent: .items([issue])
        ),
        ContentCase(
            mode: .needsAttention(.repeatedFailures),
            ledger: .readable(SharedLedgerStatus(isImportCompleted: false, issues: [issue])),
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: nil),
            issuesContent: .items([issue])
        ),
        ContentCase(
            mode: .needsAttention(.sharedLedgerUnreadable),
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

    /// 各種模式與共用資料庫紀錄的說明
    private static let messageCases: [MessageCase] = [
        MessageCase(mode: nil, ledger: nil, expectedKey: nil),
        MessageCase(
            mode: .notImported,
            ledger: .missing,
            expectedKey: "settings.migration.message.purpose"
        ),
        MessageCase(
            mode: .importing,
            ledger: nil,
            expectedKey: "settings.migration.message.purpose"
        ),
        MessageCase(mode: .sharedPrimary, ledger: nil, expectedKey: nil),
        MessageCase(mode: .sharedPrimary, ledger: .unreadable, expectedKey: nil),
        MessageCase(
            mode: .sharedPrimary,
            ledger: .readable(SharedLedgerStatus(isImportCompleted: true)),
            expectedKey: "settings.migration.message.migrated"
        ),
        MessageCase(
            mode: .sharedPrimary,
            ledger: .readable(SharedLedgerStatus(isImportCompleted: false)),
            expectedKey: "settings.migration.message.startedEmpty"
        ),
        MessageCase(
            mode: .needsAttention(.legacyStoreUnavailable),
            ledger: .missing,
            expectedKey: "launch.block.message.migrationLegacyStoreUnavailable"
        ),
    ]

    // spectra-scenario: migration-diagnostics / After a completed import
    // spectra-scenario: migration-diagnostics / A legacy store waiting for import
    // spectra-scenario: migration-diagnostics / The shared database cannot be read before the switch
    /// 驗證兩個區段分得出讀不到、還沒有內容與有內容；匯入完成後兩邊都是匯入當時的筆數，完成之前不顯示共用資料庫的筆數
    ///
    /// - Parameter contentCase: 模式、共用資料庫的紀錄與預期的內容
    @Test(arguments: MigrationStatusViewStateTests.contentCases)
    func countsContent_各種模式與紀錄_分辨讀不到與沒有內容(contentCase: ContentCase) {
        // Given
        let state = MigrationStatusViewState(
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
        let state = MigrationStatusViewState(mode: .importing, report: nil)

        // When
        let issuesContent = state.issuesContent

        // Then
        #expect(issuesContent == .unavailable)
        #expect(state.countsContent == .unavailable)
        #expect(!state.showsMovedAsideLedgers)
    }

    /// 驗證每一種狀態都先說明資料能不能正常使用；讀不出共用資料庫時不說成正常
    ///
    /// - Parameter messageCase: 模式、共用資料庫的紀錄與預期的說明
    @Test(arguments: MigrationStatusViewStateTests.messageCases)
    func statusMessage_各種模式與紀錄_說明資料能不能正常使用(messageCase: MessageCase) {
        // Given
        let state = MigrationStatusViewState(
            mode: messageCase.mode,
            report: messageCase.ledger.map {
                MigrationReport(legacyRecordCounts: nil, ledger: $0)
            }
        )

        // When
        let message = state.statusMessage(locale: Locale(identifier: "zh_TW"))

        // Then
        #expect(message?.key == messageCase.expectedKey)
    }

    // spectra-scenario: migration-diagnostics / A ledger that was started empty
    /// 驗證匯入過才說明筆數是匯入當時的，從空白開始的帳本不當成等待匯入
    @Test
    func isStartedEmpty_沒有匯入過的帳本_不說明匯入時的筆數() {
        // Given
        let imported = makeState(ledger: .readable(SharedLedgerStatus(isImportCompleted: true)))
        let startedEmpty = makeState(
            ledger: .readable(SharedLedgerStatus(isImportCompleted: false))
        )
        let unreadable = makeState(ledger: .unreadable)

        // When
        let isStartedEmpty = [imported, startedEmpty, unreadable].map(\.isStartedEmpty)

        // Then
        #expect(isStartedEmpty == [false, true, false])
        #expect(imported.showsImportedCounts)
        #expect(!startedEmpty.showsImportedCounts)
        #expect(!unreadable.showsImportedCounts)
    }

    /// 驗證有移開保留的共用資料庫，或讀不到有沒有時才顯示那個區段
    ///
    /// - Parameters:
    ///   - ledgers: 移開保留的共用資料庫，讀不到時為 `nil`
    ///   - isShown: 預期是否顯示
    @Test(
        arguments: [
            ([], false),
            ([MovedAsideLedger(movedAt: nil)], true),
            (nil, true),
        ] as [([MovedAsideLedger]?, Bool)]
    )
    func showsMovedAsideLedgers_各種讀取結果_有內容或讀不到才顯示(
        ledgers: [MovedAsideLedger]?,
        isShown: Bool
    ) {
        // Given
        let state = MigrationStatusViewState(
            mode: .sharedPrimary,
            report: MigrationReport(
                legacyRecordCounts: nil,
                ledger: .missing,
                movedAsideLedgers: ledgers
            )
        )

        // When
        let showsMovedAsideLedgers = state.showsMovedAsideLedgers

        // Then
        #expect(showsMovedAsideLedgers == isShown)
    }

    // spectra-scenario: migration-diagnostics / After the retirement
    /// 驗證切換並退役之後列出匯入時的筆數、切換與退役的時間，不需要重新檢查
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.hangLimit))
    func receive_切換並退役之後_列出切換與退役的時間() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        let assembly = device.makeAssembly(at: MigrationTestValues().switchTime)

        // When
        let state = await makeStateAfterLaunch(assembly)

        // Then
        let switchedAt = EpochMilliseconds(MigrationTestValues().switchTime)
        let retirement = LegacyStoreRetirement(stoppedAt: switchedAt, dataThrough: switchedAt)
        #expect(state.mode == .sharedPrimary)
        #expect(state.report?.switchedAt == switchedAt)
        #expect(state.report?.retirement == retirement)
        #expect(state.report?.movedAsideLedgers == [])
        #expect(state.issuesContent == .empty)
        #expect(!state.isRecheckAvailable)
        #expect(orderCount(in: state) == makeOrderCount(legacy: 1, shared: 1))
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / After a completed import
    /// 驗證切換之後的啟動不開啟 SwiftData，新增訂單後兩邊仍是匯入當時的筆數，也列出匯入完成的時間
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.hangLimit))
    func countsContent_切換之後再啟動_仍是匯入當時的筆數() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        let firstLaunch = await device.launch()
        try await firstLaunch.orders.putOrder(.fixture(id: "B0001"))
        try await firstLaunch.terminate()
        let assembly = device.makeAssembly(
            at: MigrationTestValues().nextDayTime,
            isLegacyStoreAvailable: false
        )

        // When
        let state = await makeStateAfterLaunch(assembly)

        // Then
        let status = try #require(state.report?.ledger.status)
        #expect(state.mode == .sharedPrimary)
        #expect(status.orderCount == 2)
        #expect(status.importCompletedAt == EpochMilliseconds(MigrationTestValues().switchTime))
        #expect(orderCount(in: state) == makeOrderCount(legacy: 1, shared: 1))
        #expect(!state.isRecheckAvailable)
        #expect(device.legacyStoreOpenings.last == 0)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Opening the status screen from the blocking screen
    /// 驗證切換因為資料不同而中止時，狀態頁顯示和阻擋畫面相同的原因與匯入時的筆數，可以重新檢查，
    /// 打開它不改變任何一邊
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.hangLimit))
    func receive_切換中止_顯示阻擋的原因且可以重新檢查() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.importLegacyStore()
        try device.changeSharedOrdersAfterEachImport()
        let checksum = try await device.legacyChecksum()
        let assembly = device.makeAssembly(
            at: MigrationTestValues().switchTime
        )

        // When
        let state = await makeStateAfterLaunch(assembly)

        // Then
        let locale = Locale(identifier: "zh_TW")
        #expect(state.mode == .needsAttention(.switchAborted))
        #expect(state.blockReason == .switchNotCompleted(.switchAborted))
        #expect(
            state.statusMessage(locale: locale)?.key
                == "launch.block.message.migrationSwitchAborted"
        )
        #expect(orderCount(in: state) == makeOrderCount(legacy: 1, shared: 1))
        #expect(state.report?.switchedAt == nil)
        #expect(state.report?.retirement == nil)
        #expect(state.isRecheckAvailable)
        // 第一次是之前的匯入，第二次是切換時的重建；打開狀態頁不再匯入
        #expect(device.summaries.count == 2)
        #expect(try await device.legacyChecksum() == checksum)
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證阻擋中收到狀態時帶出阻擋原因，列出讀得到的筆數；主內容出現後清除
    @Test("阻擋中收到狀態時帶出阻擋原因")
    func receive_阻擋中_帶出阻擋原因() {
        // Given
        let report = MigrationReport(legacyRecordCounts: [.order: 121], ledger: .missing)
        let reason = LaunchBlockReason.switchNotCompleted(.insufficientSpace)
        var state = MigrationStatusViewState()

        // When
        state.receive(
            MigrationStatus(
                gate: .blocked(LaunchBlock(reason: reason)),
                mode: .needsAttention(.insufficientSpace),
                report: report
            )
        )
        let blockedState = state
        state.receive(MigrationStatus(gate: .ready, mode: .sharedPrimary, report: report))

        // Then
        #expect(
            blockedState == MigrationStatusViewState(
                mode: .needsAttention(.insufficientSpace),
                report: report,
                blockReason: reason
            )
        )
        #expect(blockedState.isRecheckAvailable)
        #expect(
            blockedState.statusMessage(locale: Locale(identifier: "zh_TW"))?.key
                == "launch.block.message.migrationInsufficientSpace"
        )
        #expect(orderCount(in: blockedState) == makeOrderCount(legacy: 121, shared: nil))
        #expect(state.mode == .sharedPrimary)
        #expect(state.blockReason == nil)
        #expect(state.countsContent == .empty)
    }

    /// 驗證從阻擋畫面打開時，收到引擎的狀態之前就顯示同一個原因；由設定頁打開時沒有內容
    ///
    /// - Parameters:
    ///   - blockReason: 打開時的阻擋原因
    ///   - expected: 預期一開始的內容
    @Test(
        "從阻擋畫面打開時一開始就顯示同一個原因",
        arguments: [
            (nil, MigrationStatusViewState()),
            (
                .switchNotCompleted(.insufficientSpace),
                MigrationStatusViewState(
                    mode: .needsAttention(.insufficientSpace),
                    blockReason: .switchNotCompleted(.insufficientSpace)
                )
            ),
            (
                .newerState,
                MigrationStatusViewState(
                    mode: .needsAttention(.newerStateFile),
                    blockReason: .newerState
                )
            ),
        ] as [(LaunchBlockReason?, MigrationStatusViewState)]
    )
    func init_由阻擋畫面打開_一開始就顯示同一個原因(
        blockReason: LaunchBlockReason?,
        expected: MigrationStatusViewState
    ) {
        // When
        let state = MigrationStatusViewState(openedFrom: blockReason)

        // Then
        #expect(state == expected)
    }
}

// MARK: - Nested Types

extension MigrationStatusViewStateTests {

    /// 模式與共用資料庫的紀錄，以及兩個區段預期的內容
    struct ContentCase: Sendable {

        /// 引擎的模式
        let mode: MigrationMode

        /// 共用資料庫的讀取結果
        let ledger: SharedLedgerAccess

        /// 預期的訂單筆數；筆數區段只顯示說明時為 `nil`
        let orderCount: MigrationStatusViewState.RecordCount?

        /// 預期的問題區段內容
        let issuesContent: MigrationStatusViewState.SectionContent<MigrationIssue>
    }

    /// 模式與共用資料庫的紀錄，以及預期的說明
    struct MessageCase: Sendable {

        /// 引擎的模式，還沒收到時為 `nil`
        let mode: MigrationMode?

        /// 共用資料庫的讀取結果，還沒讀出內容時為 `nil`
        let ledger: SharedLedgerAccess?

        /// 預期說明的字串鍵，不說明時為 `nil`
        let expectedKey: String?
    }
}

// MARK: - Init

private extension SharedLedgerStatus {

    /// 建立訂單目前有 122 筆的共用資料庫紀錄
    ///
    /// - Parameters:
    ///   - isImportCompleted: 匯入是否完成
    ///   - importedOrderCount: 匯入完成時的訂單筆數，讀不懂時為 `nil`；沒有完成時不使用
    ///   - issues: 記錄過的問題
    init(
        isImportCompleted: Bool,
        importedOrderCount: Int? = 120,
        issues: [MigrationIssue] = []
    ) {
        self.init(
            importCompletedAt: isImportCompleted ? EpochMilliseconds(1_000) : nil,
            lastImportOutcome: nil,
            consecutiveImportFailures: 0,
            switchedAt: nil,
            landedAt: nil,
            recordCounts: [.order: 122],
            issues: issues,
            importedRecordCounts: isImportCompleted
                ? importedOrderCount.map { [.order: $0] }
                : nil
        )
    }
}

// MARK: - Private Method

private extension MigrationStatusViewStateTests {

    /// 組出以共用資料庫為主時的內容
    ///
    /// - Parameter ledger: 共用資料庫的讀取結果
    /// - Returns: 狀態頁的內容
    func makeState(ledger: SharedLedgerAccess) -> MigrationStatusViewState {
        MigrationStatusViewState(
            mode: .sharedPrimary,
            report: MigrationReport(legacyRecordCounts: nil, ledger: ledger)
        )
    }

    /// 組出訂單的筆數
    ///
    /// - Parameters:
    ///   - legacyCount: SwiftData 的筆數
    ///   - sharedCount: 共用資料庫的筆數
    /// - Returns: 訂單在兩個資料庫的筆數
    func makeOrderCount(
        legacy legacyCount: Int?,
        shared sharedCount: Int?
    ) -> MigrationStatusViewState.RecordCount {
        MigrationStatusViewState.RecordCount(
            entity: .order,
            legacyCount: legacyCount,
            sharedCount: sharedCount
        )
    }

    /// 取出筆數區段列出的訂單筆數
    ///
    /// - Parameter state: 狀態頁的內容
    /// - Returns: 訂單在兩個資料庫的筆數，沒有列出筆數時為 `nil`
    func orderCount(in state: MigrationStatusViewState) -> MigrationStatusViewState.RecordCount? {
        guard case .items(let counts) = state.countsContent else {
            return nil
        }
        return counts.first { $0.entity == .order }
    }

    /// 啟動 App 並取得狀態頁收到的內容，阻擋中時帶著阻擋原因
    ///
    /// - Parameter assembly: 這次啟動的組裝
    /// - Returns: 狀態頁的內容
    func makeStateAfterLaunch(_ assembly: MigrationAssembly) async -> MigrationStatusViewState {
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        var state = MigrationStatusViewState()
        state.receive(await service.refreshStatus())
        return state
    }
}
