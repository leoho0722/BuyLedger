//
//  LookupCatalogFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `LookupCatalogFeature` 的單元測試，以 TestStore 逐步驗證主檔目錄的載入與讀取失敗保留
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct LookupCatalogFeatureTests {

    /// 驗證五種主檔都讀取成功時，`hasLoaded` 設為 `true`，五份目錄換成讀到的內容，並回報 `delegate(.loadFinished)`
    @Test
    func loadRequested_五種主檔都讀取成功_設定已載入並回報完成() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let reads = LockIsolated(0)
            let catalog = LookupCatalog(
                orderSourceInfos: [.fixture(name: "蝦皮")],
                categories: ["服飾", "美妝"],
                paymentMethods: [PaymentMethodInfo(name: "信用卡", flags: .none)],
                reconciliationStatuses: ["已對帳"]
            )
            let store = TestStore(initialState: LookupCatalogFeature.State()) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = makeFetchCatalog(
                    catalog: catalog,
                    failedKinds: [],
                    reads: reads
                )
            }

            // When
            await store.send(.loadRequested) {
                $0.isLoading = true
                $0.refreshGate.beginRead(sequence: 0)
            }

            // Then
            await store.receive(\.catalogResponse) {
                $0.isLoading = false
                $0.hasLoaded = true
                $0.$catalog.withLock {
                    $0.orderSourceInfos = [.fixture(name: "蝦皮")]
                    $0.categories = ["服飾", "美妝"]
                    $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
                    $0.reconciliationStatuses = ["已對帳"]
                }
            }
            await store.receive(\.delegate, .loadFinished)
            #expect(reads.value == 1)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / The lookup catalog is read before the orders load / one kind fails to read
    /// 驗證付款方式讀取失敗時，其他種類照常替換，`hasLoaded` 維持 `false`
    @Test
    func loadRequested_付款方式讀取失敗_其他種類照常替換且不設為已載入() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let reads = LockIsolated(0)
            let store = TestStore(initialState: LookupCatalogFeature.State()) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = makeFetchCatalog(
                    catalog: LookupCatalog(categories: ["服飾"]),
                    failedKinds: [.paymentMethod],
                    reads: reads
                )
            }

            // When
            await store.send(.loadRequested) {
                $0.isLoading = true
                $0.refreshGate.beginRead(sequence: 0)
            }

            // Then
            await store.receive(\.catalogResponse) {
                $0.isLoading = false
                $0.$catalog.withLock {
                    $0.categories = ["服飾"]
                }
            }
            await store.receive(\.delegate, .loadFinished)
            #expect(store.state.hasLoaded == false)
            await store.finish()
        }
    }

    /// 驗證付款方式讀取失敗時，`paymentMethods` 保留原有的付款方式，不以空清單覆寫，`hasLoaded` 維持 `false`
    @Test
    func loadRequested_付款方式讀取失敗_保留原有付款方式() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = LookupCatalogFeature.State()
            initialState.$catalog.withLock {
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            let reads = LockIsolated(0)
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = makeFetchCatalog(
                    catalog: LookupCatalog(),
                    failedKinds: [.paymentMethod],
                    reads: reads
                )
            }

            // When
            await store.send(.loadRequested) {
                $0.isLoading = true
                $0.refreshGate.beginRead(sequence: 0)
            }

            // Then
            await store.receive(\.catalogResponse) {
                $0.isLoading = false
            }
            await store.receive(\.delegate, .loadFinished)
            #expect(store.state.catalog.paymentMethods.map(\.name) == ["信用卡"])
            #expect(store.state.hasLoaded == false)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / The lookup catalog is read before the orders load / one kind fails to read
    /// 驗證尚未全部讀取成功 (`hasLoaded` 為 `false`) 時，載入請求會重新單次讀取主檔目錄
    @Test
    func loadRequested_尚未全部讀取成功_重新單次讀取() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = LookupCatalogFeature.State()
            initialState.$catalog.withLock {
                $0.categories = ["服飾"]
            }
            let reads = LockIsolated(0)
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = makeFetchCatalog(
                    catalog: LookupCatalog(categories: ["服飾"]),
                    failedKinds: [],
                    reads: reads
                )
            }

            // When
            await store.send(.loadRequested) {
                $0.isLoading = true
                $0.refreshGate.beginRead(sequence: 0)
            }

            // Then
            await store.receive(\.catalogResponse) {
                $0.isLoading = false
                $0.hasLoaded = true
            }
            await store.receive(\.delegate, .loadFinished)
            #expect(reads.value == 1)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / The lookup catalog is read before the orders load / one kind fails to read
    /// 驗證 `hasLoaded` 為 `true` 時，載入請求不重讀，立即回報完成且目錄不變
    @Test
    func loadRequested_已全部讀取過_不讀取並立即回報完成() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = LookupCatalogFeature.State()
            initialState.hasLoaded = true
            initialState.$catalog.withLock {
                $0.categories = ["服飾"]
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            }

            // When
            await store.send(.loadRequested)

            // Then
            await store.receive(\.delegate, .loadFinished)
            await store.finish()
        }
    }

    /// 驗證 `isLoading` 為 `true` 時，再次請求載入會略過，維持載入中，不重讀也不送出任何動作
    @Test
    func loadRequested_讀取進行中_略過不重讀() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = LookupCatalogFeature.State()
            initialState.isLoading = true
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            }

            // When
            await store.send(.loadRequested)

            // Then
            await store.finish()
            #expect(store.state.isLoading == true)
        }
    }

    // spectra-scenario: shared-presentation-store / A change during the first load
    /// 驗證第一次讀取途中收到變更時，先回報這次讀取完成，再重新讀取一次
    ///
    /// - Parameter isFirstReadIncomplete: 第一次讀取是否有種類讀取失敗
    @Test("第一次讀取主檔途中收到變更時，讀完後再讀一次", .timeLimit(.minutes(1)), arguments: [false, true])
    func refreshRequested_第一次讀取途中收到變更_讀完後再讀一次(isFirstReadIncomplete: Bool) async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let reads = LockIsolated(0)
            let firstRelease = Signal()
            let secondRelease = Signal()
            let changes = FakeLedgerChanges()
            let store = TestStore(initialState: LookupCatalogFeature.State()) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.ledgerChangeClient = changes.client
                $0.lookupService.fetchCatalog = {
                    let read = reads.withValue {
                        $0 += 1
                        return $0
                    }
                    guard read == 1 else {
                        await secondRelease.wait()
                        return LookupCatalogReadResult(
                            catalog: LookupCatalog(categories: ["服飾"]),
                            failedKinds: []
                        )
                    }
                    await firstRelease.wait()
                    return LookupCatalogReadResult(
                        catalog: LookupCatalog(),
                        failedKinds: isFirstReadIncomplete ? [.paymentMethod] : []
                    )
                }
            }
            await store.send(.loadRequested) {
                $0.isLoading = true
                $0.refreshGate.beginRead(sequence: 0)
            }

            // When
            changes.advance()
            await store.send(.refreshRequested(sequence: 1)) {
                _ = $0.refreshGate.requestRefresh(
                    sequence: 1,
                    currentSequence: 1,
                    hasLoaded: false,
                    isLoading: true
                )
            }
            firstRelease.send()

            // Then
            await store.receive(\.catalogResponse) {
                $0.isLoading = false
                $0.hasLoaded = !isFirstReadIncomplete
                $0.refreshGate.beginRead(sequence: 1)
            }
            await store.receive(\.delegate, .loadFinished)
            secondRelease.send()
            await store.receive(\.catalogResponse) {
                $0.hasLoaded = true
                $0.$catalog.withLock {
                    $0.categories = ["服飾"]
                }
            }
            await store.finish()
            #expect(reads.value == 2)
        }
    }

    // spectra-scenario: shared-presentation-store / A refresh fails
    /// 驗證重新讀取部分種類失敗時只更新讀到的種類、不回報完成也不改已載入旗標，下一次變更再讀
    @Test("部分種類重讀失敗時只更新讀到的種類，下次變更再讀", .timeLimit(.minutes(1)))
    func refreshRequested_部分種類讀取失敗_只更新讀到的種類且下次變更再讀() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = LookupCatalogFeature.State()
            initialState.hasLoaded = true
            initialState.$catalog.withLock {
                $0.categories = ["服飾"]
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            let reads = LockIsolated(0)
            let firstRelease = Signal()
            let secondRelease = Signal()
            let changes = FakeLedgerChanges()
            let store = TestStore(initialState: initialState) {
                LookupCatalogFeature()
            } withDependencies: {
                $0.ledgerChangeClient = changes.client
                $0.lookupService.fetchCatalog = {
                    let read = reads.withValue {
                        $0 += 1
                        return $0
                    }
                    guard read == 1 else {
                        await secondRelease.wait()
                        return LookupCatalogReadResult(
                            catalog: LookupCatalog(
                                categories: ["美妝"],
                                paymentMethods: [PaymentMethodInfo(name: "現金", flags: .none)]
                            ),
                            failedKinds: []
                        )
                    }
                    await firstRelease.wait()
                    return LookupCatalogReadResult(
                        catalog: LookupCatalog(categories: ["美妝"]),
                        failedKinds: [.paymentMethod]
                    )
                }
            }
            changes.advance()
            await store.send(.refreshRequested(sequence: 1)) {
                $0.refreshGate.beginRead(sequence: 1)
            }

            // When
            firstRelease.send()
            await store.receive(\.catalogResponse) {
                $0.$catalog.withLock {
                    $0.categories = ["美妝"]
                }
                _ = $0.refreshGate.finishRead(
                    sequence: 1,
                    currentSequence: 1,
                    isFirstLoad: false,
                    isSuccess: false
                )
            }
            #expect(store.state.hasLoaded)
            #expect(store.state.catalog.paymentMethods.map(\.name) == ["信用卡"])
            changes.advance()
            await store.send(.refreshRequested(sequence: 2)) {
                $0.refreshGate.beginRead(sequence: 2)
            }
            secondRelease.send()

            // Then
            await store.receive(\.catalogResponse) {
                $0.$catalog.withLock {
                    $0.paymentMethods = [PaymentMethodInfo(name: "現金", flags: .none)]
                }
            }
            await store.finish()
            #expect(reads.value == 2)
        }
    }
}

// MARK: - Private Method

private extension LookupCatalogFeatureTests {

    /// 建立單次讀取主檔的替身，記錄讀取次數；回傳指定的目錄與讀取失敗的種類
    ///
    /// - Parameters:
    ///   - catalog: 讀取時回傳的目錄，讀取失敗種類的清單應為空
    ///   - failedKinds: 回報為讀取失敗的種類
    ///   - reads: 累計的讀取次數
    /// - Returns: 可注入 `lookupService.fetchCatalog` 的替身
    func makeFetchCatalog(
        catalog: LookupCatalog,
        failedKinds: Set<LookupCatalogKind>,
        reads: LockIsolated<Int>
    ) -> LookupService.FetchCatalog {
        return {
            reads.withValue {
                $0 += 1
            }
            return LookupCatalogReadResult(catalog: catalog, failedKinds: failedKinds)
        }
    }
}
