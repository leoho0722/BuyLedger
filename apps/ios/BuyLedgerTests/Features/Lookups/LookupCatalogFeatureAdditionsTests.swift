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

/// `LookupCatalogFeature` 的單元測試，以 TestStore 逐步驗證新增項目的寫入、空白名稱略過、付款方式旗標保存，以及帶訂單來源的付款方式新增走單一寫入
@MainActor
@Suite(.dependencies(TestEnvironment.fixDateEnvironment))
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
            let underlying = TestErrors.makeUnderlyingError(message: "寫入失敗")
            let failingAdd: LookupService.AddItem = { _, _ throws(PersistenceError) in
                throw .saveFailed(underlying: underlying)
            }
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            } withDependencies: {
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

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    /// 驗證帶訂單來源的付款方式新增只呼叫一次接受清單寫入，帶著訂單來源與付款方式，不呼叫逐項新增，並整份採用寫入後的目錄
    @Test
    func additionRequested_帶訂單來源的付款方式_只呼叫一次接受清單寫入() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let flags = PaymentMethodFlags(
                isCardless: true,
                isBankTransfer: false,
                isCashOnDelivery: false
            )
            let request = LookupAdditionRequest(
                id: UUID(0),
                kind: .paymentMethod,
                name: "街口支付",
                flags: flags,
                orderSourceName: "官網"
            )
            let returnedCatalog = LookupCatalog(
                orderSourceInfos: [
                    OrderSourceInfo.fixture(
                        name: "官網",
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(paymentMethodName: "街口支付", fees: []),
                        ]
                    ),
                ],
                paymentMethods: [PaymentMethodInfo(name: "街口支付", flags: flags)]
            )
            let receivedOrderSources = LockIsolated<[String]>([])
            let receivedAdditions = LockIsolated<[LookupItemAddition]>([])
            let store = TestStore(initialState: LookupCatalogFeature.State()) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.lookupService.addAcceptedPaymentMethod = { orderSourceName, addition in
                    receivedOrderSources.withValue {
                        $0.append(orderSourceName)
                    }
                    receivedAdditions.withValue {
                        $0.append(addition)
                    }
                    return returnedCatalog
                }
            }

            // When
            await store.send(.additionRequested(request))

            // Then
            await store.receive(\.additionResponse) {
                $0.$catalog.withLock {
                    $0 = returnedCatalog
                }
            }
            await store.receive(\.delegate, .additionCompleted(request, isStored: true))
            await store.finish()
            #expect(receivedOrderSources.value == ["官網"])
            #expect(receivedAdditions.value == [LookupItemAddition(name: "街口支付", flags: flags)])
        }
    }

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    /// 驗證付款方式名稱已在主檔且旗標與請求不同時，目錄整份採用寫入後讀出的目錄，付款方式維持主檔原本的旗標
    @Test
    func additionRequested_付款方式名稱已存在且旗標不同_目錄維持主檔旗標() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let existing = PaymentMethodInfo(name: "信用卡", flags: .none)
            let shopee = OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])]
            )
            let initialState = LookupCatalogFeature.State()
            initialState.$catalog.withLock {
                $0.paymentMethods = [existing]
            }
            let request = LookupAdditionRequest(
                id: UUID(0),
                kind: .paymentMethod,
                name: "信用卡",
                flags: PaymentMethodFlags(
                    isCardless: true,
                    isBankTransfer: false,
                    isCashOnDelivery: false
                ),
                orderSourceName: "蝦皮"
            )
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.lookupService.addAcceptedPaymentMethod = { _, _ in
                    LookupCatalog(orderSourceInfos: [shopee], paymentMethods: [existing])
                }
            }

            // When
            await store.send(.additionRequested(request))

            // Then
            await store.receive(\.additionResponse) {
                $0.$catalog.withLock {
                    $0.orderSourceInfos = [shopee]
                }
            }
            await store.receive(\.delegate, .additionCompleted(request, isStored: true))
            await store.finish()
            #expect(store.state.catalog.paymentMethods == [existing])
            #expect(store.state.catalog.paymentMethodFlags(named: "信用卡").isCardless == false)
        }
    }

    /// 驗證付款方式請求沒有訂單來源時，沿用逐項新增，不呼叫接受清單寫入
    @Test
    func additionRequested_付款方式沒有訂單來源_沿用逐項新增() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let info = PaymentMethodInfo(name: "街口支付", flags: .none)
            let request = LookupAdditionRequest(
                id: UUID(0),
                kind: .paymentMethod,
                name: "街口支付",
                flags: .none
            )
            let store = TestStore(initialState: LookupCatalogFeature.State()) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.lookupService.addItem = { _, _ in
                    LookupCatalog(paymentMethods: [info])
                }
            }

            // When
            await store.send(.additionRequested(request))

            // Then
            await store.receive(\.additionResponse) {
                $0.$catalog.withLock {
                    $0.paymentMethods = [info]
                }
            }
            await store.receive(\.delegate, .additionCompleted(request, isStored: true))
            await store.finish()
        }
    }

    /// 驗證帶訂單來源的付款方式寫入失敗時，目錄維持不變，並回報 `isStored` 為 `false`
    @Test
    func additionRequested_帶訂單來源的付款方式寫入失敗_目錄不變並回報未儲存() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = LookupCatalogFeature.State()
            initialState.$catalog.withLock {
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            let request = LookupAdditionRequest(
                id: UUID(0),
                kind: .paymentMethod,
                name: "街口支付",
                flags: .none,
                orderSourceName: "官網"
            )
            let underlying = TestErrors.makeUnderlyingError(message: "寫入失敗")
            let failingAdd: LookupService.AddAcceptedPaymentMethod = { _, _ throws(PersistenceError) in
                throw .saveFailed(underlying: underlying)
            }
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.lookupService.addAcceptedPaymentMethod = failingAdd
            }

            // When
            await store.send(.additionRequested(request))

            // Then
            await store.receive(\.additionResponse)
            await store.receive(\.delegate, .additionCompleted(request, isStored: false))
            #expect(
                store.state.catalog.paymentMethods == [PaymentMethodInfo(name: "信用卡", flags: .none)]
            )
            await store.finish()
        }
    }
}
