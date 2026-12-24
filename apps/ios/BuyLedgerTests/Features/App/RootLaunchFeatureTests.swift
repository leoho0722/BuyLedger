//
//  RootLaunchFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootLaunchFeature` 的單元測試，涵蓋資料遷移的準備、幣別快取寫入，以及系統時間變更的通知
@MainActor
struct RootLaunchFeatureTests {

    // spectra-scenario: legacy-store-import / The move is interrupted between any two steps
    /// 驗證資料遷移準備好之前主內容不出現，準備好之後才放行
    @Test
    func preparationRequested_準備資料遷移_完成後才放行主內容() async {
        // Given
        let release = AsyncStream<Void>.makeStream()
        var initial = makeIsolatedLaunchState()
        initial.gate = .preparing
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.migrationService.prepare = {
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next()
            }
        }

        // When
        await store.send(.preparationRequested)
        #expect(store.state.gate == .preparing)
        release.continuation.finish()

        // Then
        await store.receive(\.preparationFinished) {
            $0.gate = .ready
        }
        await store.finish()
    }

    // spectra-scenario: shadow-dual-write / The app is closed after every use
    /// 驗證主內容出現後先要求匯入，再要求每日比對
    @Test
    func loadRequested_主內容出現後_要求匯入再比對() async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = TestStore(initialState: makeIsolatedLaunchState()) {
            RootLaunchFeature()
        } withDependencies: {
            $0.currencyMetadataService.refreshIfStale = { _ in
                false
            }
            $0.currencyMetadataService.fetchCodes = {
                []
            }
            $0.migrationService.send = { request in
                requests.withValue {
                    $0.append(request)
                }
            }
            $0.significantTimeChangeService.changes = {
                AsyncStream {
                    $0.finish()
                }
            }
        }

        // When
        await store.send(.loadRequested)

        // Then
        await store.receive(\.currencyCodesResponse.success, [])
        await store.finish()
        #expect(requests.value == [.importLegacyStore, .compareStoresDaily])
    }

    // spectra-scenario: shadow-dual-write / The app stays open past midnight
    /// 驗證主內容出現之後才在回到前景時要求每日比對；之前由載入要求
    ///
    /// - Parameters:
    ///   - gate: 主內容能不能出現
    ///   - expected: 預期送出的工作
    @Test(
        arguments: [
            (.preparing, []),
            (.ready, [.compareStoresDaily]),
        ] as [(RootLaunchFeature.Gate, [MigrationRequest])]
    )
    func dailyComparisonRequested_依主內容是否出現_決定要不要比對(
        gate: RootLaunchFeature.Gate,
        expected: [MigrationRequest]
    ) async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        var initial = makeIsolatedLaunchState()
        initial.gate = gate
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.migrationService.send = { request in
                requests.withValue {
                    $0.append(request)
                }
            }
        }

        // When
        await store.send(.dailyComparisonRequested)

        // Then
        await store.finish()
        #expect(requests.value == expected)
    }

    /// 驗證啟動載入時以七天期限刷新幣別，接著讀取快取並回報結果，刷新在讀取之前進行
    @Test
    func loadRequested_啟動載入_以七天期限刷新後讀取快取() async {
        // Given
        let refreshTTLs = LockIsolated<[TimeInterval]>([])
        let calls = LockIsolated<[String]>([])
        let initial = makeIsolatedLaunchState()
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.currencyMetadataService.refreshIfStale = { ttl in
                refreshTTLs.withValue {
                    $0.append(ttl)
                }
                calls.withValue {
                    $0.append("refresh")
                }
                return false
            }
            $0.currencyMetadataService.fetchCodes = {
                calls.withValue {
                    $0.append("fetch")
                }
                return []
            }
            $0.migrationService.send = { _ in }
            $0.significantTimeChangeService.changes = {
                AsyncStream {
                    $0.finish()
                }
            }
        }

        // When
        await store.send(.loadRequested)

        // Then
        await store.receive(\.currencyCodesResponse.success, [])
        await store.finish()
        #expect(refreshTTLs.value == [604_800])
        #expect(calls.value == ["refresh", "fetch"])
    }

    /// 驗證收到系統的重大時間變更時，送出時間變更通知，之後才回報幣別讀取結果
    @Test
    func loadRequested_收到重大時間變更_送出時間變更委派() async {
        // Given
        let timeChanges = AsyncStream<Void>.makeStream()
        let currencyRelease = AsyncStream<Void>.makeStream()
        let initial = makeIsolatedLaunchState()
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.currencyMetadataService.refreshIfStale = { _ in
                var iterator = currencyRelease.stream.makeAsyncIterator()
                _ = await iterator.next()
                return false
            }
            $0.currencyMetadataService.fetchCodes = {
                []
            }
            $0.migrationService.send = { _ in }
            $0.significantTimeChangeService.changes = {
                timeChanges.stream
            }
        }

        // When
        await store.send(.loadRequested)

        // Then
        timeChanges.continuation.yield(())
        timeChanges.continuation.finish()
        await store.receive(\.delegate.significantTimeChanged)
        currencyRelease.continuation.finish()
        await store.receive(\.currencyCodesResponse.success, [])
        await store.finish()
    }

    /// 驗證連續請求載入時取代前一次時間監聽，系統廣播一次變更只送出一次委派
    @Test(.dependencies(TestEnvironment.fixDateEnvironment), .timeLimit(.minutes(1)))
    func loadRequested_連續送出兩次_只保留最後一次時間監聽() async {
        // Given
        let subscriptions = LockIsolated<[AsyncStream<Void>.Continuation]>([])
        let hasTerminated = LockIsolated<[Bool]>([])
        let subscriptionStarted = AsyncStream<Int>.makeStream()
        var subscriptionIterator = subscriptionStarted.stream.makeAsyncIterator()
        let initial = makeIsolatedLaunchState()
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.currencyMetadataService.refreshIfStale = { _ in
                false
            }
            $0.currencyMetadataService.fetchCodes = {
                []
            }
            $0.migrationService.send = { _ in }
            $0.significantTimeChangeService.changes = {
                let timeChanges = AsyncStream<Void>.makeStream()
                let subscriptionIndex = subscriptions.withValue {
                    let index = $0.count
                    $0.append(timeChanges.continuation)
                    return index
                }
                hasTerminated.withValue {
                    $0.append(false)
                }
                timeChanges.continuation.onTermination = { _ in
                    hasTerminated.withValue {
                        $0[subscriptionIndex] = true
                    }
                }
                subscriptionStarted.continuation.yield(subscriptionIndex)
                return timeChanges.stream
            }
        }
        await store.send(.loadRequested)
        await store.receive(\.currencyCodesResponse.success, [])
        let firstSubscription = await subscriptionIterator.next()
        #expect(firstSubscription == 0)

        // When
        await store.send(.loadRequested)

        // Then
        await store.receive(\.currencyCodesResponse.success, [])
        let secondSubscription = await subscriptionIterator.next()
        #expect(secondSubscription == 1)
        #expect(subscriptions.value.count == 2)
        #expect(hasTerminated.value == [true, false])
        for continuation in subscriptions.value {
            continuation.yield(())
        }
        await store.receive(\.delegate.significantTimeChanged)
        for continuation in subscriptions.value {
            continuation.finish()
        }
        subscriptionStarted.continuation.finish()
        await store.finish()
        #expect(hasTerminated.value == [true, true])
    }

    /// 驗證快取回傳非空清單時，共用幣別清單改為快取內容
    @Test
    func currencyCodesResponse_成功且非空_寫入共用幣別清單() async {
        // Given
        let initial = makeIsolatedLaunchState()
        initial.$currencyCodes.withLock {
            $0 = [.usd]
        }
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        }

        // When
        await store.send(
            .currencyCodesResponse(.success([.twd, .jpy, CurrencyCode(rawValue: "EUR")]))
        ) {
            $0.$currencyCodes.withLock {
                $0 = [.twd, .jpy, CurrencyCode(rawValue: "EUR")]
            }
        }

        // Then
        #expect(store.state.currencyCodes == [.twd, .jpy, CurrencyCode(rawValue: "EUR")])
    }

    /// 驗證快取回傳空清單時，保留原有的非空共用清單
    @Test
    func currencyCodesResponse_成功但為空_保留原共用清單() async {
        // Given
        let initial = makeIsolatedLaunchState()
        initial.$currencyCodes.withLock {
            $0 = [.usd]
        }
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        }

        // When
        await store.send(.currencyCodesResponse(.success([])))

        // Then
        #expect(store.state.currencyCodes == [.usd])
    }

    /// 驗證快取讀取失敗時，保留原有的非空共用清單
    @Test
    func currencyCodesResponse_讀取失敗_保留原共用清單() async {
        // Given
        let initial = makeIsolatedLaunchState()
        initial.$currencyCodes.withLock {
            $0 = [.usd]
        }
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        }

        // When
        await store.send(.currencyCodesResponse(.failure(.api(.http(statusCode: 503)))))

        // Then
        #expect(store.state.currencyCodes == [.usd])
    }
}

// MARK: - Private Method

private extension RootLaunchFeatureTests {

    /// 建立使用獨立記憶體儲存的啟動狀態，避免改寫幣別清單影響同批次的其他測試
    ///
    /// - Returns: 幣別清單為空的啟動狀態
    func makeIsolatedLaunchState() -> RootLaunchFeature.State {
        withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            RootLaunchFeature.State()
        }
    }
}
