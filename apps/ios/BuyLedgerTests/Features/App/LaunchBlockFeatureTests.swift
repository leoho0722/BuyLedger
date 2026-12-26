//
//  LaunchBlockFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `LaunchBlockFeature` 的單元測試：哪些動作要先確認、交給上層的內容，以及資料遷移狀態頁的開關
@MainActor
struct LaunchBlockFeatureTests {

    // spectra-scenario: shadow-dual-write / The user restores the orders
    /// 驗證重試與還原不必確認，直接連同畫面顯示的原因交給上層
    ///
    /// - Parameters:
    ///   - resolution: 使用者選擇的動作
    ///   - reason: 畫面顯示的原因
    @Test(
        arguments: [
            (.retry, .sharedUnavailable(.fileMissing)),
            (.restoreFromSharedStore, .legacyStoreEmpty(canRestore: true)),
        ] as [(LaunchResolution, LaunchBlockReason)]
    )
    func resolutionTapped_重試或還原_直接交給上層(
        resolution: LaunchResolution,
        reason: LaunchBlockReason
    ) async {
        // Given
        let store = makeStore(reason: reason)

        // When
        await store.send(.view(.resolutionTapped(resolution)))

        // Then
        await store.receive { action in
            action[case: \.delegate.resolutionRequested].map { $0 == (resolution, reason) } == true
        }
    }

    // spectra-scenario: shadow-dual-write / The shared database file is missing
    // spectra-scenario: shadow-dual-write / The user continues empty
    // spectra-scenario: primary-store-switch / Rebuilding from SwiftData after confirmation
    /// 驗證可能看不到部分資料的動作要先確認，取消時不做任何事，確認後才交給上層
    ///
    /// - Parameter example: 要確認的動作與確認的文字
    @Test(arguments: ConfirmationExample.allCases)
    func resolutionTapped_可能看不到部分資料_確認後才交給上層(
        example: ConfirmationExample
    ) async {
        // Given
        let resolution = example.resolution
        let store = makeStore(reason: example.reason)

        // When
        await store.send(.view(.resolutionTapped(resolution))) {
            $0.destination = .alert(example.alert)
        }
        await store.send(.destination(.dismiss)) {
            $0.destination = nil
        }
        await store.send(.view(.resolutionTapped(resolution))) {
            $0.destination = .alert(example.alert)
        }
        await store.send(.destination(.presented(.alert(.confirm(resolution))))) {
            $0.destination = nil
        }

        // Then
        await store.receive { action in
            action[case: \.delegate.resolutionRequested].map {
                $0 == (resolution, example.reason)
            } == true
        }
    }

    /// 驗證復原 SwiftData 不在這裡確認，只有它打不開時才可以選
    ///
    /// - Parameter isLegacyStoreAvailable: SwiftData 的資料庫是否正常開啟
    @Test(arguments: [true, false])
    func resolutionTapped_復原SwiftData_只有打不開時才交給上層(
        isLegacyStoreAvailable: Bool
    ) async {
        // Given
        let reason = LaunchBlockReason.sharedUnavailable(.damaged)
        let store = TestStore(
            initialState: LaunchBlockFeature.State(
                block: LaunchBlock(
                    reason: reason,
                    isLegacyStoreAvailable: isLegacyStoreAvailable
                )
            )
        ) {
            LaunchBlockFeature()
        }

        // When
        await store.send(.view(.resolutionTapped(.recoverLegacyStore)))

        // Then
        if !isLegacyStoreAvailable {
            await store.receive(\.delegate.resolutionRequested)
        }
        await store.finish()
        #expect(store.state.destination == nil)
    }

    /// 驗證再次選擇動作時，清除上一次沒有通過驗證的說明
    @Test
    func resolutionTapped_上次沒有通過驗證_清除說明() async {
        // Given
        var state = LaunchBlockFeature.State(
            block: LaunchBlock(reason: .sharedUnavailable(.fileMissing))
        )
        state.hasFailedUnlock = true
        let store = TestStore(initialState: state) {
            LaunchBlockFeature()
        }

        // When
        await store.send(.view(.resolutionTapped(.retry))) {
            $0.hasFailedUnlock = false
        }

        // Then
        await store.receive(\.delegate.resolutionRequested)
    }

    /// 驗證畫面沒有列出的動作不會執行
    @Test
    func resolutionTapped_這個原因沒有的動作_不執行() async {
        // Given
        let store = makeStore(reason: .insufficientSpace(requiredByteCount: 1_000))

        // When
        await store.send(.view(.resolutionTapped(.continueWithLegacyStore)))

        // Then
        #expect(store.state.destination == nil)
    }

    /// 驗證沒有切換時要查看狀態頁，先交給上層解鎖，不直接打開
    @Test("查看資料遷移狀態頁之前先交給上層解鎖")
    func migrationStatusButtonTapped_沒有切換_先交給上層解鎖() async {
        // Given
        var state = LaunchBlockFeature.State(
            block: LaunchBlock(reason: .switchAborted(.switchAborted))
        )
        state.hasFailedUnlock = true
        let store = TestStore(initialState: state) {
            LaunchBlockFeature()
        }

        // When
        await store.send(.view(.migrationStatusButtonTapped)) {
            $0.hasFailedUnlock = false
        }

        // Then
        await store.receive(\.delegate.migrationStatusUnlockRequested)
        #expect(store.state.destination == nil)
    }

    /// 驗證解鎖之後打開的狀態頁帶著阻擋的原因，關閉或 App 進入背景時收起
    ///
    /// - Parameter isSentToBackground: 是否因為 App 進入背景而收起
    @Test("解鎖後打開的狀態頁在關閉或進背景時收起", arguments: [true, false])
    func migrationStatusUnlocked_打開狀態頁_關閉或進背景時收起(isSentToBackground: Bool) async {
        // Given
        let reason = LaunchBlockReason.switchAborted(.insufficientSpace)
        let store = makeStore(reason: reason)

        // When
        await store.send(.migrationStatusUnlocked) {
            $0.destination = .migrationStatus(
                MigrationStatusFeature.State(
                    mode: .needsAttention(.insufficientSpace),
                    blockReason: reason
                )
            )
        }

        // Then
        await store.send(
            .view(isSentToBackground ? .sceneEnteredBackground : .migrationStatusCloseButtonTapped)
        ) {
            $0.destination = nil
        }
    }

    /// 驗證 App 進入背景不會收起執行動作之前的確認視窗
    @Test("進背景不收起確認視窗")
    func sceneEnteredBackground_確認視窗_保留() async {
        // Given
        let example = ConfirmationExample.continueWithDeviceData
        let store = makeStore(reason: example.reason)
        await store.send(.view(.resolutionTapped(example.resolution))) {
            $0.destination = .alert(example.alert)
        }

        // When
        await store.send(.view(.sceneEnteredBackground))

        // Then
        #expect(store.state.destination == .alert(example.alert))
    }

    /// 驗證其他原因沒有狀態頁，按鈕與解鎖之後的事件都不做事
    ///
    /// - Parameter reason: 阻擋的原因
    @Test(
        "其他阻擋原因不打開狀態頁",
        arguments: [
            .sharedUnavailable(.fileMissing),
            .stateFileUnavailable,
            .insufficientSpace(requiredByteCount: 1_000),
        ] as [LaunchBlockReason]
    )
    func migrationStatus_其他阻擋原因_不打開(reason: LaunchBlockReason) async {
        // Given
        let store = makeStore(reason: reason)

        // When
        await store.send(.view(.migrationStatusButtonTapped))
        await store.send(.migrationStatusUnlocked)

        // Then
        await store.finish()
        #expect(store.state.destination == nil)
    }
}

// MARK: - Nested Types

extension LaunchBlockFeatureTests {

    /// 執行之前要先確認的動作
    enum ConfirmationExample: CaseIterable, Sendable {

        /// 以這台裝置上的舊資料繼續
        case continueWithLegacyStore

        /// 分不出哪一份資料是最新的，以這台裝置上的資料繼續
        case continueWithDeviceData

        /// 維持沒有訂單並清空共用資料庫
        case continueEmpty

        /// 使用者選擇的動作
        var resolution: LaunchResolution {
            switch self {
            case .continueWithLegacyStore, .continueWithDeviceData:
                .continueWithLegacyStore

            case .continueEmpty:
                .continueEmpty
            }
        }

        /// 畫面顯示的原因
        var reason: LaunchBlockReason {
            switch self {
            case .continueWithLegacyStore:
                .sharedUnavailable(.fileMissing)

            case .continueWithDeviceData:
                .stateFileUnavailable

            case .continueEmpty:
                .legacyStoreEmpty(canRestore: true)
            }
        }

        /// 預期顯示的確認內容
        var alert: AlertState<LaunchBlockFeature.Destination.Alert> {
            switch self {
            case .continueWithLegacyStore:
                makeAlert(
                    title: "launch.block.button.continueWithLegacyData",
                    button: "launch.block.button.confirmContinue",
                    message: "launch.block.message.confirmLegacyData"
                )

            case .continueWithDeviceData:
                makeAlert(
                    title: "launch.block.button.continueWithDeviceData",
                    button: "launch.block.button.confirmContinue",
                    message: "launch.block.message.confirmDeviceData"
                )

            case .continueEmpty:
                makeAlert(
                    title: "launch.block.button.continueEmpty",
                    button: "launch.block.button.eraseAndContinue",
                    message: "launch.block.message.confirmEmpty"
                )
            }
        }

        /// 組出確認的 alert
        ///
        /// - Parameters:
        ///   - title: 標題
        ///   - button: 確認按鈕的名稱
        ///   - message: 說明
        /// - Returns: 帶著確認與取消按鈕的 alert
        func makeAlert(
            title: LocalizedStringResource,
            button: LocalizedStringResource,
            message: LocalizedStringResource
        ) -> AlertState<LaunchBlockFeature.Destination.Alert> {
            AlertState {
                TextState(title)
            } actions: {
                ButtonState(role: .destructive, action: .confirm(resolution)) {
                    TextState(button)
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState(message)
            }
        }
    }
}

// MARK: - Private Method

private extension LaunchBlockFeatureTests {

    /// 建立阻擋畫面的 `TestStore`
    ///
    /// - Parameter reason: 阻擋的原因
    /// - Returns: 新的 `TestStore`
    func makeStore(reason: LaunchBlockReason) -> TestStoreOf<LaunchBlockFeature> {
        TestStore(
            initialState: LaunchBlockFeature.State(block: LaunchBlock(reason: reason))
        ) {
            LaunchBlockFeature()
        }
    }
}
