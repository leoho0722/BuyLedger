//
//  SharedWriteThenTCAEditTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedPresentation
import ComposableArchitecture
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// 共用 Store 的管理頁改寫訂單之後，由 TCA 的訂單編輯存檔的整合測試
///
/// 使用正式的 Service 與以共用資料庫為主的組裝，每筆寫入都會寫回 SwiftData
///
/// - Note: 通知或狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LateWriteFailureClient.reportNoFailures),
    .timeLimit(.minutes(1))
)
struct SharedWriteThenTCAEditTests {

    // MARK: - Properties

    /// 管理頁寫入之前的帳本
    private let original = LedgerContent(
        category: "服飾",
        paymentMethod: PaymentMethodInfo(name: "轉帳", isCardless: false, isBankTransfer: true),
        reconciliationStatus: "待對帳"
    )

    // MARK: - 測試

    // spectra-scenario: shared-presentation-store / Renaming a category on a migrated screen
    // spectra-scenario: shared-presentation-store / Editing an order after a payment method correction
    /// 驗證管理頁寫入後訂單清單、主檔目錄與編輯選項都換成新內容，再改備註並存檔時，兩個資料庫都保留改寫後的值
    ///
    /// - Parameter write: 管理頁的寫入
    /// - Throws: 建立資料庫、讀寫或讀取串流失敗時丟出錯誤
    @Test("重新載入後在訂單編輯存檔，保留管理頁改寫的值", arguments: SharedWrite.allCases)
    func saveRequested_重新載入之後存檔_保留改寫後的值(write: SharedWrite) async throws {
        try await withSharedPrimaryLedger { @MainActor ledger in
            // Given
            let rewritten = rewrittenContent(after: write)
            let savedOrders = rewrittenContent(after: write, notes: "新的備註").orders
            let gates = LedgerGates()
            let store = makeStore(ledger: ledger, gates: gates)
            await startObserving(in: store)
            await receiveReload(of: original, in: store, ledger: ledger, gates: gates)
            try await perform(write, in: ledger.environment)
            await receiveReload(of: rewritten, in: store, ledger: ledger, gates: gates)
            await stopObserving(in: store)
            let edit = try makeEdit(notes: "新的備註", in: store.state)

            // When
            await store.send(.orders(.presentation(.delegate(.saveRequested(edit)))))
            await store.receive(\.orders.writes.saveRequested) {
                $0.orders.writes.pendingWriteCounts = ["A1": 1]
            }
            gates.save.open()

            // Then
            await store.receive(\.orders.writes.saveResponse, timeout: .seconds(5)) {
                $0.orders.writes.pendingWriteCounts = [:]
                show(savedOrders, in: &$0)
                $0.orders.load.refreshGate.beginRead(sequence: ledger.changes.currentSequence())
            }
            await store.receive(\.orders.writes.delegate.saved)
            gates.orders.value.open()
            await store.receive(\.orders.load.loadResponse, timeout: .seconds(5))
            await store.receive(\.orders.load.delegate.contentApplied)
            await store.finish()
            await ledger.migrationService.waitUntilIdle()
            let sharedOrders = try await ledger.orderService.fetchOrders()
            let legacyOrders = try await ledger.legacyOrderService.fetchOrders()
            #expect(edit.pickers.options.categories == rewritten.catalog.categories)
            #expect(edit.pickers.options.paymentMethods == rewritten.catalog.paymentMethods)
            #expect(sharedOrders == savedOrders)
            #expect(legacyOrders == savedOrders)
        }
    }

    // spectra-scenario: shared-presentation-store / Saving an order before the refresh arrives
    /// 驗證變更通知還沒到達就以舊內容當基底存檔時不寫入任何內容，說明訂單已在別處更新並換成目前的內容，兩個資料庫都保留改寫後的值
    ///
    /// - Parameter write: 管理頁的寫入
    /// - Throws: 建立資料庫、讀寫或讀取串流失敗時丟出錯誤
    @Test("重新載入之前在訂單編輯存檔，回報衝突而且不寫入", arguments: SharedWrite.allCases)
    func saveRequested_重新載入之前存檔_回報衝突並保留改寫後的值(
        write: SharedWrite
    ) async throws {
        try await withSharedPrimaryLedger { @MainActor ledger in
            // Given
            let rewritten = rewrittenContent(after: write)
            let changedNotice = OrdersPresentationFeatureTestSupport.failureNotice(
                "orders.general.message.orderChangedElsewhere"
            )
            let gates = LedgerGates()
            let store = makeStore(ledger: ledger, gates: gates)
            await startObserving(in: store)
            await receiveReload(of: original, in: store, ledger: ledger, gates: gates)
            await stopObserving(in: store)
            let edit = try makeEdit(notes: "新的備註", in: store.state)
            try await perform(write, in: ledger.environment)
            let sequence = ledger.changes.currentSequence()

            // When
            await store.send(.orders(.presentation(.delegate(.saveRequested(edit)))))
            await store.receive(\.orders.writes.saveRequested) {
                $0.orders.writes.pendingWriteCounts = ["A1": 1]
            }
            gates.save.open()

            // Then
            await store.receive(\.orders.writes.saveResponse, timeout: .seconds(5)) {
                $0.orders.writes.pendingWriteCounts = [:]
                // 回應只帶回要存檔的那一筆，其他訂單等重新讀取
                show([rewritten.orders[0], original.orders[1]], in: &$0)
                $0.orders.load.refreshGate.beginRead(sequence: sequence)
            }
            await store.receive(\.orders.writes.delegate, .failed(.conflict(isDeleted: false)))
            await store.receive(\.orders.presentation.noticeRequested, changedNotice) {
                $0.orders.presentation.notice = changedNotice
            }
            gates.orders.value.open()
            await store.receive(\.orders.load.loadResponse, timeout: .seconds(5)) {
                show(rewritten.orders, in: &$0)
            }
            await store.receive(\.orders.load.delegate.contentApplied)
            await store.finish()
            await ledger.migrationService.waitUntilIdle()
            let sharedOrders = try await ledger.orderService.fetchOrders()
            let legacyOrders = try await ledger.legacyOrderService.fetchOrders()
            #expect(ledger.changes.currentSequence() == sequence)
            #expect(sharedOrders == rewritten.orders)
            #expect(legacyOrders == rewritten.orders)
        }
    }
}

// MARK: - Nested Types

extension SharedWriteThenTCAEditTests {

    /// 在共用 Store 的管理頁完成、會一起改寫訂單的寫入
    enum SharedWrite: CaseIterable, Sendable {

        /// 類別「服飾」改名為「衣服」
        case categoryRename

        /// 屬於銀行匯款的付款方式「轉帳」更正為沒有分類的「現金」
        case paymentMethodCorrection
    }
}

private extension SharedWriteThenTCAEditTests {

    /// 送給類別管理頁的意圖
    typealias LookupManagementIntent
        = SharedPresentation.lookups.management.LookupManagementIntent

    /// 送給付款方式管理頁的意圖
    typealias PaymentMethodManagementIntent
        = SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent

    /// 帳本裡的訂單與主檔：兩筆訂單使用同一組主檔，第一筆由測試編輯
    struct LedgerContent: Sendable {

        /// 由新到舊的訂單
        let orders: [LedgerOrder]

        /// 五種主檔
        let catalog: LookupCatalog

        /// 建立兩筆訂單與它們使用的主檔；對帳狀態的主檔固定只有「待對帳」
        ///
        /// - Parameters:
        ///   - category: 唯一的類別
        ///   - paymentMethod: 唯一的付款方式
        ///   - reconciliationStatus: 兩筆訂單的對帳狀態
        ///   - notes: 第一筆訂單的備註
        init(
            category: String,
            paymentMethod: PaymentMethodInfo,
            reconciliationStatus: String,
            notes: String = "原本的備註"
        ) {
            orders = [
                .fixture(
                    id: "A1",
                    date: Date(timeIntervalSince1970: 200_000),
                    categories: [category],
                    paymentMethod: paymentMethod.name,
                    notes: notes,
                    reconciliationStatus: reconciliationStatus
                ),
                .fixture(
                    id: "A2",
                    date: Date(timeIntervalSince1970: 100_000),
                    categories: [category],
                    paymentMethod: paymentMethod.name,
                    reconciliationStatus: reconciliationStatus
                ),
            ]
            catalog = LookupCatalog(
                categories: [category],
                paymentMethods: [paymentMethod],
                reconciliationStatuses: ["待對帳"]
            )
        }
    }

    /// 以共用資料庫為主的一次啟動
    struct SharedPrimaryLedger: Sendable {

        /// 建立管理頁共用 Store 的共用物件
        let environment: KotlinReference<SharedEnvironment>

        /// 等待寫回完成使用的遷移服務
        let migrationService: MigrationService

        /// 正式的訂單 Service
        let orderService: OrderService

        /// 只讀寫 SwiftData 的訂單 Service
        let legacyOrderService: OrderService

        /// 正式的主檔 Service
        let lookupService: LookupService

        /// 正式的帳本變更通知
        let changes: LedgerChangeClient
    }

    /// 讓存檔與讀取停在途中，由測試決定回應的順序
    struct LedgerGates: Sendable {

        /// 儲存訂單
        let save = WriteGate()

        /// 讀取訂單，每次放行後換成新的關卡
        let orders = LockIsolated(WriteGate())

        /// 讀取主檔目錄，每次放行後換成新的關卡
        let catalog = LockIsolated(WriteGate())
    }
}

// MARK: - 帳本

private extension SharedWriteThenTCAEditTests {

    /// 管理頁寫入之後帳本應有的內容
    ///
    /// - Parameters:
    ///   - write: 管理頁的寫入
    ///   - notes: 第一筆訂單的備註
    /// - Returns: 改寫後的訂單與主檔
    func rewrittenContent(
        after write: SharedWrite,
        notes: String = "原本的備註"
    ) -> LedgerContent {
        switch write {
        case .categoryRename:
            return LedgerContent(
                category: "衣服",
                paymentMethod: PaymentMethodInfo(
                    name: "轉帳",
                    isCardless: false,
                    isBankTransfer: true
                ),
                reconciliationStatus: "待對帳",
                notes: notes
            )

        case .paymentMethodCorrection:
            return LedgerContent(
                category: "服飾",
                paymentMethod: PaymentMethodInfo(
                    name: "現金",
                    isCardless: false,
                    isBankTransfer: false
                ),
                reconciliationStatus: "",
                notes: notes
            )
        }
    }

    /// 啟動以共用資料庫為主的帳本並寫入 `original` 的內容，執行測試後關閉並刪除
    ///
    /// - Parameter body: 使用這個帳本的測試
    /// - Throws: 建立裝置、寫入、`body`、關閉資料庫或刪除目錄失敗時丟出錯誤
    nonisolated func withSharedPrimaryLedger(
        _ body: (SharedPrimaryLedger) async throws -> Void
    ) async throws {
        let device = try MigrationTestDevice(inserting: [], isStoredInMemoryOnly: true)
        let assembly = device.makeAssembly(buildPrimaryStore: .shared, requiresWriteBack: true)
        let environment = KotlinReference(assembly.environment)
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        #expect(runtime.mirroring.coordinator.primaryStore == .shared)
        let (orderService, lookupService, changes) = withDependencies {
            $0.ledgerMirroring = runtime.mirroring
            $0.sharedEnvironment = environment
            $0.uuid = .incrementing
        } operation: {
            (OrderService.liveValue, LookupService.liveValue, LedgerChangeClient.liveValue)
        }
        _ = try await lookupService.addItem(
            .category,
            LookupItemAddition(name: "服飾", flags: .none)
        )
        _ = try await lookupService.addItem(
            .paymentMethod,
            LookupItemAddition(
                name: "轉帳",
                flags: PaymentMethodFlags(isCardless: false, isBankTransfer: true)
            )
        )
        _ = try await lookupService.addItem(
            .reconciliationStatus,
            LookupItemAddition(name: "待對帳", flags: .none)
        )
        try await orderService.upsertOrders(original.orders)
        await runtime.service.waitUntilIdle()
        try await body(
            SharedPrimaryLedger(
                environment: environment,
                migrationService: runtime.service,
                orderService: orderService,
                legacyOrderService: .swiftData(database: device.makeDatabase()),
                lookupService: lookupService,
                changes: changes
            )
        )
        try await environment.object.close()
        try device.remove()
    }
}

// MARK: - 管理頁

private extension SharedWriteThenTCAEditTests {

    /// 在管理頁完成一次寫入，等到表單關閉而且清單顯示新名稱
    ///
    /// - Parameters:
    ///   - write: 要完成的寫入
    ///   - environment: 建立共用 Store 的共用物件
    /// - Throws: 讀取串流失敗時丟出錯誤
    func perform(
        _ write: SharedWrite,
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        switch write {
        case .categoryRename:
            try await renameCategory(in: environment)

        case .paymentMethodCorrection:
            try await correctPaymentMethod(in: environment)
        }
    }

    /// 在類別管理頁把「服飾」改名為「衣服」
    ///
    /// - Parameter environment: 建立共用 Store 的共用物件
    /// - Throws: 讀取串流失敗時丟出錯誤
    func renameCategory(in environment: KotlinReference<SharedEnvironment>) async throws {
        let facade = environment.object.makeLookupManagementStore(kind: .CATEGORY)
        facade.send(intent: LookupManagementIntent.RenameTapped(name: "服飾"))
        facade.send(intent: LookupManagementIntent.NameChanged(name: "衣服"))
        facade.send(intent: LookupManagementIntent.SaveTapped.shared)
        for try await state in facade.state.asAsyncSequence() {
            let viewState = LookupManagementViewState(state)
            if viewState.form == nil, viewState.names == ["衣服"] {
                break
            }
        }
        facade.close()
    }

    /// 在付款方式管理頁把屬於銀行匯款的「轉帳」更正為沒有分類的「現金」，並確認改寫訂單
    ///
    /// - Parameter environment: 建立共用 Store 的共用物件
    /// - Throws: 讀取串流失敗時丟出錯誤
    func correctPaymentMethod(in environment: KotlinReference<SharedEnvironment>) async throws {
        let facade = environment.object.makePaymentMethodManagementStore()
        facade.send(intent: PaymentMethodManagementIntent.EditTapped(name: "轉帳"))
        try await waitForState(of: facade) { $0.form != nil }
        facade.send(intent: PaymentMethodManagementIntent.NameChanged(name: "現金"))
        facade.send(intent: PaymentMethodManagementIntent.BankTransferChanged(isOn: false))
        facade.send(intent: PaymentMethodManagementIntent.SaveTapped.shared)
        try await waitForState(of: facade) { $0.correctionOrderCount == 2 }
        facade.send(intent: PaymentMethodManagementIntent.CorrectionConfirmed.shared)
        try await waitForState(of: facade) { $0.form == nil && $0.names == ["現金"] }
        facade.close()
    }

    /// 等到付款方式管理頁的狀態符合條件
    ///
    /// - Parameters:
    ///   - facade: 付款方式管理頁的共用 Store
    ///   - condition: 要等的條件
    /// - Throws: 讀取串流失敗時丟出錯誤
    func waitForState(
        of facade: SharedPresentation.lookups.paymentmethods.PaymentMethodManagementStoreFacade,
        where condition: (_ viewState: PaymentMethodManagementViewState) -> Bool
    ) async throws {
        for try await state in facade.state.asAsyncSequence() {
            if condition(PaymentMethodManagementViewState(state)) {
                return
            }
        }
    }
}

// MARK: - TCA

private extension SharedWriteThenTCAEditTests {

    /// 建立已經載入過、內容還是空的根功能；存檔與讀取都要等關卡放行
    ///
    /// - Parameters:
    ///   - ledger: 提供正式 Service 的帳本
    ///   - gates: 存檔與讀取的關卡
    /// - Returns: 還沒訂閱帳本變更的測試 `store`
    func makeStore(ledger: SharedPrimaryLedger, gates: LedgerGates) -> TestStoreOf<RootFeature> {
        var initial = RootFeatureTestSupport.makeIsolatedRootState {
            RootFeature.State(launchGate: .checking)
        }
        initial.orders.load.$hasLoaded.withLock {
            $0 = true
        }
        initial.more.catalog.hasLoaded = true
        RootFeatureTestSupport.placeTabStores(in: &initial)
        return TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.ledgerChangeClient = ledger.changes
            $0.lookupService.fetchCatalog = {
                await gates.catalog.value.wait()
                return await ledger.lookupService.fetchCatalog()
            }
            $0.orderService.fetchOrders = { () throws(PersistenceError) in
                await gates.orders.value.wait()
                return try await ledger.orderService.fetchOrders()
            }
            $0.orderService.saveOrder = { order, base throws(OrderError) in
                await gates.save.wait()
                try await ledger.orderService.saveOrder(order, base)
            }
        }
    }

    /// 放行主內容，開始訂閱帳本變更
    ///
    /// - Parameter store: 根功能的測試 `store`
    func startObserving(in store: TestStoreOf<RootFeature>) async {
        await store.send(.launch(.gateChanged(.ready))) {
            $0.launch.updateGate(to: .ready)
            $0.launch.isObservingLedgerChanges = true
        }
    }

    /// 離開主內容，之後的帳本變更不再通知 TCA 的畫面
    ///
    /// - Parameter store: 根功能的測試 `store`
    func stopObserving(in store: TestStoreOf<RootFeature>) async {
        await store.send(.launch(.gateChanged(.preparing))) {
            $0.launch.updateGate(to: .preparing)
            $0.launch.isObservingLedgerChanges = false
            $0.dashboard = nil
            $0.campaigns.list = nil
            $0.insights = nil
        }
    }

    /// 接收一次帳本變更通知，依序放行主檔目錄與訂單的讀取，並確認畫面換成帳本的內容
    ///
    /// - Parameters:
    ///   - content: 讀取之後應有的內容
    ///   - store: 帳本剛改變或剛開始訂閱的測試 `store`
    ///   - ledger: 被讀取的帳本
    ///   - gates: 讀取的關卡，返回時已換成新的
    func receiveReload(
        of content: LedgerContent,
        in store: TestStoreOf<RootFeature>,
        ledger: SharedPrimaryLedger,
        gates: LedgerGates
    ) async {
        await store.receive(\.launch.delegate.ledgerChanged, timeout: .seconds(5))
        await store.receive(\.orders.rootRequest.refresh)
        await store.receive(\.campaignLoad.refreshRequested)
        await store.receive(\.more.catalogRefreshRequested)
        await store.receive(\.orders.load.refreshRequested) {
            $0.orders.load.refreshGate.beginRead(sequence: ledger.changes.currentSequence())
        }
        await store.receive(\.more.catalog.refreshRequested) {
            $0.more.catalog.refreshGate.beginRead(sequence: ledger.changes.currentSequence())
        }

        gates.catalog.value.open()
        await store.receive(\.more.catalog.catalogResponse, timeout: .seconds(5)) {
            $0.more.catalog.$catalog.withLock {
                $0 = content.catalog
            }
        }
        gates.catalog.setValue(WriteGate())

        gates.orders.value.open()
        await store.receive(\.orders.load.loadResponse, timeout: .seconds(5)) {
            show(content.orders, in: &$0)
        }
        await store.receive(\.orders.load.delegate.contentApplied)
        gates.orders.setValue(WriteGate())
    }

    /// 把訂單寫進訂單來源，作為預期的狀態
    ///
    /// - Parameters:
    ///   - orders: 畫面應顯示的訂單
    ///   - state: 預期的根層狀態，直接就地修改
    func show(_ orders: [LedgerOrder], in state: inout RootFeature.State) {
        state.orders.$orders.withLock {
            $0 = orders
        }
    }

    /// 以清單目前顯示的訂單與選項開啟第一筆訂單的編輯表單，並改寫備註
    ///
    /// - Parameters:
    ///   - notes: 新的備註
    ///   - state: 目前的根層狀態
    /// - Returns: 準備存檔的表單
    /// - Throws: 清單沒有第一筆訂單時丟出錯誤
    func makeEdit(notes: String, in state: RootFeature.State) throws -> OrderEditFeature.State {
        let order = try #require(state.orders.orders.first { $0.id == "A1" })
        var edit = OrderEditFeature.State(
            original: order,
            id: UUID(0),
            options: state.orders.makeEditOptions(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        edit.draft.notes = notes
        return edit
    }
}
