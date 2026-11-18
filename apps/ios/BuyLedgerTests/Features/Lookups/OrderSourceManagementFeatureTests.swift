//
//  OrderSourceManagementFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `OrderSourceManagementFeature` 的單元測試，以 TestStore 逐步驗證訂單來源的載入、新增與刪除
@MainActor
struct OrderSourceManagementFeatureTests {

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /// 驗證訂單來源載入成功時，只替換訂單來源的目錄清單、其他種類維持原樣，並清除載入失敗的標記
    @Test
    func task_指定查詢種類_載入對應項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = OrderSourceManagementFeature.State()
            state.hasLoadFailed = true
            state.$catalog.withLock {
                $0.orderSources = ["舊來源"]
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
                            orderSources: ["新來源"],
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
                    $0.orderSources = ["新來源"]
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
            let submittedFlags = PaymentMethodFlags(
                isCardless: false,
                isBankTransfer: true,
                isCashOnDelivery: false
            )
            let expectedAddition = LookupItemAddition(name: "手作小物", flags: .none)
            let returnedCatalog = LookupCatalog(orderSources: ["手作小物"])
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
                $0.orderSources = ["蝦皮"]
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
                $0.orderSources = ["蝦皮"]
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
                    $0.orderSources = []
                }
            }
            #expect(observedKinds.value == [.orderSource])
            #expect(removeCalls.value == ["蝦皮"])
            #expect(store.state.items.isEmpty)
            await store.finish()
        }
    }
}
