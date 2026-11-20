//
//  LookupManagementFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/5/29.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `LookupManagementFeature` 的單元測試，以 TestStore 逐步驗證主檔目錄的載入、項目的新增與刪除
@MainActor
struct LookupManagementFeatureTests {

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /// 驗證任一種類載入成功時，只替換該種類的目錄清單、其他種類維持原樣，並清除載入失敗的標記
    ///
    /// - Parameter kind: 要載入的主檔種類
    @Test(arguments: LookupManagedKind.allCases)
    func task_指定查詢種類_載入對應項目(kind: LookupManagedKind) async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = LookupManagementFeature.State(kind: kind)
            state.hasLoadFailed = true
            state.$catalog.withLock {
                $0.orderSourceInfos = [.fixture(name: "舊來源")]
                $0.categories = ["舊類別"]
                $0.paymentMethods = [PaymentMethodInfo(name: "舊付款", flags: .none)]
                $0.reconciliationStatuses = ["舊狀態"]
            }
            let reads = LockIsolated(0)
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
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
                switch kind {
                case .category:
                    $0.$catalog.withLock {
                        $0.categories = ["新類別"]
                    }

                case .reconciliationStatus:
                    $0.$catalog.withLock {
                        $0.reconciliationStatuses = ["新狀態"]
                    }
                }
            }
            #expect(reads.value == 1)
            await store.finish()
        }
    }

    /// 驗證點擊新增時，依目前的主檔種類呈現新增表單，是否帶付款方式分類由案例決定
    ///
    /// - Parameter example: 主檔種類與表單是否帶付款方式分類
    @Test(arguments: LookupAdditionExample.examples)
    func addButtonTapped_點擊新增_呈現對應表單(example: LookupAdditionExample) async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let store = TestStore(initialState: LookupManagementFeature.State(kind: example.kind)) {
                LookupManagementFeature()
            }

            // When
            await store.send(.view(.addButtonTapped)) {
                $0.destination = .add(
                    LookupAddFormFeature.State(hasClassification: example.hasClassification)
                )
            }

            // Then
            #expect(
                store.state.destination
                    == .add(
                        LookupAddFormFeature.State(hasClassification: example.hasClassification)
                    )
            )
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    // spectra-scenario: lookup-management / Add a lookup item
    /// 驗證新增名稱前後含空白時，寫入服務與目錄的都是修剪後的名稱，旗標依案例保留或捨棄
    ///
    /// - Parameter example: 主檔種類及該種類應寫入的付款方式旗標
    @Test(arguments: LookupAdditionExample.examples)
    func destination_新增名稱含前後空白_寫入修剪後名稱(example: LookupAdditionExample) async {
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
            let expectedAddition = LookupItemAddition(name: "手作小物", flags: example.expectedFlags)
            let returnedCatalog: LookupCatalog
            switch example.kind {
            case .category:
                returnedCatalog = LookupCatalog(categories: ["手作小物"])

            case .reconciliationStatus:
                returnedCatalog = LookupCatalog(reconciliationStatuses: ["手作小物"])
            }
            var initialState = LookupManagementFeature.State(kind: example.kind)
            initialState.destination = .add(
                LookupAddFormFeature.State(hasClassification: example.hasClassification)
            )
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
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
            #expect(observedKinds.value == [example.kind.lookupKind])
            #expect(writes.value == [expectedAddition])
            #expect(store.state.items == [expectedAddition.name])
            #expect(sharedCatalog.names(for: example.kind.lookupKind) == ["手作小物"])
            await store.finish()
        }
    }

    /// 驗證點擊刪除時，呈現帶入該項目名稱的刪除確認框，目錄內容維持不變
    @Test
    func deleteButtonTapped_點擊刪除_呈現刪除確認() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let state = LookupManagementFeature.State(kind: .category)
            state.$catalog.withLock {
                $0.categories = ["服飾"]
            }
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
            }

            // When
            await store.send(.view(.deleteButtonTapped(name: "服飾"))) {
                $0.destination = LookupManagementFeatureTestSupport.deleteConfirmationAlert(
                    name: "服飾"
                )
            }

            // Then
            #expect(
                store.state.destination
                    == LookupManagementFeatureTestSupport.deleteConfirmationAlert(name: "服飾")
            )
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    // spectra-scenario: lookup-management / Delete a lookup item
    /// 驗證確認刪除後，服務以該種類與名稱被呼叫一次，共用目錄與清單都移除該項目
    ///
    /// - Note: 寫入失敗保留項目由 `destination_刪除寫入失敗_保留項目並呈現通知()` 覆蓋
    @Test
    func destination_確認刪除項目_寫入並移除項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = LookupManagementFeature.State(kind: .category)
            state.$catalog.withLock {
                $0.categories = ["服飾"]
            }
            state.destination = LookupManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "服飾"
            )
            let observedKinds = LockIsolated<[LookupKind]>([])
            let removeCalls = LockIsolated<[String]>([])
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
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
            await store.send(.destination(.presented(.alert(.confirmDelete(name: "服飾"))))) {
                $0.destination = nil
            }

            // Then
            await store.receive(\.deleteResponse.success, LookupCatalog()) {
                $0.$catalog.withLock {
                    $0.categories = []
                }
            }
            #expect(observedKinds.value == [.category])
            #expect(removeCalls.value == ["服飾"])
            #expect(store.state.items.isEmpty)
            await store.finish()
        }
    }
}

// MARK: - Nested Types

extension LookupManagementFeatureTests {

    /// 新增流程的參數化測試案例，每筆描述一種主檔的表單是否帶分類，以及新增後預期保存的旗標
    struct LookupAdditionExample: Sendable {

        /// 每種共用管理的主檔各一筆的新增案例，送入的付款方式旗標一律捨棄
        static let examples = [
            Self(kind: .category, hasClassification: false, expectedFlags: .none),
            Self(kind: .reconciliationStatus, hasClassification: false, expectedFlags: .none),
        ]

        /// 要新增的主檔種類
        let kind: LookupManagedKind

        /// 此主檔種類是否保留付款方式分類
        let hasClassification: Bool

        /// 此案例新增後預期保存的付款方式旗標
        let expectedFlags: PaymentMethodFlags
    }
}
