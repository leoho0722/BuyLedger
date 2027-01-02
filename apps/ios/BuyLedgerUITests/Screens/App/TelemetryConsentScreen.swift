//
//  TelemetryConsentScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/27.
//

import XCTest

/// 詢問要不要收集紀錄的同意頁的 Page Object
@MainActor
struct TelemetryConsentScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Internal Method

extension TelemetryConsentScreen {

    /// 點選隱私權政策，取得 App 要開啟的網址
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: App 要開啟的網址
    /// - Throws: 連結無法點擊或沒有開啟網址時丟出測試錯誤
    func openPrivacyPolicy(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> String {
        try app.links[BLAccessibilityID.TelemetryConsent.privacyPolicyLink]
            .tapAfterWaiting(in: app, file: file, line: line)
        return try app.openedAddress(file: file, line: line)
    }

    /// 點選隱私權政策，等到瀏覽器出現之後回到 App
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 連結無法點擊或瀏覽器沒有出現時丟出測試錯誤
    func openPrivacyPolicyAndReturn(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let browser = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        try app.links[BLAccessibilityID.TelemetryConsent.privacyPolicyLink]
            .tapAfterWaiting(in: app, file: file, line: line)
        guard browser.wait(for: .runningForeground, timeout: 20) else {
            try app.stopWithDiagnostics("點選隱私權政策後沒有開啟瀏覽器", file: file, line: line)
        }
        app.activate()
    }

    /// 選擇同意或不同意，等到同意頁消失
    ///
    /// - Parameters:
    ///   - isAllowed: 是否同意
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 按鈕無法點擊或點擊後同意頁沒有消失時丟出測試錯誤
    func choose(
        isAllowed: Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let identifier = isAllowed
            ? BLAccessibilityID.TelemetryConsent.allowButton
            : BLAccessibilityID.TelemetryConsent.declineButton
        try app.buttons[identifier].tapAfterWaiting(in: app, file: file, line: line)
        guard rootElement.waitForNonExistence(timeout: 10) else {
            try app.stopWithDiagnostics("選擇之後同意頁沒有消失", file: file, line: line)
        }
    }
}

// MARK: - ScreenProtocol

extension TelemetryConsentScreen: ScreenProtocol {

    /// 同意頁的畫面根 identifier
    var rootIdentifier: String {
        BLAccessibilityID.TelemetryConsent.root
    }
}
