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

/// `LaunchBlockFeature` 的單元測試：哪些動作要先確認，以及交給上層的內容
@MainActor
struct LaunchBlockFeatureTests {

    /// 驗證重試不必確認，直接連同畫面顯示的原因交給上層
    @Test
    func resolutionTapped_重試_直接交給上層() async {
        // Given
        let reason = LaunchBlockReason.sharedUnavailable(.fileMissing)
        let store = makeStore(reason: reason)

        // When
        await store.send(.view(.resolutionTapped(.retry)))

        // Then
        await store.receive { action in
            action[case: \.delegate.resolutionRequested].map { $0 == (.retry, reason) } == true
        }
    }

    // spectra-scenario: shadow-dual-write / The shared database file is missing
    /// 驗證以舊資料繼續要先確認，取消時不做任何事，確認後才交給上層
    @Test
    func resolutionTapped_以舊資料繼續_確認後才交給上層() async {
        // Given
        let reason = LaunchBlockReason.sharedUnavailable(.fileMissing)
        let store = makeStore(reason: reason)
        let confirmation = AlertState<LaunchBlockFeature.Destination.Alert> {
            TextState(LocalizedStringResource("launch.block.button.continueWithLegacyData"))
        } actions: {
            ButtonState(role: .destructive, action: .confirm(.continueWithLegacyStore)) {
                TextState("launch.block.button.confirmContinue")
            }
            ButtonState(role: .cancel) {
                TextState("common.action.cancel")
            }
        } message: {
            TextState(LocalizedStringResource("launch.block.message.confirmLegacyData"))
        }

        // When
        await store.send(.view(.resolutionTapped(.continueWithLegacyStore))) {
            $0.destination = .alert(confirmation)
        }
        await store.send(.destination(.dismiss)) {
            $0.destination = nil
        }
        await store.send(.view(.resolutionTapped(.continueWithLegacyStore))) {
            $0.destination = .alert(confirmation)
        }
        await store.send(
            .destination(.presented(.alert(.confirm(.continueWithLegacyStore))))
        ) {
            $0.destination = nil
        }

        // Then
        await store.receive { action in
            action[case: \.delegate.resolutionRequested].map {
                $0 == (.continueWithLegacyStore, reason)
            } == true
        }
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
