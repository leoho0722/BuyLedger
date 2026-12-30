//
//  PhotoViewerUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/21.
//

import XCTest

/// 訂單編輯照片縮圖開啟檢視器、返回與刪除的 UI 測試
@MainActor
final class PhotoViewerUITests: BLUITestCase {

    // MARK: - Properties

    /// 帶滿張照片的種子訂單編號 (`photos` profile 的唯一訂單)
    private let photoOrderID = "UITEST-PHT-001"

    // spectra-scenario: navigation-path-integrity / Photo viewing is pushed rather than stacked
    // spectra-scenario: sheet-nested-presentation / Photo viewer opens without a second sheet on iOS
    // spectra-scenario: order-photo-attachments / Closing the viewer preserves the draft
    // spectra-scenario: order-photo-attachments / Tapping a thumbnail opens the viewer at that photo
    // spectra-scenario: order-photo-attachments / Swiping navigates between photos in stored order
    // spectra-scenario: ui-test-element-identity / Ordinal collection uses position
    /// 驗證點第三張縮圖時從 3/5 開始看，左滑至 4/5 後仍能返回原編輯表單，草稿的照片不變
    ///
    /// - Throws: 必要的 UI 操作或第三張照片前置不成立時丟出 UITestError.stopped
    func testSwipeToNextPhoto_點第三張縮圖_從第三張開始並可換頁返回() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .photos))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: photoOrderID).openEdit()
        let viewer = try edit.tapPhotoThumbnail(index: 2)
        try requireCondition(viewer.hasPageCount("3/5"), in: app, "點第三張縮圖後未顯示計數 3/5")

        // When
        try viewer.swipeToNextPhoto(from: 2)
        let hasFourthPage = viewer.hasPageCount("4/5") && viewer.hasPhotoCentered(at: 3)
        try viewer.tapBack()

        // Then
        XCTAssertTrue(hasFourthPage, "檢視器內左滑後沒有換到第四張 (4/5)")
        XCTAssertTrue(viewer.rootElement.waitForDisappearance(), "點 Back 後檢視器未關閉")
        XCTAssertTrue(edit.waitUntilReady(), "Back 後未返回編輯表單")
        for index in 0..<5 {
            XCTAssertTrue(
                edit.photoThumbnail(index: index).waitForExistence(timeout: 5),
                "返回後第 \(index + 1) 張照片縮圖不存在"
            )
        }

        // When
        try edit.tapCancel()

        // Then
        XCTAssertTrue(edit.rootElement.waitForDisappearance(), "只看過照片後取消應直接關閉表單，不詢問捨棄變更")
    }

    // spectra-scenario: order-photo-attachments / Delete control does not open the viewer
    // spectra-scenario: control-touch-target / Photo thumbnail delete control is reachable
    /// 驗證點第一張縮圖的刪除鈕後照片少一張，不開啟照片檢視器
    ///
    /// - Throws: 必要的 UI 操作或五張照片前置不成立時丟出 UITestError.stopped
    func testPhotoRemoved_點第一張縮圖的刪除鈕_照片移除且不開啟檢視器() throws {
        // Given
        // 帶滿張照片的種子訂單編號 (`photos` profile 的唯一訂單)
        let photoOrderID = "UITEST-PHT-001"
        let app = try launch(LaunchOptions(seed: .photos))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: photoOrderID).openEdit()
        try edit.revealPhotoThumbnail(index: 0)
        try requireCondition(edit.photoThumbnail(index: 4).exists, in: app, "前置的種子訂單應有五張照片")
        let deleteButtonFrame = edit.photoDeleteButton(index: 0).frame

        // When
        try edit.tapPhotoDeleteButton(index: 0)

        // Then
        XCTAssertTrue(deleteButtonFrame.isMinimumHitTarget, "刪除鈕至少 44 x 44：\(deleteButtonFrame)")
        let viewer = PhotoViewerScreen(app: app)
        XCTAssertFalse(viewer.rootElement.waitForExistence(timeout: 2), "點刪除鈕不應開啟照片檢視器")
        XCTAssertTrue(edit.photoThumbnail(index: 4).waitForDisappearance(), "點刪除鈕後照片應少一張")
        XCTAssertTrue(edit.photoThumbnail(index: 3).exists, "點一次刪除鈕只應移除一張照片")
    }

    // spectra-scenario: order-photo-attachments / Tapping a thumbnail opens the viewer at that photo
    /// 驗證點第二張縮圖時，畫面上就是第二張照片，不只是計數正確
    ///
    /// - Throws: 必要的 UI 操作不成立時丟出 UITestError.stopped
    func testTapPhotoThumbnail_點第二張縮圖_畫面顯示第二張() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .photos))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: photoOrderID).openEdit()

        // When
        let viewer = try edit.tapPhotoThumbnail(index: 1)

        // Then
        XCTAssertTrue(viewer.hasPageCount("2/5"), "點第二張縮圖後未顯示計數 2/5")
        XCTAssertTrue(viewer.hasPhotoCentered(at: 1), "計數是 2/5，畫面上卻不是第二張照片")
    }

    /// 驗證放大時左滑只移動照片，點兩下還原後才能換到下一張
    ///
    /// - Throws: 必要的 UI 操作或第二張照片前置不成立時丟出 UITestError.stopped
    func testToggleZoom_放大後左滑_還原後才換頁() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .photos))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: photoOrderID).openEdit()
        let viewer = try edit.tapPhotoThumbnail(index: 1)
        try requireCondition(viewer.hasPhotoCentered(at: 1), in: app, "開啟後不是第二張照片")

        // When
        try viewer.toggleZoom(at: 1)
        try viewer.swipeToNextPhoto(from: 1)
        let changesPageWhileZoomed = viewer.hasPageCount("3/5", timeout: 2)
        try viewer.toggleZoom(at: 1)
        try viewer.swipeToNextPhoto(from: 1)

        // Then
        XCTAssertFalse(changesPageWhileZoomed, "放大時左滑換到了下一張")
        XCTAssertTrue(viewer.hasPageCount("3/5"), "還原後左滑沒有換到第三張 (3/5)")
        XCTAssertTrue(viewer.hasPhotoCentered(at: 2), "計數是 3/5，畫面上卻不是第三張照片")
    }
}
