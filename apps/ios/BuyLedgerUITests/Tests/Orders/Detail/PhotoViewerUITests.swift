//
//  PhotoViewerUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/21.
//

import XCTest

/// 照片檢視器換頁後返回編輯表單的 UI 測試
@MainActor
final class PhotoViewerUITests: BLUITestCase {

    // MARK: - Properties

    // spectra-scenario: order-photo-attachments / Tapping a thumbnail opens the viewer at that photo
    // spectra-scenario: order-photo-attachments / Swiping navigates between photos in stored order
    // spectra-scenario: sheet-nested-presentation / Photo viewer opens without a second sheet on iOS
    // spectra-scenario: ui-test-element-identity / Ordinal collection uses position
    /// 驗證點第三張縮圖時從 3/5 開始看，左滑至 4/5 後仍能返回原編輯表單
    ///
    /// - Throws: 必要的 UI 操作或第三張照片前置不成立時丟出 UITestError.stopped
    func testSwipeToNextPhoto_點第三張縮圖_從第三張開始並可換頁返回() throws {
        // Given
        // 帶滿張照片的種子訂單編號 (`photos` profile 的唯一訂單)
        let photoOrderID = "UITEST-PHT-001"
        let app = try launch(LaunchOptions(seed: .photos))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: photoOrderID).openEdit()
        let viewer = try edit.tapPhotoThumbnail(index: 2)
        try requireCondition(viewer.hasPageCount("3/5"), in: app, "點第三張縮圖後未顯示計數 3/5")

        // When
        try viewer.swipeToNextPhoto()
        let hasFourthPage = viewer.hasPageCount("4/5")
        try viewer.tapBack()

        // Then
        XCTAssertTrue(hasFourthPage, "檢視器內左滑後導覽列未換頁至 4/5")
        XCTAssertTrue(viewer.rootElement.waitForDisappearance(), "點 Back 後檢視器未關閉")
        XCTAssertTrue(edit.waitUntilReady(), "Back 後未返回編輯表單")
    }
}
