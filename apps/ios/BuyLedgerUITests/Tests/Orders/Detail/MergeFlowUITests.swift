//
//  MergeFlowUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// 訂單合併流程的 UI 測試，涵蓋挑選照片的步驟與確認表單未修改時下滑關閉
@MainActor
final class MergeFlowUITests: BLUITestCase {

    // spectra-scenario: sheet-dismissal-safeguard / Clean edit sheet dismisses freely
    /// 驗證未修改的合併確認表單下滑時直接關閉，不顯示捨棄確認並回到來源訂單詳情
    ///
    /// - Throws: 必要的 UI 操作或合併確認前置不成立時丟出 UITestError.stopped
    func testDismissSheetBySwipe_合併確認未修改_關閉表單並回到詳情() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .mergeCandidates))
        let merge = try OrdersScreen(app: app).open()
            .tapOrder(orderID: OrdersSeedFixture.mergeOrderID).openMerge()
        let edit = try merge.tapCandidate(orderID: OrdersSeedFixture.mergeCandidateOrderID)
        try edit.pressReturnInCustomerField()

        // When
        try app.dismissSheetBySwipe(edit.rootElement)

        // Then
        XCTAssertFalse(app.alerts.firstMatch.exists, "未修改的合併確認下滑後不應顯示捨棄確認")
        let detail = OrderDetailScreen(app: app)
        XCTAssertTrue(detail.waitUntilReady(), "下滑關閉合併確認後未回到來源訂單詳情")
    }

    // spectra-scenario: sheet-nested-presentation / Merge photo-selection step is pushed with a system Back control
    /// 驗證兩筆訂單的照片合計超過上限時推入挑選照片的步驟，以系統返回鍵回到候選清單，並放棄途中的挑選
    ///
    /// - Throws: 必要的 UI 操作或合併流程前置不成立時丟出 UITestError.stopped
    func testTapCandidate_照片合計超過上限_推入挑選步驟而返回後重新挑選() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .mergePhotos))
        let merge = try OrdersScreen(app: app).open()
            .tapOrder(orderID: OrdersSeedFixture.mergeOrderID).openMerge()

        // When
        try merge.openPhotoStep(orderID: OrdersSeedFixture.mergeCandidateOrderID)

        // Then
        XCTAssertTrue(merge.waitForPhotoStepBackButton(), "挑選照片的步驟沒有系統返回鍵")
        XCTAssertFalse(merge.hasCancelButtonInPhotoStep(), "挑選照片的步驟同時有返回與取消")
        XCTAssertTrue(merge.waitForPhoto(index: 0, isKept: true), "第一張照片沒有預設保留")

        // When
        try merge.togglePhoto(index: 0)

        // Then
        XCTAssertTrue(merge.waitForPhoto(index: 0, isKept: false), "點過的照片仍是保留")

        // When
        try merge.tapBackToCandidates()
        try merge.openPhotoStep(orderID: OrdersSeedFixture.mergeCandidateOrderID)

        // Then
        XCTAssertTrue(merge.waitForPhoto(index: 0, isKept: true), "返回後沒有放棄途中的挑選")
    }
}
