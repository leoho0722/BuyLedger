//
//  RootFeatureLaunchBlockTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 顯示阻擋畫面的時機、復原 SwiftData 的入口，以及以舊資料繼續之前要求解鎖的單元測試
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct RootFeatureLaunchBlockTests {

    /// 驗證狀態檔由較新版本寫入時，從第一個畫面就只顯示要求較新版本的阻擋畫面
    @Test
    func init_狀態檔較新_只呈現需要較新版本() {
        // Given
        let block = LaunchBlock(reason: .newerState)

        // When
        let state = RootFeature.State(launchGate: .blocked(block))

        // Then
        #expect(state.persistenceFailure == nil)
        #expect(state.launch.block?.block == block)
    }

    /// 驗證準備之後才知道要先復原 SwiftData 時，改為顯示持久層失敗的畫面
    @Test
    func gateChanged_準備之後才知道要復原SwiftData_呈現持久層失敗畫面() async {
        // Given
        let store = TestStore(
            initialState: RootFeatureTestSupport.makeIsolatedRootState {
                RootFeature.State(launchGate: .checking)
            }
        ) {
            RootFeature()
        }

        // When
        await store.send(.launch(.gateChanged(.legacyStoreUnavailable))) {
            $0.launch.updateGate(to: .legacyStoreUnavailable)
            $0.persistenceFailure = PersistenceFailureFeature.State()
        }

        // Then
        await store.finish()
    }

    // spectra-scenario: primary-store-switch / Neither store can be opened
    /// 驗證兩個資料庫都打不開時，選擇復原就顯示既有的復原確認，取消之後回到原本的阻擋畫面
    @Test
    func recoverLegacyStore_選擇復原後取消_回到阻擋畫面() async {
        // Given
        let block = LaunchBlock(
            reason: .sharedUnavailable(.damaged),
            isLegacyStoreAvailable: false
        )
        let store = TestStore(
            initialState: RootFeatureTestSupport.makeIsolatedRootState {
                RootFeature.State(launchGate: .blocked(block))
            }
        ) {
            RootFeature()
        }

        // When
        await store.send(
            .launch(.block(.presented(.view(.resolutionTapped(.recoverLegacyStore)))))
        )
        await store.receive(\.launch.block.presented.delegate.resolutionRequested)
        await store.receive(\.launch.delegate.legacyStoreRecoveryRequested) {
            $0.persistenceFailure = PersistenceFailureFeature.State(
                destination: .recoveryConfirmation()
            )
        }
        await store.send(.persistenceFailure(.presented(.destination(.dismiss)))) {
            $0.persistenceFailure?.destination = nil
        }

        // Then
        await store.receive(\.persistenceFailure.presented.delegate.recoveryCancelled) {
            $0.persistenceFailure = nil
        }
        #expect(store.state.launch.block?.block == block)
        await store.finish()
    }

    /// 驗證從阻擋畫面確認復原之後，搬移 SwiftData 的檔案並要求重新啟動
    @Test
    func recoverLegacyStore_確認復原_搬移檔案後要求重新啟動() async {
        // Given
        let quarantineCount = LockIsolated(0)
        let block = LaunchBlock(
            reason: .sharedUnavailable(.damaged),
            isLegacyStoreAvailable: false
        )
        let store = TestStore(
            initialState: RootFeatureTestSupport.makeIsolatedRootState {
                RootFeature.State(launchGate: .blocked(block))
            }
        ) {
            RootFeature()
        } withDependencies: {
            $0.persistenceRecoveryService.quarantineStore = {
                quarantineCount.withValue {
                    $0 += 1
                }
            }
        }
        await store.send(
            .launch(.block(.presented(.view(.resolutionTapped(.recoverLegacyStore)))))
        )
        await store.receive(\.launch.block.presented.delegate.resolutionRequested)
        await store.receive(\.launch.delegate.legacyStoreRecoveryRequested) {
            $0.persistenceFailure = PersistenceFailureFeature.State(
                destination: .recoveryConfirmation()
            )
        }

        // When
        await store.send(
            .persistenceFailure(.presented(.destination(.presented(.alert(.confirmRecovery)))))
        ) {
            $0.persistenceFailure?.destination = nil
        }

        // Then
        await store.receive(\.persistenceFailure.presented.recoveryResponse) {
            $0.persistenceFailure?.phase = .relaunchRequired
        }
        #expect(quarantineCount.value == 1)
        await store.finish()
    }

    /// 驗證主內容還不能出現時不載入資料
    ///
    /// - Parameter gate: 主內容能不能出現
    @Test(
        arguments: [
            .checking,
            .preparing,
            .blocked(LaunchBlock(reason: .stateFileUnavailable)),
        ] as [MigrationStatus.LaunchGate]
    )
    func task_主內容還不能出現_不載入資料(gate: MigrationStatus.LaunchGate) async {
        // Given
        let store = TestStore(
            initialState: RootFeatureTestSupport.makeIsolatedRootState {
                RootFeature.State(launchGate: gate)
            }
        ) {
            RootFeature()
        }

        // When
        await store.send(.view(.task))

        // Then
        await store.finish()
    }

    /// 驗證 SwiftData 要先復原時不載入資料
    @Test
    func task_SwiftData打不開_不載入資料() async {
        // Given
        let store = TestStore(
            initialState: RootFeatureTestSupport.makeIsolatedRootState {
                RootFeature.State(launchGate: .legacyStoreUnavailable)
            }
        ) {
            RootFeature()
        }

        // When
        await store.send(.view(.task))

        // Then
        await store.finish()
    }

    // spectra-scenario: app-lock / A blocking screen while protection is on
    /// 驗證已經解鎖時，以舊資料繼續不再要求驗證
    @Test
    func unlockRequired_已經解鎖_直接交給引擎() async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(isLocked: false, recording: requests) { .failure }

        // When
        await store.send(.launch(.delegate(.unlockRequired)))

        // Then
        await store.receive(\.launch.unlockFinished) {
            $0.launch.requestAwaitingUnlock = nil
        }
        await store.finish()
        #expect(requests.value.count == 1)
    }

    // spectra-scenario: app-lock / A blocking screen while protection is on
    /// 驗證 App 鎖定時，以舊資料繼續之前先要求驗證，沒有通過就不交給引擎，阻擋畫面仍在
    ///
    /// - Parameters:
    ///   - result: 驗證的結果
    ///   - requestCount: 預期交給引擎的工作數
    @Test(
        arguments: [
            (.success, 1),
            (.failure, 0),
            (.cancelled, 0),
        ] as [(BiometricAuthService.AuthenticationResult, Int)]
    )
    func unlockRequired_App鎖定_通過驗證才交給引擎(
        result: BiometricAuthService.AuthenticationResult,
        requestCount: Int
    ) async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(isLocked: true, recording: requests) { result }

        // When
        await store.send(.launch(.delegate(.unlockRequired)))

        // Then
        await store.receive(\.appLock.unlockRequested) {
            $0.appLock.isUnlocking = true
        }
        await store.receive(\.appLock.unlockResponse) {
            $0.appLock.isLocked = result != .success
            $0.appLock.unlockDidFail = result != .success
            $0.appLock.isUnlocking = false
        }
        await store.receive(\.launch.unlockFinished) {
            $0.launch.requestAwaitingUnlock = nil
            $0.launch.block?.hasFailedUnlock = result != .success
        }
        await store.finish()
        #expect(requests.value.count == requestCount)
        #expect(store.state.launch.block != nil)
    }

    /// 驗證 App 鎖定時，遷移狀態頁通過驗證才打開，沒有通過就留在阻擋畫面
    ///
    /// - Parameter result: 驗證的結果
    @Test(
        "App 鎖定時遷移狀態頁通過驗證才打開",
        arguments: [.success, .failure] as [BiometricAuthService.AuthenticationResult]
    )
    func migrationStatusButtonTapped_App鎖定_通過驗證才打開(
        result: BiometricAuthService.AuthenticationResult
    ) async {
        // Given
        let reason = LaunchBlockReason.switchAborted(.switchAborted)
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(
            reason: reason,
            isAwaitingUnlock: false,
            isLocked: true,
            recording: requests
        ) { result }

        // When
        await store.send(.launch(.block(.presented(.view(.migrationStatusButtonTapped)))))

        // Then
        await store.receive(\.launch.block.presented.delegate.migrationStatusUnlockRequested) {
            $0.launch.requestAwaitingUnlock = .refreshReport
        }
        await store.receive(\.launch.delegate.unlockRequired)
        await store.receive(\.appLock.unlockRequested) {
            $0.appLock.isUnlocking = true
        }
        await store.receive(\.appLock.unlockResponse) {
            $0.appLock.isLocked = result != .success
            $0.appLock.unlockDidFail = result != .success
            $0.appLock.isUnlocking = false
        }
        await store.receive(\.launch.unlockFinished) {
            $0.launch.requestAwaitingUnlock = nil
            $0.launch.block?.hasFailedUnlock = result != .success
        }
        if result == .success {
            await store.receive(\.launch.block.presented.migrationStatusUnlocked) {
                $0.launch.block?.destination = .migrationStatus(
                    MigrationStatusFeature.State(
                        mode: .needsAttention(.switchAborted),
                        blockReason: reason
                    )
                )
            }
        }
        await store.finish()
        #expect(requests.value.isEmpty)
    }

    /// 驗證已經在驗證時不再要求一次，沿用那一次的結果
    @Test
    func unlockRequired_已經在驗證_等那一次的結果() async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(
            isLocked: true,
            isUnlocking: true,
            recording: requests
        ) {
            Issue.record("不該再要求一次驗證")
            return .failure
        }
        await store.send(.launch(.delegate(.unlockRequired)))

        // When
        await store.send(.appLock(.unlockResponse(.success))) {
            $0.appLock.isLocked = false
            $0.appLock.isUnlocking = false
        }

        // Then
        await store.receive(\.launch.unlockFinished) {
            $0.launch.requestAwaitingUnlock = nil
        }
        await store.finish()
        #expect(requests.value.count == 1)
    }

    /// 驗證沒有通過驗證之後，回到 App 時自動驗證成功，畫面不再說明驗證沒有完成，也不會自己執行動作
    @Test
    func unlockResponse_沒有通過之後自動驗證成功_清除說明而不執行動作() async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(
            isLocked: true,
            isUnlocking: true,
            recording: requests
        ) { .failure }
        await store.send(.appLock(.unlockResponse(.failure))) {
            $0.appLock.unlockDidFail = true
            $0.appLock.isUnlocking = false
        }
        await store.receive(\.launch.unlockFinished) {
            $0.launch.requestAwaitingUnlock = nil
            $0.launch.block?.hasFailedUnlock = true
        }

        // When
        await store.send(.appLock(.unlockResponse(.success))) {
            $0.appLock.isLocked = false
            $0.appLock.unlockDidFail = false
        }

        // Then
        await store.receive(\.launch.unlockFinished) {
            $0.launch.block?.hasFailedUnlock = false
        }
        await store.finish()
        #expect(requests.value.isEmpty)
    }
}

// MARK: - Private Method

private extension RootFeatureLaunchBlockTests {

    /// 建立停在阻擋畫面的 `TestStore`，預設使用者已經決定以舊資料繼續、等待解鎖
    ///
    /// - Parameters:
    ///   - reason: 阻擋的原因
    ///   - isAwaitingUnlock: 是否已經有等待解鎖的動作
    ///   - isLocked: App 是否鎖定
    ///   - isUnlocking: 是否已經在等驗證結果
    ///   - requests: 記下交給遷移引擎的工作
    ///   - authenticate: 驗證的結果
    /// - Returns: 等待解鎖的 `TestStore`
    func makeBlockedStore(
        reason: LaunchBlockReason = .sharedUnavailable(.fileMissing),
        isAwaitingUnlock: Bool = true,
        isLocked: Bool,
        isUnlocking: Bool = false,
        recording requests: LockIsolated<[MigrationRequest]>,
        authenticate: @escaping @Sendable () -> BiometricAuthService.AuthenticationResult
    ) -> TestStoreOf<RootFeature> {
        var preferences = SettingsSnapshot.default
        preferences.isBiometricUnlockEnabled = true
        var initial = RootFeatureTestSupport.makeIsolatedRootState { [preferences] in
            RootFeature.State(
                launchGate: .blocked(LaunchBlock(reason: reason)),
                preferences: preferences
            )
        }
        initial.appLock.isLocked = isLocked
        initial.appLock.isUnlocking = isUnlocking
        if isAwaitingUnlock {
            initial.launch.requestAwaitingUnlock = .resolveBlock(
                .continueWithLegacyStore,
                reason: reason
            )
        }
        return TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.locale = Locale(identifier: "zh-Hant")
            $0.biometricAuthService.authenticate = { _ in authenticate() }
            $0.migrationService.send = { request in
                requests.withValue {
                    $0.append(request)
                }
            }
        }
    }
}
