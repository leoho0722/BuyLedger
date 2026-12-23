//
//  OrderSourceManagementFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderSourceManagementFeature` 的單元測試，以 TestStore 逐步驗證訂單來源的載入、新增與刪除
@MainActor
struct OrderSourceManagementFeatureTests {

    // MARK: - Properties

    /// 訂單來源 Instagram，與改名合併時的撞名對象
    private let instagram = OrderSourceInfo.fixture(name: "Instagram")

    /// 訂單來源蝦皮，沒有自身費用與接受的付款方式
    private let shopee = OrderSourceInfo.fixture(name: "蝦皮")

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /// 驗證訂單來源載入成功時，只替換訂單來源的目錄清單、其他種類維持原樣，並清除載入失敗的標記
    @Test
    func task_指定查詢種類_載入對應項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = OrderSourceManagementFeature.State()
            state.hasLoadFailed = true
            state.$catalog.withLock {
                $0.orderSourceInfos = [.fixture(name: "舊來源")]
                $0.categories = ["舊類別"]
                $0.paymentMethods = [PaymentMethodInfo(name: "舊付款", flags: .none)]
                $0.reconciliationStatuses = ["舊狀態"]
            }
            let reads = LockIsolated(0)
            let store = TestStore(initialState: state) {
                OrderSourceManagementFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = {
                    reads.withValue {
                        $0 += 1
                    }
                    return LookupCatalogReadResult(
                        catalog: LookupCatalog(
                            orderSourceInfos: [.fixture(name: "新來源")],
                            categories: ["新類別"],
                            paymentMethods: [
                                PaymentMethodInfo(
                                    name: "新付款",
                                    flags: PaymentMethodFlags(
                                        isCardless: true,
                                        isBankTransfer: false
                                    )
                                ),
                            ],
                            reconciliationStatuses: ["新狀態"]
                        ),
                        failedKinds: []
                    )
                }
            }

            // When
            await store.send(.view(.task))

            // Then
            await store.receive(\.itemsResponse) {
                $0.hasLoaded = true
                $0.hasLoadFailed = false
                $0.$catalog.withLock {
                    $0.orderSourceInfos = [.fixture(name: "新來源")]
                }
            }
            #expect(reads.value == 1)
            await store.finish()
        }
    }

    /// 驗證點擊新增時，呈現不帶付款方式分類的新增表單
    @Test
    func addButtonTapped_點擊新增_呈現對應表單() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let store = TestStore(initialState: OrderSourceManagementFeature.State()) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.view(.addButtonTapped)) {
                $0.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            }

            // Then
            #expect(
                store.state.destination
                    == .add(LookupAddFormFeature.State(hasClassification: false))
            )
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    // spectra-scenario: lookup-management / Add a lookup item
    /// 驗證新增名稱前後含空白時，寫入服務與目錄的都是修剪後的名稱，送出的付款方式旗標被捨棄
    @Test
    func destination_新增名稱含前後空白_寫入修剪後名稱() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            let observedKinds = LockIsolated<[LookupKind]>([])
            let writes = LockIsolated<[LookupItemAddition]>([])
            let submittedFlags = PaymentMethodFlags(isCardless: false, isBankTransfer: true)
            let expectedAddition = LookupItemAddition(name: "手作小物", flags: .none)
            let returnedCatalog = LookupCatalog(orderSourceInfos: [.fixture(name: "手作小物")])
            var initialState = OrderSourceManagementFeature.State()
            initialState.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            } withDependencies: {
                $0.lookupService.addItem = { kind, addition in
                    observedKinds.withValue {
                        $0.append(kind)
                    }
                    writes.withValue {
                        $0.append(addition)
                    }
                    return returnedCatalog
                }
            }

            // When
            await store.send(
                .destination(
                    .presented(
                        .add(.view(.saveButtonTapped(name: " 手作小物 ", flags: submittedFlags)))
                    )
                )
            )

            // Then
            await store.receive(\.destination.presented.add.delegate.saved) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
                $0.$catalog.withLock {
                    $0 = returnedCatalog
                }
            }
            await store.receive(\.addResponse.success, returnedCatalog)
            #expect(observedKinds.value == [.orderSource])
            #expect(writes.value == [expectedAddition])
            #expect(store.state.items == ["手作小物"])
            #expect(sharedCatalog.names(for: .orderSource) == ["手作小物"])
            await store.finish()
        }
    }

    /// 驗證點擊刪除時，呈現帶入該項目名稱的刪除確認框，目錄內容維持不變
    @Test
    func deleteButtonTapped_點擊刪除_呈現刪除確認() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let state = OrderSourceManagementFeature.State()
            state.$catalog.withLock {
                $0.orderSourceInfos = [.fixture(name: "蝦皮")]
            }
            let store = TestStore(initialState: state) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.view(.deleteButtonTapped(name: "蝦皮"))) {
                $0.destination = OrderSourceManagementFeatureTestSupport.deleteConfirmationAlert(
                    name: "蝦皮"
                )
            }

            // Then
            #expect(
                store.state.destination
                    == OrderSourceManagementFeatureTestSupport.deleteConfirmationAlert(name: "蝦皮")
            )
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    // spectra-scenario: lookup-management / Delete a lookup item
    /// 驗證確認刪除後，服務以訂單來源種類與名稱被呼叫一次，共用目錄與清單都移除該項目
    ///
    /// - Note: 寫入失敗保留項目由 `destination_刪除寫入失敗_保留項目並呈現通知()` 覆蓋
    @Test
    func destination_確認刪除項目_寫入並移除項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = OrderSourceManagementFeature.State()
            state.$catalog.withLock {
                $0.orderSourceInfos = [.fixture(name: "蝦皮")]
            }
            state.destination = OrderSourceManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "蝦皮"
            )
            let observedKinds = LockIsolated<[LookupKind]>([])
            let removeCalls = LockIsolated<[String]>([])
            let store = TestStore(initialState: state) {
                OrderSourceManagementFeature()
            } withDependencies: {
                $0.lookupService.removeItem = { kind, name in
                    observedKinds.withValue {
                        $0.append(kind)
                    }
                    removeCalls.withValue {
                        $0.append(name)
                    }
                    return LookupCatalog()
                }
            }

            // When
            await store.send(.destination(.presented(.alert(.confirmDelete(name: "蝦皮"))))) {
                $0.destination = nil
            }

            // Then
            await store.receive(\.deleteResponse.success, LookupCatalog()) {
                $0.$catalog.withLock {
                    $0.orderSourceInfos = []
                }
            }
            #expect(observedKinds.value == [.orderSource])
            #expect(removeCalls.value == ["蝦皮"])
            #expect(store.state.items.isEmpty)
            await store.finish()
        }
    }

    /// 驗證點擊編輯時，呈現以該訂單來源既有設定為草稿的編輯表單
    @Test
    func editButtonTapped_點擊編輯_呈現編輯表單草稿為既有設定() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let configured = OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.02"))]
                    ),
                ]
            )
            var catalog = LookupCatalog(orderSourceInfos: [configured, instagram])
            catalog.feeItems = [
                .fixture(name: "平台手續費", calculation: .rate, defaultValue: Decimal.literal("0.05")),
            ]
            catalog.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            let initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.view(.editButtonTapped(name: "蝦皮"))) {
                $0.destination = .edit(
                    OrderSourceEditFormFeature.State(original: configured, catalog: catalog)
                )
            }

            // Then
            let edit = store.state.destination?.edit
            #expect(edit?.original == configured)
            #expect(
                edit?.draftFees == [
                    OrderSourceFeeDraft(feeItemName: "平台手續費", value: Decimal.literal("5")),
                ]
            )
            #expect(
                edit?.draftAcceptedPaymentMethods == [
                    AcceptedPaymentMethodDraft(
                        paymentMethodName: "信用卡",
                        fees: [
                            OrderSourceFeeDraft(feeItemName: "平台手續費", value: Decimal.literal("2")),
                        ],
                        savedFees: [
                            FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.02")),
                        ]
                    ),
                ]
            )
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / Configure a platform fee and an accepted payment method
    /// 驗證編輯表單送出後，寫入服務收到整份設定與撞名處理方式，目錄整份採用寫入交易回傳的內容，名稱沒有改變時不送出改名委派
    @Test
    func destination_編輯表單送出成功_整份採用服務回傳的目錄() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let fee = FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))
            let edited = OrderSourceInfo.fixture(name: "蝦皮", fees: [fee])
            let catalog = LookupCatalog(orderSourceInfos: [shopee])
            let written = LookupCatalog(orderSourceInfos: [edited])
            let originalNames = LockIsolated<[String]>([])
            let submittedInfos = LockIsolated<[OrderSourceInfo]>([])
            let policies = LockIsolated<[OrderSourceCollisionPolicy]>([])
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.destination = .edit(
                OrderSourceEditFormFeature.State(original: shopee, catalog: catalog)
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            } withDependencies: {
                $0.lookupService.updateOrderSource = { name, info, policy in
                    originalNames.withValue {
                        $0.append(name)
                    }
                    submittedInfos.withValue {
                        $0.append(info)
                    }
                    policies.withValue {
                        $0.append(policy)
                    }
                    return .written(written)
                }
            }

            // When
            await store.send(
                .destination(
                    .presented(
                        .edit(
                            .delegate(
                                .saved(
                                    OrderSourceEditSubmission(
                                        originalName: "蝦皮",
                                        edited: edited,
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
            #expect(originalNames.value == ["蝦皮"])
            #expect(submittedInfos.value == [edited])
            #expect(policies.value == [.refuse])
            #expect(store.state.queue.isFormSheetDismissing)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / Renaming without a collision keeps the configuration
    /// 驗證改名成功後，服務收到保留設定的新名稱，目錄採用寫入交易回傳的內容，並送出只包含新舊名稱的改名委派給上層
    @Test
    func destination_編輯表單改名成功_送出改名委派() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let fee = FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))
            let configured = OrderSourceInfo.fixture(name: "蝦皮", fees: [fee])
            let renamed = OrderSourceInfo.fixture(name: "蝦皮購物", fees: [fee])
            let catalog = LookupCatalog(orderSourceInfos: [configured])
            let written = LookupCatalog(orderSourceInfos: [renamed])
            let originalNames = LockIsolated<[String]>([])
            let submittedInfos = LockIsolated<[OrderSourceInfo]>([])
            let policies = LockIsolated<[OrderSourceCollisionPolicy]>([])
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.destination = .edit(
                OrderSourceEditFormFeature.State(original: configured, catalog: catalog)
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            } withDependencies: {
                $0.lookupService.updateOrderSource = { name, info, policy in
                    originalNames.withValue {
                        $0.append(name)
                    }
                    submittedInfos.withValue {
                        $0.append(info)
                    }
                    policies.withValue {
                        $0.append(policy)
                    }
                    return .written(written)
                }
            }

            // When
            await store.send(
                .destination(
                    .presented(
                        .edit(
                            .delegate(
                                .saved(
                                    OrderSourceEditSubmission(
                                        originalName: "蝦皮",
                                        edited: renamed,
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
            await store.receive(
                \.delegate.itemRenamed,
                LookupItemRename(oldName: "蝦皮", newName: "蝦皮購物")
            )
            #expect(store.state.queue.isFormSheetDismissing)
            #expect(originalNames.value == ["蝦皮"])
            #expect(submittedInfos.value == [renamed])
            #expect(policies.value == [.refuse])
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / Merging order sources takes the union
    /// 驗證合併成功時，服務以合併的撞名處理寫入，目錄採用寫入交易回傳的內容，並送出改名委派給上層
    @Test
    func destination_編輯表單合併成功_採用目錄並送出改名委派() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let fee = FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))
            let merged = OrderSourceInfo.fixture(name: "Instagram", fees: [fee])
            let catalog = LookupCatalog(orderSourceInfos: [shopee, instagram])
            let written = LookupCatalog(orderSourceInfos: [merged])
            let policies = LockIsolated<[OrderSourceCollisionPolicy]>([])
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.destination = .edit(
                OrderSourceEditFormFeature.State(original: shopee, catalog: catalog)
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            } withDependencies: {
                $0.lookupService.updateOrderSource = { _, _, policy in
                    policies.withValue {
                        $0.append(policy)
                    }
                    return .written(written)
                }
            }

            // When
            await store.send(
                .destination(
                    .presented(
                        .edit(
                            .delegate(
                                .saved(
                                    OrderSourceEditSubmission(
                                        originalName: "蝦皮",
                                        edited: merged,
                                        collision: .merge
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
            await store.receive(
                \.delegate.itemRenamed,
                LookupItemRename(oldName: "蝦皮", newName: "Instagram")
            )
            #expect(store.state.queue.isFormSheetDismissing)
            #expect(policies.value == [.merge])
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A fee item on both the order source and a payment method is refused
    /// 驗證服務拒絕寫入且表單仍在關閉時，暫存拒絕原因且目錄維持原樣
    @Test
    func updateResponse_服務拒絕且表單關閉中_暫存原因且設定不變() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let catalog = LookupCatalog(orderSourceInfos: [shopee])
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.queue.isFormSheetDismissing = true
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }
            let feeItemName = "Alpha"
            let rejection = OrderSourceRejection.invalidConfiguration(
                .feeItemOnSourceAndPaymentMethod(feeItemName: feeItemName)
            )

            // When
            await store.send(.updateResponse(result: .success(.rejected(rejection)), rename: nil)) {
                $0.queue.pendingNotice = .orderSourceRejected(rejection)
            }

            // Then
            #expect(store.state.notice == nil)
            #expect(store.state.queue.isFormSheetDismissing)
            #expect(store.state.catalog == catalog)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A failed configuration write leaves the source unchanged
    /// 驗證寫入失敗且表單仍在關閉時，暫存失敗通知且目錄維持原樣
    @Test
    func updateResponse_寫入失敗且表單關閉中_暫存通知且設定不變() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let catalog = LookupCatalog(orderSourceInfos: [shopee])
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.queue.isFormSheetDismissing = true
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }
            let underlyingError = TestErrors.makeUnderlyingError(message: "boom")

            // When
            await store.send(
                .updateResponse(
                    result: .failure(.saveFailed(underlying: underlyingError)),
                    rename: nil
                )
            ) {
                $0.queue.pendingNotice = .orderSourceUpdate
            }

            // Then
            #expect(store.state.notice == nil)
            #expect(store.state.queue.isFormSheetDismissing)
            #expect(store.state.catalog == catalog)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單關閉後才呈現暫存的拒絕原因，清除暫存且目錄維持原樣
    @Test
    func formSheetDismissed_暫存設定拒絕原因_呈現原因通知且設定不變() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let catalog = LookupCatalog(orderSourceInfos: [shopee])
            let feeItemName = "Alpha"
            let rejection = OrderSourceRejection.invalidConfiguration(
                .feeItemOnSourceAndPaymentMethod(feeItemName: feeItemName)
            )
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.queue.isFormSheetDismissing = true
            initialState.queue.pendingNotice = .orderSourceRejected(rejection)
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
                $0.queue.pendingNotice = nil
                $0.notice = OrderSourceManagementFeatureTestSupport.writeFailureAlert(
                    message: LocalizedStringResource(
                        "orders.lookup.message.orderSourceFeeOnBoth",
                        defaultValue: "\(feeItemName)"
                    )
                )
            }

            // Then
            #expect(store.state.catalog == catalog)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單關閉後才呈現暫存的寫入失敗通知，清除暫存且目錄維持原樣
    @Test
    func formSheetDismissed_暫存寫入失敗_呈現失敗通知且設定不變() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let catalog = LookupCatalog(orderSourceInfos: [shopee])
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0 = catalog
            }
            initialState.queue.isFormSheetDismissing = true
            initialState.queue.pendingNotice = .orderSourceUpdate
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
                $0.queue.pendingNotice = nil
                $0.notice = OrderSourceManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.orderSourceUpdatedTry"
                )
            }

            // Then
            #expect(store.state.catalog == catalog)
            await store.finish()
        }
    }
}
