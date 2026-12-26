//
//  RootFeatureLateWriteFailureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `RootFeature` 對畫面關閉後才失敗的寫入顯示通知的單元測試
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct RootFeatureLateWriteFailureTests {

    // spectra-scenario: shared-presentation-store / Leaving a form while the save is running
    /// 驗證沒有其他畫面呈現時，寫入失敗的次數增加後顯示通知，關閉後同一個次數不再顯示
    @Test("沒有呈現任何畫面時顯示通知，關閉後不重複顯示")
    func lateWriteFailures_沒有呈現任何畫面_顯示通知() async {
        // Given
        let clock = TestClock()
        let store = TestStore(initialState: RootFeatureTestSupport.makeIsolatedRootState()) {
            RootFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }

        // When
        await store.send(.launch(.delegate(.lateWriteFailuresChanged(count: 1)))) {
            $0.lateWriteFailureCount = 1
        }
        await clock.advance(by: .seconds(1))

        // Then
        await store.receive(\.lateWriteFailureAlertDue) {
            $0.reportedLateWriteFailureCount = 1
            $0.lateWriteFailureAlert = RootFeature.lateWriteFailureNotice()
        }
        await store.send(.lateWriteFailureAlert(.dismiss)) {
            $0.lateWriteFailureAlert = nil
        }
        await store.send(.launch(.delegate(.lateWriteFailuresChanged(count: 1))))
    }

    // spectra-scenario: shared-presentation-store / Two late failures while a sheet is open
    /// 驗證類別選擇器呈現中收到兩次失敗時不顯示，選擇器關閉後只顯示一個通知
    @Test("sheet 呈現中兩次失敗，關閉後只顯示一個通知")
    func lateWriteFailures_sheet呈現中兩次失敗_關閉後顯示一個通知() async {
        // Given
        let clock = TestClock()
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.orders.list.destination = .categoryPicker(
            OrderCategoryPickerFeatureTestSupport.makeState(for: initial.orders.list)
        )
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }
        await store.send(.launch(.delegate(.lateWriteFailuresChanged(count: 1)))) {
            $0.lateWriteFailureCount = 1
        }
        await store.send(.launch(.delegate(.lateWriteFailuresChanged(count: 2)))) {
            $0.lateWriteFailureCount = 2
        }
        await clock.advance(by: .seconds(5))

        // When
        await store.send(.orders(.list(.destination(.dismiss)))) {
            $0.orders.list.destination = nil
        }
        await clock.advance(by: .seconds(1))

        // Then
        await store.receive(\.lateWriteFailureAlertDue) {
            $0.reportedLateWriteFailureCount = 2
            $0.lateWriteFailureAlert = RootFeature.lateWriteFailureNotice()
        }
        await store.send(.lateWriteFailureAlert(.dismiss)) {
            $0.lateWriteFailureAlert = nil
        }
    }

    /// 驗證共用 Store 的畫面呈現 sheet 時不顯示，關閉後才顯示通知
    @Test("共用 Store 的畫面呈現中時，關閉後才顯示通知")
    func lateWriteFailures_共用Store的畫面呈現中_關閉後顯示通知() async {
        // Given
        let clock = TestClock()
        let store = TestStore(initialState: RootFeatureTestSupport.makeIsolatedRootState()) {
            RootFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }
        await store.send(.view(.sharedModalPresentationChanged(isPresenting: true))) {
            $0.isPresentingSharedModal = true
        }
        await store.send(.launch(.delegate(.lateWriteFailuresChanged(count: 1)))) {
            $0.lateWriteFailureCount = 1
        }
        await clock.advance(by: .seconds(5))

        // When
        await store.send(.view(.sharedModalPresentationChanged(isPresenting: false))) {
            $0.isPresentingSharedModal = false
        }
        await clock.advance(by: .seconds(1))

        // Then
        await store.receive(\.lateWriteFailureAlertDue) {
            $0.reportedLateWriteFailureCount = 1
            $0.lateWriteFailureAlert = RootFeature.lateWriteFailureNotice()
        }
        await store.send(.lateWriteFailureAlert(.dismiss)) {
            $0.lateWriteFailureAlert = nil
        }
    }

    /// 驗證等待關閉動畫期間又開啟畫面時，等那個畫面關閉後才顯示通知
    @Test("等待期間又開啟畫面時，關閉後才顯示通知")
    func lateWriteFailures_等待期間又開啟畫面_關閉後顯示通知() async {
        // Given
        let clock = TestClock()
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.orders.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        let picker = OrderCategoryPickerFeatureTestSupport.makeState(for: initial.orders.list)
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }
        await store.send(.launch(.delegate(.lateWriteFailuresChanged(count: 1)))) {
            $0.lateWriteFailureCount = 1
        }
        await store.send(.orders(.list(.view(.categoryPickerTapped)))) {
            $0.orders.list.destination = .categoryPicker(picker)
        }
        await clock.advance(by: .seconds(1))
        await store.receive(\.lateWriteFailureAlertDue)

        // When
        await store.send(.orders(.list(.destination(.dismiss)))) {
            $0.orders.list.destination = nil
        }
        await clock.advance(by: .seconds(1))

        // Then
        await store.receive(\.lateWriteFailureAlertDue) {
            $0.reportedLateWriteFailureCount = 1
            $0.lateWriteFailureAlert = RootFeature.lateWriteFailureNotice()
        }
        await store.send(.lateWriteFailureAlert(.dismiss)) {
            $0.lateWriteFailureAlert = nil
        }
    }
}
