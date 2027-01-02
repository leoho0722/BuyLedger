//
//  RootNavigationTabRestorationUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

import XCTest

/// App 重新啟動後停在哪個根分頁的 UI 測試
@MainActor
final class RootNavigationTabRestorationUITests: BLUITestCase {

    // spectra-scenario: interface-consistency / Relaunch returns to the overview tab
    /// 驗證停在分析分頁時退到背景、結束 App 再重新啟動，回到總覽分頁
    ///
    /// - Throws: 分頁無法切換、App 未進入背景或無法啟動時丟出測試錯誤
    /// - Note: 用本機資料庫且第二次啟動不重置，上次啟動寫下的設定與畫面狀態才會留到下一次
    func testTabSelected_停在分析分頁後重新啟動_回到總覽分頁() throws {
        // Given
        var options = LaunchOptions()
        options.persistenceMode = .persistent
        options.shouldResetPersistentStore = true
        let app = try launch(options)
        try RootNavigationScreen(app: app).goToInsights()
        // 先退到背景，讓系統有機會保存畫面狀態
        XCUIDevice.shared.press(.home)
        let didEnterBackground = Polling().wait(timeout: 5) {
            app.state == .runningBackground || app.state == .runningBackgroundSuspended
        }
        try requireCondition(didEnterBackground, in: app, "按下 Home 後 App 未進入背景")
        app.terminate()
        var relaunchOptions = options
        relaunchOptions.shouldResetPersistentStore = false

        // When
        let relaunchedApp = try launch(relaunchOptions)

        // Then
        let navigator = AppNavigator(app: relaunchedApp)
        let isOverviewSelected = Polling().wait(timeout: 10) {
            navigator.isTabSelected(.dashboard)
        }
        XCTAssertTrue(isOverviewSelected, "重新啟動後應停在總覽分頁")
    }
}
