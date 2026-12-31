//
//  OrderDetailUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// 訂單詳情財務摘要與付款方式回溯重算持久化的 UI 測試
@MainActor
final class OrderDetailUITests: BLUITestCase {

    // spectra-scenario: adaptive-layout / The same order reports the same summary values in both layouts
    // spectra-scenario: adaptive-layout / The same order reports the same summary values in both layouts / full order seed
    /// 驗證開啟完整資料的訂單詳情時，財務摘要卡的營收、成本與獲利依序為 $11,800、$9,425 與 +$2,375
    ///
    /// - Throws: 詳情無法開啟或摘要卡值不存在時丟出 UITestError.stopped
    func testTapOrder_完整資料訂單_摘要卡顯示營收成本與獲利() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .fullOrders))

        // When
        let detail = try OrdersScreen(app: app).open().tapOrder(orderID: "BL-2604-018")

        // Then
        var values: [String] = []
        for tile in [
            BLAccessibilityID.Orders.SummaryTile.revenue,
            BLAccessibilityID.Orders.SummaryTile.cost,
            BLAccessibilityID.Orders.SummaryTile.profit,
        ] {
            let value = try requireValue(
                detail.summaryValue(tile),
                in: app,
                "財務摘要卡「\(tile.rawValue)」的元素不存在"
            )
            values.append(value)
        }
        XCTAssertEqual(values, ["$11,800", "$9,425", "+$2,375"])
    }

    // spectra-scenario: lookup-management / Clearing the cardless flag clears dependent amounts
    /// 驗證清除無卡旗標並確認回溯更正後，重啟讀到的獲利為 +$523，無卡折抵與補款已歸零並持久化
    ///
    /// - Throws: 必要的 UI 操作、讀值或回溯更正前置不成立時丟出 UITestError.stopped
    func testLaunch_清除無卡旗標後重啟_獲利持久化為五百二十三元() throws {
        // Given
        let paymentMethodCorrectionOrderID = "UITEST-PMC-001"
        let paymentMethodName = LookupSeedFixture.cardlessPaymentMethod
        var initialOptions = LaunchOptions(seed: .paymentMethodCorrection)
        initialOptions.persistenceMode = .persistent
        initialOptions.shouldResetPersistentStore = true

        let app = try launch(initialOptions)
        let profitBefore = try OrdersScreen(app: app).open()
            .tapOrder(orderID: paymentMethodCorrectionOrderID).summaryValue(.profit)
        let before = try requireValue(profitBefore, in: app, "回溯前獲利卡的元素不存在")
        try requireCondition(before == "+$453", in: app, "回溯前獲利應為 +$453，實際為 \(before)")

        let management = try LookupManagementScreen(app: app).open(.paymentMethods)
        let editor = try management.openPaymentMethodEditor(named: paymentMethodName)
        try editor.revealCardlessToggle()
        let isCardlessOn = editor.isCardlessOn
        try requireCondition(isCardlessOn, in: app, "回溯驗收的初始付款方式應已標記為無卡")
        try editor.toggleCardless()
        let isCardlessAfterToggle = editor.isCardlessOn
        try requireCondition(!isCardlessAfterToggle, in: app, "點擊後無卡旗標未切換為關閉")
        try editor.tapSave()

        // 先取消一次，確認表單與改動都留著
        try app.assertAlertMessage(contains: "重算 1 筆", timeout: 15)
        try app.tapAlertButton(label: "取消")
        try requireCondition(app.waitForAlertDismissal(), in: app, "取消更正後確認 alert 未收回")
        try requireCondition(!editor.isCardlessOn, in: app, "取消更正後表單的無卡旗標應維持關閉")
        try editor.tapSave()

        try app.assertAlertMessage(contains: "重算 1 筆", timeout: 15)
        try app.tapAlertButton(label: "確認更正")
        try requireCondition(app.waitForAlertDismissal(), in: app, "回溯重算確認 alert 未收回")
        let hasClearedCardlessClassification = Polling().wait(timeout: 10) {
            management.itemRow(named: paymentMethodName).exists
                && management.paymentMethodClassification(named: paymentMethodName) != "無卡"
        }
        try requireCondition(hasClearedCardlessClassification, in: app, "付款方式更新成功後，分類值仍顯示無卡")

        app.terminate()
        var relaunchOptions = initialOptions
        relaunchOptions.shouldResetPersistentStore = false

        // When
        let relaunchedApp = try launch(relaunchOptions)
        let persistedProfit = try OrdersScreen(app: relaunchedApp).open()
            .tapOrder(orderID: paymentMethodCorrectionOrderID).summaryValue(.profit)

        // Then
        let persisted = try requireValue(persistedProfit, in: relaunchedApp, "重啟後獲利卡的元素不存在")
        XCTAssertEqual(persisted, "+$523", "清除無卡旗標後無卡折抵與補款歸零，獲利應持久化為 +$523")
    }
}
