//
//  OrderSourceManagementFeatureFormsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `OrderSourceManagementFeature` 的單元測試，以 TestStore 逐步驗證新增與改名表單的開啟、名稱檢查與送出
struct OrderSourceManagementFeatureFormsTests {

    /// 驗證新增表單送出只含空白與換行的名稱時，表單保持開啟，清單也不新增項目
    @Test
    @MainActor
    func destination_新增名稱為空白_表單保持開啟() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = OrderSourceManagementFeature.State()
            initialState.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            let expectedDestination = OrderSourceManagementFeature.Destination.State.add(
                LookupAddFormFeature.State(hasClassification: false)
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(
                .destination(.presented(.add(.view(.saveButtonTapped(name: "  \n", flags: .none)))))
            )

            // Then
            #expect(store.state.destination == expectedDestination)
            #expect(store.state.items.isEmpty)
            await store.finish()
        }
    }

    /// 驗證改名表單送出空白名稱或與原名稱相同的名稱時，表單保持開啟
    ///
    /// - Parameter name: 送出的名稱，空白或與原名稱相同
    @Test(arguments: ["", " \n ", "蝦皮"])
    @MainActor
    func destination_改名為空白或原名稱_表單保持開啟(name: String) async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = OrderSourceManagementFeature.State()
            initialState.destination = .rename(LookupRenameFormFeature.State(originalName: "蝦皮"))
            let expectedDestination = OrderSourceManagementFeature.Destination.State.rename(
                LookupRenameFormFeature.State(originalName: "蝦皮")
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(
                .destination(.presented(.rename(.view(.saveButtonTapped(name: name)))))
            )

            // Then
            #expect(store.state.destination == expectedDestination)
            await store.finish()
        }
    }

    /// 驗證點擊改名時，改名表單帶入該項目目前的名稱作為原名稱並呈現
    @Test
    @MainActor
    func renameButtonTapped_點擊改名_呈現改名表單() async {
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
            await store.send(.view(.renameButtonTapped(name: "蝦皮"))) {
                $0.destination = .rename(LookupRenameFormFeature.State(originalName: "蝦皮"))
            }

            // Then
            #expect(
                store.state.destination
                    == .rename(LookupRenameFormFeature.State(originalName: "蝦皮"))
            )
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    // spectra-scenario: lookup-management / Rename a lookup item
    /// 驗證改名表單送出新名稱後，寫入服務收到改名內容、清單與共享目錄都改為新名稱，並送出 `delegate(.itemRenamed)` 給父層
    @Test
    @MainActor
    func destination_重新命名項目_寫入改名並更新目錄與清單後通知上層() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = OrderSourceManagementFeature.State()
            state.$catalog.withLock {
                $0.orderSources = ["蝦皮"]
            }
            state.destination = .rename(LookupRenameFormFeature.State(originalName: "蝦皮"))
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            let observedKinds = LockIsolated<[LookupKind]>([])
            let writes = LockIsolated<[LookupItemRename]>([])
            let returnedCatalog = LookupCatalog(orderSources: ["蝦皮購物"])
            let store = TestStore(initialState: state) {
                OrderSourceManagementFeature()
            } withDependencies: {
                $0.lookupService.renameItem = { kind, itemRename in
                    observedKinds.withValue {
                        $0.append(kind)
                    }
                    writes.withValue {
                        $0.append(itemRename)
                    }
                    return returnedCatalog
                }
            }
            let rename = LookupItemRename(oldName: "蝦皮", newName: "蝦皮購物")
            let expectedOutcome = LookupRenameOutcome(rename: rename, catalog: returnedCatalog)

            // When
            await store.send(
                .destination(.presented(.rename(.view(.saveButtonTapped(name: " 蝦皮購物 ")))))
            )

            // Then
            await store.receive(\.destination.presented.rename.delegate.saved) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
                $0.$catalog.withLock {
                    $0.orderSources = ["蝦皮購物"]
                }
            }
            await store.receive(\.renameResponse.success, expectedOutcome)
            await store.receive(\.delegate.itemRenamed, rename)
            #expect(observedKinds.value == [.orderSource])
            #expect(store.state.items == ["蝦皮購物"])
            #expect(writes.value == [rename])
            #expect(sharedCatalog.names(for: .orderSource) == ["蝦皮購物"])
            await store.finish()
        }
    }
}
