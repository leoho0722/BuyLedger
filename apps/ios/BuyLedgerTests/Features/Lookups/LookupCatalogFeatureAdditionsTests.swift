//
//  LookupCatalogFeatureAdditionsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `LookupCatalogFeature` 的單元測試，以 TestStore 逐步驗證新增項目的寫入、空白名稱略過與付款方式旗標保存
@MainActor
struct LookupCatalogFeatureAdditionsTests {

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    /// 驗證新增成功時，名稱加入目錄，並回報 `isStored` 為 `true`
    @Test
    func additionRequested_寫入成功_更新目錄並回報已儲存() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = LookupCatalogFeature.State()
            initialState.$catalog.withLock {
                $0.categories = ["美妝"]
            }
            let request = LookupAdditionRequest(
                id: UUID(0),
                kind: .category,
                name: "香氛",
                flags: .none
            )
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.date = .constant(TestDependencies.fixedNow)
                $0.calendar = TestDependencies.fixedCalendar
                $0.lookupService.addItem = { _, _ in
                    LookupCatalog(categories: ["美妝", "香氛"])
                }
            }

            // When
            await store.send(.additionRequested(request))

            // Then
            await store.receive(\.additionResponse) {
                $0.$catalog.withLock {
                    $0.categories = ["美妝", "香氛"]
                }
            }
            await store.receive(\.delegate, .additionCompleted(request, isStored: true))
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A failing catalog read fails the write
    /// 驗證新增失敗時，目錄維持不變，並回報 `isStored` 為 `false`
    @Test
    func additionRequested_寫入失敗_目錄不變並回報未儲存() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = LookupCatalogFeature.State()
            initialState.$catalog.withLock {
                $0.categories = ["美妝"]
            }
            let request = LookupAdditionRequest(
                id: UUID(0),
                kind: .category,
                name: "香氛",
                flags: .none
            )
            let underlying = TestDependencies.makeUnderlyingError(message: "寫入失敗")
            let failingAdd: LookupService.AddItem = { _, _ throws(PersistenceError) in
                throw .saveFailed(underlying: underlying)
            }
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.date = .constant(TestDependencies.fixedNow)
                $0.calendar = TestDependencies.fixedCalendar
                $0.lookupService.addItem = failingAdd
            }

            // When
            await store.send(.additionRequested(request))

            // Then
            await store.receive(\.additionResponse)
            await store.receive(\.delegate, .additionCompleted(request, isStored: false))
            #expect(store.state.catalog.categories == ["美妝"])
            await store.finish()
        }
    }

    /// 驗證名稱去除空白後為空時，略過新增，不寫入也不回報
    @Test
    func additionRequested_名稱為空白_略過不寫入() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let request = LookupAdditionRequest(
                id: UUID(0),
                kind: .category,
                name: " \n ",
                flags: .none
            )
            let store = TestStore(initialState: LookupCatalogFeature.State()) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.date = .constant(TestDependencies.fixedNow)
                $0.calendar = TestDependencies.fixedCalendar
            }

            // When
            await store.send(.additionRequested(request))

            // Then
            await store.finish()
            #expect(store.state.catalog.orderSources == [])
            #expect(store.state.catalog.categories == [])
            #expect(store.state.catalog.paymentMethods == [])
            #expect(store.state.catalog.reconciliationStatuses == [])
        }
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    /// 驗證新增付款方式成功時，`paymentMethods` 保留名稱與付款方式旗標，並回報已儲存
    @Test
    func additionRequested_新增付款方式成功_保留付款方式旗標() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let request = LookupAdditionRequest(
                id: UUID(0),
                kind: .paymentMethod,
                name: "信用卡",
                flags: PaymentMethodFlags(
                    isCardless: true,
                    isBankTransfer: false,
                    isCashOnDelivery: true
                )
            )
            let store = TestStore(initialState: LookupCatalogFeature.State()) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.date = .constant(TestDependencies.fixedNow)
                $0.calendar = TestDependencies.fixedCalendar
                $0.lookupService.addItem = { _, _ in
                    LookupCatalog(paymentMethods: [
                        PaymentMethodInfo(
                            name: "信用卡",
                            flags: PaymentMethodFlags(
                                isCardless: true,
                                isBankTransfer: false,
                                isCashOnDelivery: true
                            )
                        ),
                    ])
                }
            }

            // When
            await store.send(.additionRequested(request))

            // Then
            await store.receive(\.additionResponse) {
                $0.$catalog.withLock {
                    $0.paymentMethods = [
                        PaymentMethodInfo(
                            name: "信用卡",
                            flags: PaymentMethodFlags(
                                isCardless: true,
                                isBankTransfer: false,
                                isCashOnDelivery: true
                            )
                        ),
                    ]
                }
            }
            await store.receive(\.delegate, .additionCompleted(request, isStored: true))
            await store.finish()
        }
    }
}
