//
//  LedgerQueryFaultTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

#if DEBUG

/// UI 測試注入的帳本讀取失敗，經共用 Store 看查詢結果的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LedgerQueryFaultTests {

    /// 驗證每次都失敗、只有第一次失敗與沒有注入時，第一次讀取與重試的結果
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數
    ///   - expected: 第一次讀取與重試的結果
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test(
        "依啟動參數每次失敗、只有第一次失敗或照常讀取",
        arguments: [
            (["-BLUITest", "-BLUITestLoadFailure", "orders"], [.failed, .failed]),
            (
                ["-BLUITest", "-BLUITestLoadFailure", "ordersFirstReadOnly"],
                [.failed, .loaded(["Amy"])]
            ),
            (
                ["-BLUITest", "-BLUITestLoadFailure", "campaigns"],
                [.loaded(["Amy"]), .loaded(["Amy"])]
            ),
            (["-BLUITestLoadFailure", "orders"], [.loaded(["Amy"]), .loaded(["Amy"])]),
        ] as [([String], [QueryOutcome?])]
    )
    func injectLedgerQueryFault_各種啟動參數_讀取與重試的結果符合預期(
        arguments: [String],
        expected: [QueryOutcome?]
    ) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let orders = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            try await orders.createOrder(makeOrder(id: "A1"))
            BLUITestHarness.injectLedgerQueryFaultIfNeeded(
                into: environment.object,
                configuration: BLUITestConfiguration(arguments: arguments)
            )
            let facade = environment.object.makeCustomersStore()

            // When
            let firstOutcome = try await waitForOutcome(of: facade)
            facade.send(intent: SharedPresentation.customers.CustomersIntent.RetryRequested.shared)
            let retriedOutcome = try await waitForOutcome(of: facade)
            facade.close()

            // Then
            #expect([firstOutcome, retriedOutcome] == expected)
        }
    }

    /// 驗證開團或主檔讀取失敗時只有對應的畫面失敗，另一個畫面照常讀取
    ///
    /// - Parameters:
    ///   - target: `-BLUITestLoadFailure` 的值
    ///   - expected: 開團清單與商品類別管理頁的讀取是否失敗
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test(
        "開團與主檔的讀取各自失敗，不影響另一個畫面",
        arguments: [
            ("campaigns", [true, false]),
            ("lookups", [false, true]),
        ] as [(String, [Bool?])]
    )
    func injectLedgerQueryFault_開團或主檔失敗_只有對應的畫面失敗(
        target: String,
        expected: [Bool?]
    ) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            BLUITestHarness.injectLedgerQueryFaultIfNeeded(
                into: environment.object,
                configuration: BLUITestConfiguration(
                    arguments: ["-BLUITest", "-BLUITestLoadFailure", target]
                )
            )
            let campaigns = environment.object.makeCampaignListStore()
            let categories = environment.object.makeLookupManagementStore(kind: .CATEGORY)

            // When
            let haveCampaignsFailed = try await waitForFailure(of: campaigns)
            let haveCategoriesFailed = try await waitForFailure(of: categories)
            campaigns.close()
            categories.close()

            // Then
            #expect([haveCampaignsFailed, haveCategoriesFailed] == expected)
        }
    }

    /// 驗證要求延遲時，每次讀取都等完啟動參數的秒數才失敗，等待途中仍是載入中
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("要求延遲時每次讀取都等完指定的秒數才失敗")
    func injectLedgerQueryFault_要求延遲_等完指定的秒數才失敗() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let durations = LockedValue<[Duration]>([])
            let sleepStarted = Signal()
            let sleepFinished = Signal()
            BLUITestHarness.injectLedgerQueryFaultIfNeeded(
                into: environment.object,
                configuration: BLUITestConfiguration(
                    arguments: [
                        "-BLUITest",
                        "-BLUITestLoadFailure",
                        "ordersDelayed",
                        "-BLUITestReadDelaySeconds",
                        "8",
                    ]
                ),
                sleep: { duration in
                    durations.withValue {
                        $0.append(duration)
                    }
                    sleepStarted.send()
                    await sleepFinished.wait()
                }
            )
            let facade = environment.object.makeCustomersStore()

            // When
            await sleepStarted.wait()
            let outcomeDuringSleep = QueryOutcome(facade.currentState())
            sleepFinished.send()
            let firstOutcome = try await waitForOutcome(of: facade)
            facade.send(intent: SharedPresentation.customers.CustomersIntent.RetryRequested.shared)
            let retriedOutcome = try await waitForOutcome(of: facade)
            facade.close()

            // Then
            #expect(outcomeDuringSleep == nil)
            #expect(firstOutcome == .failed)
            #expect(retriedOutcome == .failed)
            #expect(durations.value == [.seconds(8), .seconds(8)])
        }
    }

    /// 驗證只有第一次失敗時，等完啟動參數的秒數才失敗；一起等待的兩個畫面看到同一次失敗，重試不等待也不失敗
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("只有第一次失敗時，一起等待的兩個畫面看到同一次失敗")
    func injectLedgerQueryFault_只有第一次失敗_一起等待的畫面看到同一次失敗() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let orders = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            try await orders.createOrder(makeOrder(id: "A1"))
            let durations = LockedValue<[Duration]>([])
            let sleepStarted = Signal()
            let sleepFinished = Signal()
            BLUITestHarness.injectLedgerQueryFaultIfNeeded(
                into: environment.object,
                configuration: BLUITestConfiguration(
                    arguments: [
                        "-BLUITest",
                        "-BLUITestLoadFailure",
                        "ordersFirstReadOnly",
                        "-BLUITestReadDelaySeconds",
                        "20",
                    ]
                ),
                sleep: { duration in
                    durations.withValue {
                        $0.append(duration)
                    }
                    sleepStarted.send()
                    await sleepFinished.wait()
                }
            )

            // When
            // 兩個畫面都在讀取開始之前訂閱；讀取失敗之後才訂閱的畫面會重新讀取
            let firstFacade = environment.object.makeCustomersStore()
            let secondFacade = environment.object.makeCustomersStore()
            await sleepStarted.wait()
            sleepFinished.send()
            let firstOutcome = try await waitForOutcome(of: firstFacade)
            let secondOutcome = try await waitForOutcome(of: secondFacade)
            secondFacade.send(
                intent: SharedPresentation.customers.CustomersIntent.RetryRequested.shared
            )
            let retriedOutcome = try await waitForOutcome(of: secondFacade)
            firstFacade.close()
            secondFacade.close()

            // Then
            #expect(firstOutcome == .failed)
            #expect(secondOutcome == .failed)
            #expect(retriedOutcome == .loaded(["Amy"]))
            #expect(durations.value == [.seconds(20)])
        }
    }

    // spectra-scenario: ui-test-launch-harness / A delayed failure without a valid duration applies no built-in delay
    /// 驗證要求延遲卻沒有有效的秒數時不等待，直接失敗
    ///
    /// - Parameter delayArguments: 指定秒數的啟動參數
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test(
        "沒有有效的秒數時不等待，直接失敗",
        arguments: [
            [],
            ["-BLUITestReadDelaySeconds"],
            ["-BLUITestReadDelaySeconds", "0"],
        ] as [[String]]
    )
    func injectLedgerQueryFault_沒有有效的秒數_不等待直接失敗(delayArguments: [String]) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let durations = LockedValue<[Duration]>([])
            BLUITestHarness.injectLedgerQueryFaultIfNeeded(
                into: environment.object,
                configuration: BLUITestConfiguration(
                    arguments: ["-BLUITest", "-BLUITestLoadFailure", "ordersDelayed"]
                        + delayArguments
                ),
                sleep: { duration in
                    durations.withValue {
                        $0.append(duration)
                    }
                }
            )
            let facade = environment.object.makeCustomersStore()

            // When
            let outcome = try await waitForOutcome(of: facade)
            facade.close()

            // Then
            #expect(outcome == .failed)
            #expect(durations.value == [])
        }
    }

    // spectra-scenario: ui-test-launch-harness / A failing order read does not block the launch
    /// 驗證查詢每次都失敗時，匯入、切換、比對與之後寫入的寫回仍然完成，沒有留下疑點
    ///
    /// - Throws: 建立裝置、寫入訂單、讀取串流、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("訂單查詢失敗時仍完成切換、比對與寫回")
    func injectLedgerQueryFault_每次都失敗_切換比對與寫回仍然完成() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let configuration = BLUITestConfiguration(
            arguments: [
                "-BLUITest",
                "-BLUITestLoadFailure",
                "orders",
                "-BLUITestMigration",
                "switched",
            ]
        )
        let assembly = device.makeAssembly(buildPrimaryStore: .shared, requiresWriteBack: true)
        let environment = KotlinReference(assembly.environment)
        BLUITestHarness.injectLedgerQueryFaultIfNeeded(
            into: environment.object,
            configuration: configuration
        )
        let runtime = assembly.makeRuntime()
        let service = BLUITestHarness.applyMigrationPolicy(
            to: runtime.service,
            environment: environment,
            configuration: configuration
        )
        let orders = SharedOrderTestAccess(
            environment: environment,
            makeUUID: { UUID() },
            writeRunner: runtime.mirroring.writeRunner,
            requestPhotoRepair: runtime.mirroring.requestPhotoRepair
        )
        .service

        // When
        let gate = await service.finishPreparing()
        let facade = environment.object.makeCustomersStore()
        let outcome = try await waitForOutcome(of: facade)
        try await orders.createOrder(makeOrder(id: "A2"))
        await service.waitUntilIdle()
        let status = await service.refreshedStatus()
        facade.close()

        // Then
        let report = try #require(status.report)
        let ledger = try #require(report.ledger.status)
        #expect(outcome == .failed)
        #expect(gate == .ready)
        #expect(status.mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(ledger.shadow.lastCheckOutcome == .matched)
        #expect(ledger.issues.isEmpty)
        #expect(ledger.recordCounts[.order] == 2)
        #expect(report.legacyRecordCounts == ledger.recordCounts)
        #expect(runtime.mirroring.coordinator.suspicion == nil)
        try await environment.object.close()
        try device.remove()
    }
}

// MARK: - Nested Types

extension LedgerQueryFaultTests {

    /// 客戶頁的共用 Store 收到的查詢結果
    enum QueryOutcome: Equatable, Sendable {

        /// 讀取失敗
        case failed

        /// 讀到訂單
        ///
        /// - Parameter customerNames: 依畫面順序排列的客戶姓名
        case loaded(_ customerNames: [String])

        /// 由客戶頁的狀態建立
        ///
        /// - Parameter state: 客戶頁的狀態；還在載入時結果為 `nil`
        init?(_ state: SharedPresentation.customers.CustomersState) {
            switch state.content.sealedType() {
            case .loading:
                return nil

            case .failed:
                self = .failed

            case .loaded(let loaded):
                self = .loaded(loaded.value.customers.map(\.name))
            }
        }
    }
}

// MARK: - Private Method

private extension LedgerQueryFaultTests {

    /// 等到目前這次讀取有結果
    ///
    /// - Parameter facade: 客戶頁的共用 Store
    /// - Returns: 查詢結果；串流先結束時為 `nil`
    /// - Throws: 讀取串流失敗時丟出錯誤
    func waitForOutcome(
        of facade: SharedPresentation.customers.CustomersStoreFacade
    ) async throws -> QueryOutcome? {
        for try await state in facade.state.asAsyncSequence() {
            if let outcome = QueryOutcome(state) {
                return outcome
            }
        }
        return nil
    }

    /// 等到開團清單第一次讀取有結果
    ///
    /// - Parameter facade: 開團清單的共用 Store
    /// - Returns: 讀取是否失敗；串流先結束時為 `nil`
    /// - Throws: 讀取串流失敗時丟出錯誤
    func waitForFailure(
        of facade: SharedPresentation.campaigns.CampaignListStoreFacade
    ) async throws -> Bool? {
        for try await state in facade.state.asAsyncSequence() {
            switch state.content.sealedType() {
            case .loading:
                continue

            case .failed:
                return true

            case .loaded:
                return false
            }
        }
        return nil
    }

    /// 等到主檔管理頁第一次讀取有結果
    ///
    /// - Parameter facade: 主檔管理頁的共用 Store
    /// - Returns: 讀取是否失敗；串流先結束時為 `nil`
    /// - Throws: 讀取串流失敗時丟出錯誤
    func waitForFailure(
        of facade: SharedPresentation.lookups.management.LookupManagementStoreFacade
    ) async throws -> Bool? {
        for try await state in facade.state.asAsyncSequence() {
            switch state.content.sealedType() {
            case .loading:
                continue

            case .failed:
                return true

            case .loaded:
                return false
            }
        }
        return nil
    }

    /// 建立客戶是 Amy、不引用任何主檔的訂單
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 訂單
    func makeOrder(id: String) -> LedgerOrder {
        LedgerOrder.fixture(
            id: id,
            customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .regular),
            orderSource: "",
            paymentMethod: ""
        )
    }
}

#endif
