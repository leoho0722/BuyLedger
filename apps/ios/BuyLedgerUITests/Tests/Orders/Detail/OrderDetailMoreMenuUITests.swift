//
//  OrderDetailMoreMenuUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/10/7.
//

import XCTest

/// 訂單詳情更多選單取消編輯、合併與刪除的 UI 測試
@MainActor
final class OrderDetailMoreMenuUITests: BLUITestCase {

    /// 驗證從更多選單開啟編輯後未修改就取消，表單收回且原訂單營收仍為 $1,200
    ///
    /// - Throws: 必要的 UI 操作或原訂單前置不成立時丟出 UITestError.stopped
    func testCancelTapped_由更多選單開啟編輯後取消_返回原訂單詳情() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .mergeCandidates))
        let detail = try OrdersScreen(app: app).open()
            .tapOrder(orderID: OrdersSeedFixture.mergeOrderID)
        try assertOriginalDetailIsDisplayed(detail, in: app)
        let edit = try detail.openEdit()

        // When
        try edit.tapCancel()

        // Then
        XCTAssertTrue(edit.rootElement.waitForDisappearance(), "取消編輯後表單未收回")
        try assertOriginalDetailIsDisplayed(detail, in: app)
    }

    /// 驗證從更多選單開啟合併候選後取消，候選畫面收回且原訂單營收仍為 $1,200
    ///
    /// - Throws: 必要的 UI 操作、原訂單或合併候選前置不成立時丟出 UITestError.stopped
    func testCancelTapped_由更多選單開啟合併後取消_返回原訂單詳情() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .mergeCandidates))
        let detail = try OrdersScreen(app: app).open()
            .tapOrder(orderID: OrdersSeedFixture.mergeOrderID)
        try assertOriginalDetailIsDisplayed(detail, in: app)
        let merge = try detail.openMerge()
        try requireCondition(
            merge.hasCandidate(orderID: OrdersSeedFixture.mergeCandidateOrderID),
            in: app,
            "合併候選畫面未列出可合併訂單"
        )

        // When
        try merge.tapCancel()

        // Then
        XCTAssertTrue(merge.rootElement.waitForDisappearance(), "取消合併後候選畫面未收回")
        try assertOriginalDetailIsDisplayed(detail, in: app)
    }

    /// 驗證從更多選單點刪除後取消，確認 alert 收回且原訂單營收仍為 $1,200
    ///
    /// - Throws: 必要的 UI 操作、原訂單或刪除確認前置不成立時丟出 UITestError.stopped
    func testCancelDelete_刪除確認選取消_保留原訂單詳情() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .mergeCandidates))
        let detail = try OrdersScreen(app: app).open()
            .tapOrder(orderID: OrdersSeedFixture.mergeOrderID)
        try assertOriginalDetailIsDisplayed(detail, in: app)
        try detail.openMoreMenu()
        try detail.tapDelete()
        try requireCondition(detail.waitForDeleteConfirmation(), in: app, "點刪除後確認 alert 未出現")
        try app.assertAlertMessage(contains: "後無法復原")

        // When
        try detail.cancelDelete()

        // Then
        XCTAssertTrue(detail.waitForDeleteConfirmationDismissal(), "取消刪除後確認 alert 未收回")
        try assertOriginalDetailIsDisplayed(detail, in: app)
    }

    /// 驗證刪除寫入失敗後可收回通知，原訂單仍留在詳情，並能重新開啟刪除確認
    ///
    /// - Throws: 訂單詳情、失敗提示或刪除確認未就緒時丟出測試錯誤
    func testDeleteTapped_刪除失敗提示關閉後再刪除_確認框仍可開啟() throws {
        // Given
        let app = try launch(
            LaunchOptions(
                seed: .mergeCandidates,
                language: .traditionalChinese,
                shouldFailOrderDeletion: true,
                shouldKeepViewAnimations: true
            )
        )
        let detail = try OrdersScreen(app: app).open()
            .tapOrder(orderID: OrdersSeedFixture.mergeOrderID)
        try detail.openMoreMenu()
        try detail.tapDelete()
        try app.assertAlertMessage(contains: "刪除「林書宇」的這筆訂單後無法復原。")

        // When
        try detail.confirmDelete()

        // Then
        try XCTContext.runActivity(named: "確認刪除後等待失敗通知") { _ in
            try app.assertAlertMessage(contains: "訂單刪除失敗，請稍後再試。", timeout: 10)
        }

        // When
        try app.tapAlertButton(label: "知道了")
        try requireCondition(app.waitForAlertDismissal(), in: app, "訂單刪除失敗通知未關閉")
        try assertOriginalDetailIsDisplayed(detail, in: app)
        try XCTContext.runActivity(named: "失敗通知關閉後再次要求刪除同一筆訂單") { _ in
            try detail.openMoreMenu()
            try detail.tapDelete()
        }

        // Then
        try app.assertAlertMessage(contains: "刪除「林書宇」的這筆訂單後無法復原。")
    }
}

// MARK: - Private Method

private extension OrderDetailMoreMenuUITests {

    /// 確認原訂單詳情仍顯示，且營收維持 $1,200
    ///
    /// - Parameters:
    ///   - detail: 原訂單詳情的 Page Object
    ///   - app: 受測 App
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 原訂單未顯示或營收不符時丟出 UITestError.stopped
    func assertOriginalDetailIsDisplayed(
        _ detail: OrderDetailScreen,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try requireCondition(
            detail.waitUntilReady(),
            in: app,
            "原訂單詳情未顯示",
            file: file,
            line: line
        )
        try requireCondition(
            detail.summaryValue(.revenue) == "$1,200",
            in: app,
            "原訂單詳情應保留營收 $1,200",
            file: file,
            line: line
        )
    }
}
