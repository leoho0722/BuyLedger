//
//  RootFeatureLookupRenameTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 TestStore 驗證訂單來源、商品類別與對帳狀態改名後，引用舊名的訂單如何改寫
@MainActor
struct RootFeatureLookupRenameTests {

    // spectra-scenario: lookup-management / Configure a platform fee and an accepted payment method
    // spectra-scenario: lookup-management / Renaming without a collision keeps the configuration
    /// 驗證訂單來源編輯表單送出改名後，目錄與引用舊名的訂單都換成新名稱，訂單改寫由 Root 送出的調整請求完成
    @Test
    func more_訂單來源改名_透過編輯寫入改寫訂單() async {
        // Given
        let order = RootFeatureTestSupport.makeOrder(id: "T-OS", orderSource: "舊來源")
        let renamedOrder = RootFeatureTestSupport.rebuiltOrder(order, orderSource: "新來源")
        let original = OrderSourceInfo.fixture(name: "舊來源")
        var state = RootFeatureTestSupport.makeIsolatedRootState(lookupKind: .orderSource)
        state.orders.$orders.withLock {
            $0 = [order]
        }
        state.more.catalog.$catalog.withLock {
            $0.orderSourceInfos = [original]
        }
        state.more.path[id: 0, case: \.orderSourceManagement]?.destination = .edit(
            OrderSourceEditFormFeature.State(
                original: original,
                catalog: LookupCatalog(orderSourceInfos: [original])
            )
        )
        let fee = FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))
        let updatedNames = LockIsolated<[String]>([])
        let submittedInfos = LockIsolated<[OrderSourceInfo]>([])
        let returnedCatalog = LookupCatalog(orderSourceInfos: [.fixture(name: "新來源", fees: [fee])])
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(TestDependencies.fixedNow)
            $0.calendar = TestDependencies.fixedCalendar
            $0.lookupService.updateOrderSource = { originalName, edited, _ in
                updatedNames.withValue {
                    $0.append(originalName)
                }
                submittedInfos.withValue {
                    $0.append(edited)
                }
                return .written(returnedCatalog)
            }
        }
        let rename = LookupItemRename(oldName: "舊來源", newName: "新來源")
        let cascade = OrdersCascadeRequest.lookupItemRenamed(kind: .orderSource, rename: rename)
        let submission = OrderSourceEditSubmission(
            originalName: "舊來源",
            edited: .fixture(name: "新來源", fees: [fee]),
            collision: .refuse
        )

        // When
        await store.send(
            .more(
                .path(
                    .element(
                        id: 0,
                        action: .orderSourceManagement(
                            .destination(.presented(.edit(.delegate(.saved(submission)))))
                        )
                    )
                )
            )
        ) {
            $0.more.path[id: 0, case: \.orderSourceManagement]?.destination = nil
            $0.more.path[id: 0, case: \.orderSourceManagement]?.queue.isFormSheetDismissing = true
        }

        // Then
        await store.receive(\.more.path[id: 0].orderSourceManagement.updateResponse) {
            $0.more.catalog.$catalog.withLock {
                $0 = returnedCatalog
            }
            $0.campaigns.$orders.withLock {
                $0 = [renamedOrder]
            }
            $0.more.$orders.withLock {
                $0 = [renamedOrder]
            }
            $0.orders.$orders.withLock {
                $0 = [renamedOrder]
            }
        }
        await store.receive(\.more.path[id: 0].orderSourceManagement.delegate.itemRenamed, rename)
        await store.receive(\.more.delegate, .lookupItemRenamed(kind: .orderSource, rename: rename))
        await store.receive(\.orders.rootRequest.cascade, cascade)
        await store.receive(\.orders.writes.cascadeRequested, cascade) {
            $0.dashboard.orders = [renamedOrder]
            $0.insights.orders = [renamedOrder]
        }
        #expect(updatedNames.value == ["舊來源"])
        #expect(submittedInfos.value == [.fixture(name: "新來源", fees: [fee])])
        #expect(store.state.more.path[id: 0, case: \.orderSourceManagement]?.items == ["新來源"])
        let options = store.state.orders.makeEditOptions(
            now: TestDependencies.fixedNow,
            calendar: TestDependencies.fixedCalendar
        )
        #expect(options.orderSources.contains("新來源"))
        #expect(!options.orderSources.contains("舊來源"))
        #expect(store.state.orders.orders.first?.orderSource == "新來源")
        await store.finish()
    }

    // spectra-scenario: lookup-management / Rename a lookup item
    // spectra-scenario: lookup-management / Renaming reaches every consumer once the write succeeds
    /// 驗證商品類別改名成功後，類別清單與引用舊名的訂單都換成新名稱，訂單改寫由 Root 送出的調整請求完成
    @Test
    func more_分類改名_透過委派改寫訂單() async {
        // Given
        let order = RootFeatureTestSupport.makeOrder(
            id: "T-CAT",
            orderSource: "舊類別",
            categories: ["舊類別"],
            paymentMethod: "舊類別",
            reconciliationStatus: "舊類別"
        )
        let renamedOrder = RootFeatureTestSupport.rebuiltOrder(order, categories: ["新類別"])
        var state = RootFeatureTestSupport.makeIsolatedRootState(lookupKind: .category)
        state.orders.$orders.withLock {
            $0 = [order]
        }
        state.more.catalog.$catalog.withLock { $0.categories = ["舊類別"] }
        state.more.path[id: 0, case: \.lookupManagement]?.destination = .rename(
            LookupRenameFormFeature.State(originalName: "舊類別")
        )
        let renameKinds = LockIsolated<[LookupManagedKind]>([])
        let returnedCatalog = LookupCatalog(categories: ["新類別"])
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(TestDependencies.fixedNow)
            $0.calendar = TestDependencies.fixedCalendar
            $0.lookupService.renameItem = { kind, _ in
                renameKinds.withValue {
                    $0.append(kind)
                }
                return returnedCatalog
            }
        }
        let rename = LookupItemRename(oldName: "舊類別", newName: "新類別")
        let expectedOutcome = LookupRenameOutcome(rename: rename, catalog: returnedCatalog)
        let cascade = OrdersCascadeRequest.lookupItemRenamed(kind: .category, rename: rename)

        // When
        await store.send(
            .more(
                .path(
                    .element(
                        id: 0,
                        action: .lookupManagement(
                            .destination(.presented(.rename(.view(.saveButtonTapped(name: "新類別")))))
                        )
                    )
                )
            )
        )

        // Then
        await store.receive(
            \.more.path[id: 0].lookupManagement.destination.presented.rename.delegate.saved
        ) {
            $0.more.path[id: 0, case: \.lookupManagement]?.destination = nil
            $0.more.path[id: 0, case: \.lookupManagement]?.queue.isFormSheetDismissing = true
            $0.more.catalog.$catalog.withLock {
                $0.categories = ["新類別"]
            }
            $0.campaigns.$orders.withLock {
                $0 = [renamedOrder]
            }
            $0.more.$orders.withLock {
                $0 = [renamedOrder]
            }
            $0.orders.$orders.withLock {
                $0 = [renamedOrder]
            }
        }
        await store.receive(
            \.more.path[id: 0].lookupManagement.renameResponse.success,
            expectedOutcome
        )
        await store.receive(\.more.path[id: 0].lookupManagement.delegate.itemRenamed, rename)
        await store.receive(\.more.delegate, .lookupItemRenamed(kind: .category, rename: rename))
        await store.receive(\.orders.rootRequest.cascade, cascade)
        await store.receive(\.orders.writes.cascadeRequested, cascade) {
            $0.dashboard.orders = [renamedOrder]
            $0.insights.orders = [renamedOrder]
        }
        #expect(renameKinds.value == [.category])
        #expect(store.state.more.path[id: 0, case: \.lookupManagement]?.items == ["新類別"])
        #expect(store.state.orders.list.availableCategories.contains("新類別"))
        #expect(!store.state.orders.list.availableCategories.contains("舊類別"))
        #expect(store.state.orders.orders.first?.categories == ["新類別"])
        await store.finish()
    }

    // spectra-scenario: lookup-management / Rename a lookup item
    // spectra-scenario: lookup-management / Renaming reaches every consumer once the write succeeds
    /// 驗證對帳狀態改名成功後，對帳狀態清單與引用舊名的訂單都換成新名稱，訂單改寫由 Root 送出的調整請求完成
    @Test
    func more_對帳狀態改名_透過委派改寫訂單() async {
        // Given
        let order = RootFeatureTestSupport.makeOrder(id: "T-RS", reconciliationStatus: "待對帳")
        let renamedOrder = RootFeatureTestSupport.rebuiltOrder(order, reconciliationStatus: "已對帳")
        var state = RootFeatureTestSupport.makeIsolatedRootState(lookupKind: .reconciliationStatus)
        state.orders.$orders.withLock {
            $0 = [order]
        }
        state.more.catalog.$catalog.withLock {
            $0.reconciliationStatuses = ["待對帳"]
        }
        state.more.path[id: 0, case: \.lookupManagement]?.destination = .rename(
            LookupRenameFormFeature.State(originalName: "待對帳")
        )
        let renameKinds = LockIsolated<[LookupManagedKind]>([])
        let returnedCatalog = LookupCatalog(reconciliationStatuses: ["已對帳"])
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(TestDependencies.fixedNow)
            $0.calendar = TestDependencies.fixedCalendar
            $0.lookupService.renameItem = { kind, _ in
                renameKinds.withValue {
                    $0.append(kind)
                }
                return returnedCatalog
            }
        }
        let rename = LookupItemRename(oldName: "待對帳", newName: "已對帳")
        let expectedOutcome = LookupRenameOutcome(rename: rename, catalog: returnedCatalog)
        let cascade = OrdersCascadeRequest.lookupItemRenamed(
            kind: .reconciliationStatus,
            rename: rename
        )

        // When
        await store.send(
            .more(
                .path(
                    .element(
                        id: 0,
                        action: .lookupManagement(
                            .destination(.presented(.rename(.view(.saveButtonTapped(name: "已對帳")))))
                        )
                    )
                )
            )
        )

        // Then
        await store.receive(
            \.more.path[id: 0].lookupManagement.destination.presented.rename.delegate.saved
        ) {
            $0.more.path[id: 0, case: \.lookupManagement]?.destination = nil
            $0.more.path[id: 0, case: \.lookupManagement]?.queue.isFormSheetDismissing = true
            $0.more.catalog.$catalog.withLock {
                $0.reconciliationStatuses = ["已對帳"]
            }
            $0.campaigns.$orders.withLock {
                $0 = [renamedOrder]
            }
            $0.more.$orders.withLock {
                $0 = [renamedOrder]
            }
            $0.orders.$orders.withLock {
                $0 = [renamedOrder]
            }
        }
        await store.receive(
            \.more.path[id: 0].lookupManagement.renameResponse.success,
            expectedOutcome
        )
        await store.receive(\.more.path[id: 0].lookupManagement.delegate.itemRenamed, rename)
        await store.receive(
            \.more.delegate,
            .lookupItemRenamed(kind: .reconciliationStatus, rename: rename)
        )
        await store.receive(\.orders.rootRequest.cascade, cascade)
        await store.receive(\.orders.writes.cascadeRequested, cascade) {
            $0.dashboard.orders = [renamedOrder]
            $0.insights.orders = [renamedOrder]
        }
        #expect(renameKinds.value == [.reconciliationStatus])
        #expect(store.state.more.path[id: 0, case: \.lookupManagement]?.items == ["已對帳"])
        let options = store.state.orders.makeEditOptions(
            now: TestDependencies.fixedNow,
            calendar: TestDependencies.fixedCalendar
        )
        #expect(options.reconciliationStatuses.contains("已對帳"))
        #expect(!options.reconciliationStatuses.contains("待對帳"))
        #expect(store.state.orders.orders.first?.reconciliationStatus == "已對帳")
        await store.finish()
    }
}
