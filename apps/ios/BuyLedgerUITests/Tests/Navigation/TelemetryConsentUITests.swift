//
//  TelemetryConsentUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/27.
//

import XCTest

/// 第一次開啟時詢問要不要收集紀錄的 UI 測試
@MainActor
final class TelemetryConsentUITests: BLUITestCase {

    // spectra-scenario: telemetry-transparency / The first launch asks before anything is collected
    // spectra-scenario: telemetry-transparency / Declining keeps every feature available
    // spectra-scenario: ui-test-launch-harness / A test that needs the page
    /// 驗證第一次開啟先看到同意頁，選了不同意就進入主內容，設定的開關是關的，重新啟動也不再詢問
    ///
    /// - Throws: 同意頁沒有出現、無法選擇或導覽失敗時丟出測試錯誤
    func testDecline_第一次開啟_進入主內容而且不再詢問() throws {
        // Given
        let app = try launch(makeOptions(shouldReset: true))
        let consentScreen = TelemetryConsentScreen(app: app)
        try requireCondition(consentScreen.waitUntilReady(), in: app, "第一次開啟沒有顯示同意頁")
        let visibleTabCount = AppNavigator(app: app).visibleRootTabCount(timeout: 0)

        // When
        try consentScreen.choose(isAllowed: false)
        let value = try SettingsScreen(app: app).open().telemetryValue()
        app.terminate()
        let relaunchedApp = try launch(makeOptions(shouldReset: false))
        let relaunchedSettings = try SettingsScreen(app: relaunchedApp).open()

        // Then
        XCTAssertEqual(visibleTabCount, 0, "選擇之前不應看得到主內容")
        XCTAssertEqual(value, "0", "不同意時設定的開關應是關的")
        XCTAssertEqual(relaunchedSettings.telemetryValue(), "0", "重新啟動後應維持不同意")
        XCTAssertFalse(TelemetryConsentScreen(app: relaunchedApp).isDisplayed, "選過之後不應再詢問")
    }

    // spectra-scenario: telemetry-transparency / Changing the choice in settings applies at once
    /// 驗證同意之後設定的開關是開的，在設定關閉後重新啟動仍是關的，也不再詢問
    ///
    /// - Throws: 同意頁沒有出現、無法選擇或切換開關時丟出測試錯誤
    func testAllow_之後在設定關閉_重新啟動仍是關閉() throws {
        // Given
        let app = try launch(makeOptions(shouldReset: true))
        let consentScreen = TelemetryConsentScreen(app: app)
        try requireCondition(consentScreen.waitUntilReady(), in: app, "第一次開啟沒有顯示同意頁")

        // When
        try consentScreen.choose(isAllowed: true)
        let settings = try SettingsScreen(app: app).open()
        let allowedValue = settings.telemetryValue()
        let turnedOffValue = try settings.toggleTelemetry()
        app.terminate()
        let relaunchedApp = try launch(makeOptions(shouldReset: false))
        let relaunchedSettings = try SettingsScreen(app: relaunchedApp).open()

        // Then
        XCTAssertEqual(allowedValue, "1", "同意後設定的開關應是開的")
        XCTAssertEqual(turnedOffValue, "0")
        XCTAssertEqual(relaunchedSettings.telemetryValue(), "0", "重新啟動後應維持關閉")
    }

    // spectra-scenario: ui-test-launch-harness / A test that needs a new installation
    /// 驗證第一次安裝經過正式的準備流程：先看到同意頁，選擇之後從空白帳本開始，設定沒有資料遷移的入口
    ///
    /// - Throws: 同意頁沒有出現、無法選擇或導覽失敗時丟出測試錯誤
    func testLaunch_第一次安裝_選擇之後從空白帳本開始而且沒有資料遷移入口() throws {
        // Given
        let app = try launch(
            LaunchOptions(showsTelemetryConsent: true, migration: .newInstallation)
        )
        let consentScreen = TelemetryConsentScreen(app: app)
        try requireCondition(consentScreen.waitUntilReady(), in: app, "第一次安裝沒有顯示同意頁")

        // When
        try consentScreen.choose(isAllowed: false)
        let isOrderListEmpty = try OrdersScreen(app: app).open().hasEmptyState()
        let settings = try SettingsScreen(app: app).open()
        try settings.scrollToBottom()
        let hasMigrationEntry = settings.hasDataMigrationEntry

        // Then
        XCTAssertTrue(isOrderListEmpty, "第一次安裝應從空白帳本開始")
        XCTAssertFalse(hasMigrationEntry, "沒有舊資料的裝置不應看到資料遷移的入口")
    }

    // spectra-scenario: telemetry-transparency / The policy is opened before answering
    // spectra-scenario: ui-test-launch-harness / A UI test launch without the argument opens the browser
    /// 驗證還沒選擇時可以用瀏覽器開啟隱私權政策，回到 App 後仍在詢問
    ///
    /// - Throws: 同意頁沒有出現或沒有開啟瀏覽器時丟出測試錯誤
    func testOpenPrivacyPolicyAndReturn_還沒選擇_開啟瀏覽器而且回來仍在詢問() throws {
        // Given
        let app = try launch(makeOptions(shouldReset: true))
        let consentScreen = TelemetryConsentScreen(app: app)
        try requireCondition(consentScreen.waitUntilReady(), in: app, "第一次開啟沒有顯示同意頁")

        // When
        try consentScreen.openPrivacyPolicyAndReturn()

        // Then
        XCTAssertTrue(consentScreen.waitUntilReady(), "開啟隱私權政策不應當成已經選擇")
    }

    // spectra-scenario: telemetry-transparency / The policy opens in the language of the app
    // spectra-scenario: ui-test-launch-harness / Reading the address of an opened web page
    /// 驗證同意頁的隱私權政策依 App 的語言開到中文或英文的段落，而且顯示網址時不開啟瀏覽器
    ///
    /// - Throws: 同意頁沒有出現或沒有開啟網址時丟出測試錯誤
    func testOpenPrivacyPolicy_正體中文與英文_開到對應的段落() throws {
        // Given
        let languages: [LaunchOptions.Language] = [.traditionalChinese, .english]

        // When
        let addresses = try languages.map { language in
            let app = try launch(
                LaunchOptions(
                    language: language,
                    showsTelemetryConsent: true,
                    showsOpenedAddress: true
                )
            )
            let consentScreen = TelemetryConsentScreen(app: app)
            try requireCondition(consentScreen.waitUntilReady(), in: app, "第一次開啟沒有顯示同意頁")
            return try consentScreen.openPrivacyPolicy()
        }
        let browser = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let isBrowserOpened = browser.wait(for: .runningForeground, timeout: 2)

        // Then
        XCTAssertEqual(
            addresses,
            ["https://buyledger.leoho.app/privacy", "https://buyledger.leoho.app/privacy#en"]
        )
        XCTAssertFalse(isBrowserOpened, "顯示網址時不應開啟瀏覽器")
    }

    // spectra-scenario: telemetry-transparency / The app lock comes before the question
    /// 驗證開啟 App 鎖定時先顯示鎖定畫面，解鎖之後才詢問
    ///
    /// - Throws: 鎖定畫面不在驗證成功前的時間窗內，或解鎖後沒有詢問時丟出測試錯誤
    func testLaunch_開啟App鎖定_解鎖之後才詢問() throws {
        // Given
        let options = LaunchOptions(
            isAppLockEnabled: true,
            showsTelemetryConsent: true,
            biometricScenario: .successDelayed
        )

        // When
        let app = try launch(options)
        try requireCondition(
            AppLockScreen(app: app).waitUntilReady(timeout: 1),
            in: app,
            "啟動後鎖定畫面不在驗證成功前的時間窗內，時間窗不存在"
        )
        let isAskedWhileLocked = TelemetryConsentScreen(app: app).isDisplayed

        // Then
        XCTAssertFalse(isAskedWhileLocked, "鎖定時不應顯示同意頁")
        XCTAssertTrue(TelemetryConsentScreen(app: app).waitUntilReady(), "解鎖後沒有顯示同意頁")
    }
}

// MARK: - Private Method

private extension TelemetryConsentUITests {

    /// 建立會保留選擇的啟動選項
    ///
    /// - Parameter shouldReset: 是否先清除上一次啟動的設定與資料
    /// - Returns: 還沒選過時顯示同意頁的啟動選項
    func makeOptions(shouldReset: Bool) -> LaunchOptions {
        LaunchOptions(
            showsTelemetryConsent: true,
            persistenceMode: .persistent,
            shouldResetPersistentStore: shouldReset
        )
    }
}
