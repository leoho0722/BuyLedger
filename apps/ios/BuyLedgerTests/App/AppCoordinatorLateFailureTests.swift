//
//  AppCoordinatorLateFailureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `AppCoordinator` 何時顯示寫入失敗通知的單元測試
///
/// - Note: `RootView` 在 `lateFailureCondition` 改變時呼叫 `updateLateFailureNotice()`，測試在每次改變後自己呼叫
@MainActor
@Suite(.timeLimit(.hangLimit))
struct AppCoordinatorLateFailureTests {

    // spectra-scenario: shared-presentation-store / Leaving a form while the save is running
    /// 驗證沒有其他呈現時等 1 秒才顯示，關閉時送回看過的次數，之後不再顯示
    @Test("沒有其他呈現時等 1 秒顯示，關閉後不再顯示")
    func updateLateFailureNotice_沒有其他呈現_顯示一次() async {
        // Given
        let environment = AppCoordinatorTestEnvironment(session: makeSession(failureCount: 1))
        let coordinator = openActiveWindow(of: environment)

        // When
        coordinator.updateLateFailureNotice()
        await environment.clock.waitForSleeper()
        environment.clock.advance(by: .milliseconds(999))
        let countBeforeDue = coordinator.shownLateFailureCount
        environment.clock.advance(by: .milliseconds(1))
        await coordinator.pendingLateFailureNotice?.value
        let shownCount = coordinator.shownLateFailureCount
        coordinator.dismissLateFailureNotice()
        await environment.updateSession { $0.showsLateFailureNotice = false }
        coordinator.updateLateFailureNotice()

        // Then
        #expect(countBeforeDue == nil)
        #expect(shownCount == 1)
        #expect(coordinator.shownLateFailureCount == nil)
        #expect(coordinator.pendingLateFailureNotice == nil)
        #expect(
            environment.sessionStore.intents == [
                .scenePhaseChanged(.inactive),
                .lateFailureNoticeDismissed(shownCount: 1),
            ]
        )
    }

    // spectra-scenario: shared-presentation-store / Two late failures while a sheet is open
    /// 驗證表單開著與關閉動畫期間都不顯示，動畫結束後兩次失敗只通知一次
    @Test("表單開著時兩次失敗，關閉後只通知一次")
    func updateLateFailureNotice_表單開著時兩次失敗_關閉後通知一次() async throws {
        // Given
        let environment = AppCoordinatorTestEnvironment()
        let coordinator = openActiveWindow(of: environment)
        coordinator.navigate(to: .campaignForm(campaignID: nil))
        let form = try #require(environment.stores.campaignEditForm.stores.first).handle
        for failureCount in 1...2 {
            await environment.updateSession {
                $0.lateFailureCount = Int64(failureCount)
                $0.showsLateFailureNotice = true
            }
            coordinator.updateLateFailureNotice()
        }
        let isWaitingWhilePresented = coordinator.pendingLateFailureNotice != nil

        // When
        coordinator.campaigns.receive(.form(.closeRequested, from: form.id))
        coordinator.updateLateFailureNotice()
        let isWaitingWhileClosing = coordinator.pendingLateFailureNotice != nil
        coordinator.campaigns.sheetDidDismiss()
        coordinator.updateLateFailureNotice()
        await finishWaiting(coordinator, clock: environment.clock)

        // Then
        #expect(!isWaitingWhilePresented)
        #expect(!isWaitingWhileClosing)
        #expect(coordinator.shownLateFailureCount == 2)
    }

    /// 驗證表單的關閉動畫途中切換分頁時，不會等不到動畫結束而一直不通知
    @Test("表單關閉動畫途中切換分頁時仍會通知")
    func updateLateFailureNotice_訂單表單關閉途中切換分頁_仍會顯示() async throws {
        // Given
        let environment = AppCoordinatorTestEnvironment(session: makeSession(failureCount: 1))
        let coordinator = openActiveWindow(of: environment)
        let newOrder = SharedPresentation.orderedit.OrderEditSeed.New(campaignName: nil)
        coordinator.navigate(to: .orderForm(OrderFormSeed(newOrder)))
        let form = try #require(environment.stores.orderEdit.stores.first).handle
        coordinator.orders.receive(.edit(.closeRequested, from: form.id))
        coordinator.updateLateFailureNotice()
        let isWaitingWhileClosing = coordinator.pendingLateFailureNotice != nil

        // When
        coordinator.select(.insights)
        coordinator.updateLateFailureNotice()
        await finishWaiting(coordinator, clock: environment.clock)

        // Then
        #expect(!isWaitingWhileClosing)
        #expect(coordinator.shownLateFailureCount == 1)
    }

    /// 驗證開團表單的關閉動畫途中切換分頁時也會通知
    @Test("開團表單關閉動畫途中切換分頁時仍會通知")
    func updateLateFailureNotice_開團表單關閉途中切換分頁_仍會顯示() async throws {
        // Given
        let environment = AppCoordinatorTestEnvironment(session: makeSession(failureCount: 1))
        let coordinator = openActiveWindow(of: environment)
        coordinator.navigate(to: .campaignForm(campaignID: nil))
        let form = try #require(environment.stores.campaignEditForm.stores.first).handle
        coordinator.campaigns.receive(.form(.closeRequested, from: form.id))
        coordinator.updateLateFailureNotice()
        let isWaitingWhileClosing = coordinator.pendingLateFailureNotice != nil

        // When
        coordinator.select(.insights)
        coordinator.updateLateFailureNotice()
        await finishWaiting(coordinator, clock: environment.clock)

        // Then
        #expect(!isWaitingWhileClosing)
        #expect(coordinator.shownLateFailureCount == 1)
    }

    /// 驗證等待期間又開啟畫面時停止等待，那個畫面關閉後才重新等待並顯示
    @Test("等待期間又開啟畫面時，關閉後才顯示")
    func updateLateFailureNotice_等待期間又開啟畫面_關閉後才顯示() async throws {
        // Given
        let environment = AppCoordinatorTestEnvironment(session: makeSession(failureCount: 1))
        let coordinator = openActiveWindow(of: environment)
        coordinator.updateLateFailureNotice()
        await environment.clock.waitForSleeper()
        let interrupted = coordinator.pendingLateFailureNotice

        // When
        coordinator.navigate(to: .campaignForm(campaignID: nil))
        coordinator.updateLateFailureNotice()
        environment.clock.advance(by: .seconds(5))
        await interrupted?.value
        let countWhilePresented = coordinator.shownLateFailureCount
        let form = try #require(environment.stores.campaignEditForm.stores.first).handle
        coordinator.campaigns.receive(.form(.closeRequested, from: form.id))
        coordinator.campaigns.sheetDidDismiss()
        coordinator.updateLateFailureNotice()
        await finishWaiting(coordinator, clock: environment.clock)

        // Then
        #expect(countWhilePresented == nil)
        #expect(coordinator.shownLateFailureCount == 1)
    }

    /// 驗證等待到期時再檢查一次，畫面更新通知還沒送達也不會蓋過剛開啟的畫面
    @Test("等待到期時再檢查一次，有畫面呈現就不顯示")
    func updateLateFailureNotice_到期時有畫面呈現_不顯示() async {
        // Given
        let environment = AppCoordinatorTestEnvironment(session: makeSession(failureCount: 1))
        let coordinator = openActiveWindow(of: environment)
        coordinator.updateLateFailureNotice()

        // When
        coordinator.navigate(to: .campaignForm(campaignID: nil))
        await finishWaiting(coordinator, clock: environment.clock)

        // Then
        #expect(coordinator.shownLateFailureCount == nil)
    }

    /// 驗證顯示期間又有寫入失敗時，關閉後再通知一次
    @Test("顯示期間又有寫入失敗時，關閉後再通知一次")
    func dismissLateFailureNotice_顯示期間又失敗_再通知一次() async {
        // Given
        let environment = AppCoordinatorTestEnvironment(session: makeSession(failureCount: 1))
        let coordinator = openActiveWindow(of: environment)
        coordinator.updateLateFailureNotice()
        await finishWaiting(coordinator, clock: environment.clock)
        await environment.updateSession { $0.lateFailureCount = 2 }
        coordinator.updateLateFailureNotice()
        let countWhileShown = coordinator.shownLateFailureCount

        // When
        coordinator.dismissLateFailureNotice()
        await finishWaiting(coordinator, clock: environment.clock)

        // Then
        #expect(countWhileShown == 1)
        #expect(coordinator.shownLateFailureCount == 2)
        #expect(environment.sessionStore.intents.last == .lateFailureNoticeDismissed(shownCount: 1))
    }

    /// 驗證共用 Store 收回通知時收起，例如進入背景而鎖定
    @Test("鎖定而收回通知時收起，解鎖後再顯示")
    func updateLateFailureNotice_鎖定後解鎖_收起再顯示() async {
        // Given
        let environment = AppCoordinatorTestEnvironment(session: makeSession(failureCount: 1))
        let coordinator = openActiveWindow(of: environment)
        coordinator.updateLateFailureNotice()
        await finishWaiting(coordinator, clock: environment.clock)

        // When
        await environment.updateSession {
            $0.showsLockScreen = true
            $0.showsLateFailureNotice = false
        }
        coordinator.updateLateFailureNotice()
        let countWhileLocked = coordinator.shownLateFailureCount
        await environment.updateSession {
            $0.showsLockScreen = false
            $0.showsLateFailureNotice = true
        }
        coordinator.updateLateFailureNotice()
        await finishWaiting(coordinator, clock: environment.clock)

        // Then
        #expect(countWhileLocked == nil)
        #expect(coordinator.shownLateFailureCount == 1)
    }

    /// 驗證兩個視窗都在前景時只由正在使用的視窗通知，它進入背景後由另一個接手
    @Test("兩個視窗時只由正在使用的視窗通知")
    func updateLateFailureNotice_兩個視窗_只由使用中的視窗通知() async {
        // Given
        let environment = AppCoordinatorTestEnvironment(session: makeSession(failureCount: 1))
        let first = openActiveWindow(of: environment)
        let second = openActiveWindow(of: environment)

        // When
        first.updateLateFailureNotice()
        let isFirstWaiting = first.pendingLateFailureNotice != nil
        second.updateLateFailureNotice()
        let isSecondWaiting = second.pendingLateFailureNotice != nil
        second.windowPhaseChanged(to: .background)
        second.updateLateFailureNotice()
        await environment.clock.waitForSleeper()
        first.updateLateFailureNotice()
        await finishWaiting(first, clock: environment.clock)

        // Then
        #expect(!isFirstWaiting)
        #expect(isSecondWaiting)
        #expect(first.shownLateFailureCount == 1)
        #expect(second.shownLateFailureCount == nil)
    }
}

// MARK: - Private Method

private extension AppCoordinatorLateFailureTests {

    /// 主內容可以出現，而且有還沒告知的寫入失敗
    ///
    /// - Parameter failureCount: 失敗的總次數
    /// - Returns: 啟動階段、鎖定與寫入失敗的內容
    func makeSession(failureCount: Int64) -> AppSessionViewState {
        var session = AppSessionViewState.sample
        session.lateFailureCount = failureCount
        session.showsLateFailureNotice = true
        return session
    }

    /// 開一個視窗並讓它成為正在使用的視窗
    ///
    /// - Parameter environment: 共用物件的替身
    /// - Returns: 這個視窗的 Coordinator
    func openActiveWindow(of environment: AppCoordinatorTestEnvironment) -> AppCoordinator {
        let coordinator = environment.openWindow()
        coordinator.windowPhaseChanged(to: .active)
        return coordinator
    }

    /// 等目前的等待開始、推進 1 秒，再等它做完
    ///
    /// - Parameters:
    ///   - coordinator: 正在等待的 Coordinator
    ///   - clock: 等待使用的時鐘
    func finishWaiting(_ coordinator: AppCoordinator, clock: ManualClock) async {
        await clock.waitForSleeper()
        clock.advance(by: .seconds(1))
        await coordinator.pendingLateFailureNotice?.value
    }
}
