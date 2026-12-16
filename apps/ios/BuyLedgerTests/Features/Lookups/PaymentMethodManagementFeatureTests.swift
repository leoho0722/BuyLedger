//
//  PaymentMethodManagementFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `PaymentMethodManagementFeature` 的單元測試，以 TestStore 逐步驗證付款方式的載入、新增與刪除
@MainActor
struct PaymentMethodManagementFeatureTests {

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /// 驗證付款方式載入成功時，只替換付款方式的目錄清單、其他種類維持原樣，並清除載入失敗的標記
    @Test
    func task_指定查詢種類_載入對應項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = PaymentMethodManagementFeature.State()
            state.hasLoadFailed = true
            state.$catalog.withLock {
                $0.orderSourceInfos = [.fixture(name: "舊來源")]
                $0.categories = ["舊類別"]
                $0.paymentMethods = [PaymentMethodInfo(name: "舊付款", flags: .none)]
                $0.reconciliationStatuses = ["舊狀態"]
            }
            let reads = LockIsolated(0)
            let store = TestStore(initialState: state) {
                PaymentMethodManagementFeature()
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
                                        isBankTransfer: false,
                                        isCashOnDelivery: false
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
                    $0.paymentMethods = [
                        PaymentMethodInfo(
                            name: "新付款",
                            flags: PaymentMethodFlags(
                                isCardless: true,
                                isBankTransfer: false,
                                isCashOnDelivery: false
                            )
                        ),
                    ]
                }
            }
            #expect(reads.value == 1)
            await store.finish()
        }
    }

    /// 驗證點擊新增時，呈現帶付款方式分類的新增表單
    @Test
    func addButtonTapped_點擊新增_呈現對應表單() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let store = TestStore(initialState: PaymentMethodManagementFeature.State()) {
                PaymentMethodManagementFeature()
            }

            // When
            await store.send(.view(.addButtonTapped)) {
                $0.destination = .add(LookupAddFormFeature.State(hasClassification: true))
            }

            // Then
            #expect(
                store.state.destination == .add(LookupAddFormFeature.State(hasClassification: true))
            )
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    // spectra-scenario: lookup-management / Add a lookup item
    /// 驗證新增名稱前後含空白時，寫入服務與目錄的都是修剪後的名稱，並保留送出的付款方式旗標
    @Test
    func destination_新增名稱含前後空白_寫入修剪後名稱() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            let observedKinds = LockIsolated<[LookupKind]>([])
            let writes = LockIsolated<[LookupItemAddition]>([])
            let submittedFlags = PaymentMethodFlags(
                isCardless: false,
                isBankTransfer: true,
                isCashOnDelivery: false
            )
            let expectedAddition = LookupItemAddition(name: "手作小物", flags: submittedFlags)
            let returnedCatalog = LookupCatalog(paymentMethods: [
                PaymentMethodInfo(name: "手作小物", flags: submittedFlags),
            ])
            var initialState = PaymentMethodManagementFeature.State()
            initialState.destination = .add(LookupAddFormFeature.State(hasClassification: true))
            let store = TestStore(initialState: initialState) {
                PaymentMethodManagementFeature()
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
            #expect(observedKinds.value == [.paymentMethod])
            #expect(writes.value == [expectedAddition])
            #expect(store.state.items == ["手作小物"])
            #expect(sharedCatalog.names(for: .paymentMethod) == ["手作小物"])
            await store.finish()
        }
    }

    /// 驗證點擊刪除時，呈現帶入該付款方式名稱的刪除確認框，目錄內容維持不變
    @Test
    func deleteButtonTapped_點擊刪除_呈現刪除確認() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let state = PaymentMethodManagementFeature.State()
            state.$catalog.withLock {
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            let store = TestStore(initialState: state) {
                PaymentMethodManagementFeature()
            }

            // When
            await store.send(.view(.deleteButtonTapped(name: "信用卡"))) {
                $0.destination = PaymentMethodManagementFeatureTestSupport.deleteConfirmationAlert(
                    name: "信用卡"
                )
            }

            // Then
            #expect(
                store.state.destination
                    == PaymentMethodManagementFeatureTestSupport.deleteConfirmationAlert(
                        name: "信用卡"
                    )
            )
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    // spectra-scenario: lookup-management / Delete a lookup item
    /// 驗證確認刪除後，服務以付款方式種類與名稱被呼叫一次，共用目錄與清單都移除該項目
    @Test
    func destination_確認刪除項目_寫入並移除項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = PaymentMethodManagementFeature.State()
            state.$catalog.withLock {
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            state.destination = PaymentMethodManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "信用卡"
            )
            let observedKinds = LockIsolated<[LookupKind]>([])
            let removeCalls = LockIsolated<[String]>([])
            let store = TestStore(initialState: state) {
                PaymentMethodManagementFeature()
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
            await store.send(.destination(.presented(.alert(.confirmDelete(name: "信用卡"))))) {
                $0.destination = nil
            }

            // Then
            await store.receive(\.deleteResponse.success, LookupCatalog()) {
                $0.$catalog.withLock {
                    $0.paymentMethods = []
                }
            }
            #expect(observedKinds.value == [.paymentMethod])
            #expect(removeCalls.value == ["信用卡"])
            #expect(store.state.items.isEmpty)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    /// 驗證刪除付款方式後，服務回傳的目錄中訂單來源的接受清單不含該付款方式時，共用目錄的訂單來源設定也同步更新
    @Test
    func destination_確認刪除項目_採用回傳目錄中已移除的接受清單() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            var state = PaymentMethodManagementFeature.State()
            state.$catalog.withLock {
                $0.paymentMethods = [
                    PaymentMethodInfo(name: "LINE Pay", flags: .none),
                    PaymentMethodInfo(name: "信用卡", flags: .none),
                ]
                $0.orderSourceInfos = [
                    .fixture(
                        name: "官網",
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(paymentMethodName: "LINE Pay", fees: []),
                            AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                        ]
                    ),
                ]
            }
            state.destination = PaymentMethodManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "LINE Pay"
            )
            let returnedCatalog = LookupCatalog(
                orderSourceInfos: [
                    .fixture(
                        name: "官網",
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                        ]
                    ),
                ],
                paymentMethods: [PaymentMethodInfo(name: "信用卡", flags: .none)]
            )
            let store = TestStore(initialState: state) {
                PaymentMethodManagementFeature()
            } withDependencies: {
                $0.lookupService.removeItem = { _, _ in
                    returnedCatalog
                }
            }

            // When
            await store.send(.destination(.presented(.alert(.confirmDelete(name: "LINE Pay"))))) {
                $0.destination = nil
            }

            // Then
            await store.receive(\.deleteResponse.success, returnedCatalog) {
                $0.$catalog.withLock {
                    $0 = returnedCatalog
                }
            }
            #expect(sharedCatalog.orderSourceInfos == returnedCatalog.orderSourceInfos)
            #expect(sharedCatalog.paymentMethods == returnedCatalog.paymentMethods)
            await store.finish()
        }
    }
}
