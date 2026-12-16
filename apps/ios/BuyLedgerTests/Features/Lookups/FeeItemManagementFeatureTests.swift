//
//  FeeItemManagementFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `FeeItemManagementFeature` 的單元測試，涵蓋清單排序與空狀態、新增、編輯、刪除、改名或合併後的訂單委派，以及寫入失敗的一次性通知
@MainActor
struct FeeItemManagementFeatureTests {

    // MARK: - Properties

    /// 平台手續費，比例 5%，收款金額為基準，無條件進位
    private let platformFee = FeeItemInfo(
        name: "平台手續費",
        calculation: .rate,
        rateBase: .chargedAmount,
        rounding: .roundUp,
        defaultValue: Decimal.literal("0.05"),
        appliesToNewOrders: false
    )

    /// 包材費，固定金額 30，新訂單自動帶入
    private let packagingFee = FeeItemInfo(
        name: "包材費",
        calculation: .fixedAmount,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        defaultValue: Decimal.literal("30"),
        appliesToNewOrders: true
    )

    /// 運費，固定金額 15，不自動帶入
    private let shippingFee = FeeItemInfo(
        name: "運費",
        calculation: .fixedAmount,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        defaultValue: Decimal.literal("15"),
        appliesToNewOrders: false
    )

    /// 蝦皮的訂單來源設定，引用平台手續費
    private let shopee = OrderSourceInfo(
        name: "蝦皮",
        fees: [
            FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
        ],
        acceptedPaymentMethods: []
    )

    /// 驗證目錄的費用項目不依名稱排列時，清單仍依名稱遞增排列
    @Test
    func items_目錄的費用項目未排序_清單依名稱排序() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0.feeItems = [
                    FeeItemInfo(
                        name: "Gamma",
                        calculation: .fixedAmount,
                        rateBase: .chargedAmount,
                        rounding: .unrounded,
                        defaultValue: Decimal.literal("1"),
                        appliesToNewOrders: false
                    ),
                    FeeItemInfo(
                        name: "Alpha",
                        calculation: .fixedAmount,
                        rateBase: .chargedAmount,
                        rounding: .unrounded,
                        defaultValue: Decimal.literal("2"),
                        appliesToNewOrders: false
                    ),
                    FeeItemInfo(
                        name: "Beta",
                        calculation: .fixedAmount,
                        rateBase: .chargedAmount,
                        rounding: .unrounded,
                        defaultValue: Decimal.literal("3"),
                        appliesToNewOrders: false
                    ),
                ]
            }

            // When
            let names = initialState.items.map(\.name)

            // Then
            #expect(names == ["Alpha", "Beta", "Gamma"])
        }
    }

    // spectra-scenario: lookup-management / Empty fee item list
    /// 驗證目錄沒有費用項目時，清單為空，畫面改顯示空狀態
    @Test
    func items_目錄沒有費用項目_清單為空() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()

            // When
            let items = initialState.items

            // Then
            #expect(items.isEmpty)
        }
    }

    /// 驗證畫面出現時讀取主檔目錄，只採用費用項目的讀取結果
    @Test
    func task_畫面出現_讀取目錄並採用費用項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0.orderSourceInfos = [shopee]
            }
            let storedCatalog = LookupCatalog(feeItems: [packagingFee])
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = {
                    LookupCatalogReadResult(catalog: storedCatalog, failedKinds: [])
                }
            }

            // When
            await store.send(.view(.task))

            // Then
            await store.receive(\.itemsResponse) {
                $0.$catalog.withLock {
                    $0.feeItems = [packagingFee]
                }
                $0.hasLoaded = true
            }
        }
    }

    /// 驗證費用項目讀取失敗時，只標記載入失敗，保留原本的目錄
    @Test
    func task_費用項目讀取失敗_標記載入失敗且保留原目錄() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0.feeItems = [shippingFee]
            }
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = {
                    LookupCatalogReadResult(catalog: LookupCatalog(), failedKinds: [.feeItem])
                }
            }

            // When
            await store.send(.view(.task))

            // Then
            await store.receive(\.itemsResponse) {
                $0.hasLoadFailed = true
            }
        }
    }

    /// 驗證費用項目已完成首次載入時，再次進入畫面不重新讀取目錄
    @Test
    func task_已完成首次載入_不再讀取目錄() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = FeeItemManagementFeature.State()
            initialState.hasLoaded = true
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(.view(.task))

            // Then
            await store.finish()
        }
    }

    /// 驗證按下新增按鈕時，開啟以目前目錄為依據的空白新增表單
    @Test
    func addButtonTapped_按下新增_開啟以目前目錄為依據的新增表單() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(.view(.addButtonTapped)) {
                $0.destination = .add(FeeItemEditFormFeature.State(original: nil, catalog: catalog))
            }

            // Then
            #expect(store.state.destination != nil)
        }
    }

    /// 驗證按下編輯時，表單以該費用項目的設定開啟
    @Test
    func editButtonTapped_開啟編輯表單_草稿為既有設定() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(.view(.editButtonTapped(name: "平台手續費"))) {
                $0.destination = .edit(
                    FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
                )
            }

            // Then
            #expect(store.state.destination != nil)
        }
    }

    /// 驗證按下刪除時，呈現刪除確認框，確認框的文案與正式畫面相同
    @Test
    func deleteButtonTapped_按下刪除_呈現刪除確認框() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(.view(.deleteButtonTapped(name: "包材費"))) {
                $0.destination = deleteConfirmationAlert(name: "包材費")
            }

            // Then
            #expect(store.state.destination != nil)
        }
    }

    // spectra-scenario: lookup-management / Add a fee item
    /// 驗證新增表單送出後，費用項目交給服務寫入，目錄整份採用寫入交易回傳的內容，表單關閉
    @Test
    func destination_新增表單送出且寫入成功_整份採用目錄() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let withoutPackaging = LookupCatalog(
                orderSourceInfos: [shopee],
                feeItems: [platformFee, shippingFee]
            )
            let written = LookupCatalog(
                orderSourceInfos: [shopee],
                feeItems: [packagingFee, platformFee, shippingFee]
            )
            var initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = withoutPackaging
            }
            initialState.destination = .add(
                FeeItemEditFormFeature.State(original: nil, catalog: withoutPackaging)
            )
            let added = LockIsolated<[FeeItemInfo]>([])
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            } withDependencies: {
                $0.lookupService.addFeeItem = { feeItem in
                    added.withValue {
                        $0.append(feeItem)
                    }
                    return .written(FeeItemWriteResult(catalog: written, affectedOrders: []))
                }
            }

            // When
            await store.send(
                .destination(
                    .presented(
                        .add(
                            .delegate(
                                .saved(
                                    FeeItemEditSubmission(
                                        originalName: nil,
                                        item: packagingFee,
                                        collision: .refuse
                                    )
                                )
                            )
                        )
                    )
                )
            ) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
            }

            // Then
            await store.receive(
                \.addResponse.success,
                .written(FeeItemWriteResult(catalog: written, affectedOrders: []))
            ) {
                $0.$catalog.withLock {
                    $0 = written
                }
            }
            #expect(added.value == [packagingFee])
        }
    }

    /// 驗證刪除確認後，費用項目交給服務刪除，目錄整份採用服務回傳的內容
    @Test
    func destination_刪除確認後_刪除費用項目並採用回傳目錄() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.destination = deleteConfirmationAlert(name: "包材費")
            let afterDelete = LookupCatalog(
                orderSourceInfos: [shopee],
                feeItems: [platformFee, shippingFee]
            )
            let removedNames = LockIsolated<[String]>([])
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            } withDependencies: {
                $0.lookupService.removeFeeItem = { name in
                    removedNames.withValue {
                        $0.append(name)
                    }
                    return afterDelete
                }
            }

            // When
            await store.send(.destination(.presented(.alert(.confirmDelete(name: "包材費"))))) {
                $0.destination = nil
            }

            // Then
            await store.receive(\.deleteResponse.success, afterDelete) {
                $0.$catalog.withLock {
                    $0 = afterDelete
                }
            }
            #expect(removedNames.value == ["包材費"])
        }
    }

    // spectra-scenario: lookup-management / Renaming without a collision keeps the configuration
    /// 驗證改名成功後，目錄整份採用寫入交易回傳的內容，並送出帶受影響訂單的委派
    @Test
    func destination_編輯表單送出且改名成功_採用目錄並送出受影響的訂單() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.destination = .edit(
                FeeItemEditFormFeature.State(original: packagingFee, catalog: catalog)
            )
            let renamed = FeeItemInfo(
                name: "郵資",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                defaultValue: Decimal.literal("30"),
                appliesToNewOrders: true
            )
            let written = LookupCatalog(
                orderSourceInfos: [shopee],
                feeItems: [platformFee, renamed, shippingFee]
            )
            let affected = [LedgerOrder.fixture(id: "A")]
            let originalNames = LockIsolated<[String]>([])
            let edits = LockIsolated<[FeeItemInfo]>([])
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            } withDependencies: {
                $0.lookupService.updateFeeItem = { original, edited, _ in
                    originalNames.withValue {
                        $0.append(original)
                    }
                    edits.withValue {
                        $0.append(edited)
                    }
                    return .written(FeeItemWriteResult(catalog: written, affectedOrders: affected))
                }
            }

            // When
            await store.send(
                .destination(
                    .presented(
                        .edit(
                            .delegate(
                                .saved(
                                    FeeItemEditSubmission(
                                        originalName: "包材費",
                                        item: renamed,
                                        collision: .refuse
                                    )
                                )
                            )
                        )
                    )
                )
            ) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
            }

            // Then
            await store.receive(\.updateResponse) {
                $0.$catalog.withLock {
                    $0 = written
                }
            }
            await store.receive(\.delegate.feeItemOrdersRewritten, affected)
            #expect(originalNames.value == ["包材費"])
            #expect(edits.value == [renamed])
        }
    }

    // spectra-scenario: lookup-management / Merging fee items combines same-name entries on an order
    /// 驗證合併成功後，目錄整份採用寫入交易回傳的內容，並送出帶受影響訂單的委派，合併的撞名處理為保留既有設定
    @Test
    func destination_編輯表單送出且合併成功_送出受影響的訂單與撞名處理() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.destination = .edit(
                FeeItemEditFormFeature.State(original: packagingFee, catalog: catalog)
            )
            let merged = LookupCatalog(
                orderSourceInfos: [shopee],
                feeItems: [platformFee, shippingFee]
            )
            let affected = [LedgerOrder.fixture(id: "B")]
            let policies = LockIsolated<[FeeItemCollisionPolicy]>([])
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            } withDependencies: {
                $0.lookupService.updateFeeItem = { _, _, policy in
                    policies.withValue {
                        $0.append(policy)
                    }
                    return .written(FeeItemWriteResult(catalog: merged, affectedOrders: affected))
                }
            }

            // When
            await store.send(
                .destination(
                    .presented(
                        .edit(
                            .delegate(
                                .saved(
                                    FeeItemEditSubmission(
                                        originalName: "包材費",
                                        item: shippingFee,
                                        collision: .mergeKeepingExisting
                                    )
                                )
                            )
                        )
                    )
                )
            ) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
            }

            // Then
            await store.receive(\.updateResponse) {
                $0.$catalog.withLock {
                    $0 = merged
                }
            }
            await store.receive(\.delegate.feeItemOrdersRewritten, affected)
            #expect(policies.value == [.mergeKeepingExisting])
        }
    }

    // spectra-scenario: lookup-management / A referenced fee item keeps its calculation
    /// 驗證服務在確認後以被引用為由拒絕寫入時，走與表單分開的通知狀態並列出引用的訂單來源，目錄與訂單都不變
    @Test
    func updateResponse_服務拒絕_走通知狀態並列出引用的訂單來源() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let rejection = FeeItemRejection.calculationLocked(referencingOrderSources: ["蝦皮"])
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(
                .updateResponse(result: .success(.rejected(rejection)), isRename: false)
            ) {
                $0.notice = writeFailureNotice(
                    message: LocalizedStringResource(
                        "orders.lookup.message.feeItemCalculationLocked",
                        defaultValue: "\("蝦皮")"
                    )
                )
            }

            // Then
            #expect(store.state.catalog == catalog)
        }
    }

    /// 驗證新增寫入失敗時沿用一次性通知，目錄維持原狀
    @Test
    func addResponse_寫入失敗_沿用一次性通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(.addResponse(.failure(.saveFailed(underlying: StubError())))) {
                $0.notice = writeFailureNotice(message: "orders.lookup.message.itemAddedTry")
            }

            // Then
            #expect(store.state.catalog == catalog)
        }
    }

    /// 驗證修改寫入失敗且名稱有改變時，通知改名失敗，目錄維持原狀
    @Test
    func updateResponse_寫入失敗且改名_通知改名失敗() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(
                .updateResponse(
                    result: .failure(.saveFailed(underlying: StubError())),
                    isRename: true
                )
            ) {
                $0.notice = writeFailureNotice(message: "orders.lookup.message.itemRenamedTry")
            }

            // Then
            #expect(store.state.catalog == catalog)
        }
    }

    /// 驗證修改寫入失敗且名稱沒有改變時，通知修改失敗，目錄維持原狀
    @Test
    func updateResponse_寫入失敗且名稱未改變_通知修改失敗() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(
                .updateResponse(
                    result: .failure(.saveFailed(underlying: StubError())),
                    isRename: false
                )
            ) {
                $0.notice = writeFailureNotice(message: "orders.lookup.message.feeItemUpdatedTry")
            }

            // Then
            #expect(store.state.catalog == catalog)
        }
    }

    /// 驗證名稱沒有改變的修改寫入成功時，目錄整份採用寫入交易回傳的內容，不送出任何委派
    @Test
    func updateResponse_名稱未改變且寫入成功_採用目錄且不送出委派() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let changedPackagingFee = FeeItemInfo(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                defaultValue: Decimal.literal("40"),
                appliesToNewOrders: true
            )
            let written = LookupCatalog(
                orderSourceInfos: [shopee],
                feeItems: [changedPackagingFee, platformFee, shippingFee]
            )
            let writeResult = FeeItemWriteResult(catalog: written, affectedOrders: [])
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(
                .updateResponse(result: .success(.written(writeResult)), isRename: false)
            ) {
                $0.$catalog.withLock {
                    $0 = written
                }
            }

            // Then
            await store.finish()
            #expect(store.state.catalog == written)
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單關閉中收到修改寫入失敗時，通知先暫存到 `queue.pendingNotice`，不立即呈現
    @Test
    func updateResponse_表單關閉中收到寫入失敗_暫存通知而不立即呈現() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.queue.isFormSheetDismissing = true
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(
                .updateResponse(
                    result: .failure(.saveFailed(underlying: StubError())),
                    isRename: true
                )
            ) {
                $0.queue.pendingNotice = .rename
            }

            // Then
            #expect(store.state.notice == nil)
            #expect(store.state.queue.isFormSheetDismissing)
            #expect(store.state.catalog == catalog)
        }
    }

    /// 驗證取消表單時保留暫存的刪除失敗提示，等表單關閉動畫結束才呈現
    @Test
    func destination_取消表單且有暫存通知_等表單關閉() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = FeeItemManagementFeature.State()
            initialState.destination = .edit(
                FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
            )
            initialState.queue.pendingNotice = .delete
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(.destination(.dismiss)) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
            }

            // Then
            #expect(store.state.destination == nil)
            #expect(store.state.queue.isFormSheetDismissing)
            #expect(store.state.queue.pendingNotice == .delete)
            #expect(store.state.notice == nil)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單關閉動畫結束後，先前暫存的寫入失敗通知放進通知狀態並清除暫存
    @Test
    func formSheetDismissed_暫存了寫入失敗通知_關閉後呈現通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = FeeItemManagementFeature.State()
            initialState.queue.isFormSheetDismissing = true
            initialState.queue.pendingNotice = .rename
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
                $0.queue.pendingNotice = nil
                $0.notice = writeFailureNotice(message: "orders.lookup.message.itemRenamedTry")
            }

            // Then
            #expect(store.state.destination == nil)
            await store.finish()
        }
    }

    /// 驗證刪除寫入失敗時沿用一次性通知，目錄維持原狀
    @Test
    func deleteResponse_寫入失敗_沿用一次性通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = FeeItemManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: initialState) {
                FeeItemManagementFeature()
            }

            // When
            await store.send(.deleteResponse(.failure(.saveFailed(underlying: StubError())))) {
                $0.notice = writeFailureNotice(message: "orders.lookup.message.itemDeletedTry")
            }

            // Then
            #expect(store.state.catalog == catalog)
        }
    }
}

// MARK: - Nested Types

extension FeeItemManagementFeatureTests {

    /// 寫入失敗測試用的替身錯誤，只用來包進 `PersistenceError`
    struct StubError: Error, Sendable {}
}

// MARK: - Private Method

private extension FeeItemManagementFeatureTests {

    /// 主檔目錄：蝦皮引用平台手續費，三個費用項目
    var catalog: LookupCatalog {
        LookupCatalog(
            orderSourceInfos: [shopee],
            feeItems: [packagingFee, platformFee, shippingFee]
        )
    }

    /// 建立刪除確認框的完整字面值，訊息帶入要刪除的費用項目名稱
    ///
    /// - Parameter name: 要刪除的費用項目名稱
    /// - Returns: 含刪除與取消按鈕的確認 alert 的 Destination state
    func deleteConfirmationAlert(name: String) -> FeeItemManagementFeature.Destination.State {
        .alert(
            AlertState<FeeItemManagementFeature.Destination.Alert> {
                TextState("orders.detail.label.deleteItem")
            } actions: {
                ButtonState(role: .destructive, action: .confirmDelete(name: name)) {
                    TextState("common.action.button.delete")
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState(
                    LocalizedStringResource(
                        "orders.lookup.message.deleteUndoneNotice",
                        defaultValue: "\(name)"
                    )
                )
            }
        )
    }

    /// 建立寫入失敗通知的完整字面值：操作失敗標題、確認鈕與指定的說明
    ///
    /// - Parameter message: 寫入失敗的說明文案
    /// - Returns: 只有確認鈕的通知
    func writeFailureNotice(
        message: LocalizedStringResource
    ) -> AlertState<FeeItemManagementFeature.Destination.Alert> {
        AlertState<FeeItemManagementFeature.Destination.Alert> {
            TextState("orders.list.label.operationFailed")
        } actions: {
            ButtonState(role: .cancel) {
                TextState("orders.merge.label.ok")
            }
        } message: {
            TextState(message)
        }
    }
}
