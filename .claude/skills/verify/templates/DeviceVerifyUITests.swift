//
//  DeviceVerifyUITests.swift
//  BuyLedgerUITests
//
//  實機驗證用的暫時測試，驗證完刪除，不提交。
//

import XCTest

/// 在實機操作要驗證的流程，每一步留下截圖與畫面元素
@MainActor
final class DeviceVerifyUITests: BLUITestCase {

    /// 由訂單清單開啟詳情，確認營收與清單一致
    ///
    /// - Throws: 畫面未就緒時丟出測試錯誤
    func testVerify_訂單清單開啟詳情() throws {
        let app = try launch(LaunchOptions(seed: .fullOrders))
        let orders = try OrdersScreen(app: app).open()
        try requireCondition(orders.hasOrder(orderID: "BL-2604-017", timeout: 10), in: app, "清單沒有 BL-2604-017")
        record("01-訂單清單", in: app)

        let detail = try orders.tapOrder(orderID: "BL-2604-017")
        try requireCondition(detail.moreButton.waitUntilHittable(timeout: 10), in: app, "詳情沒有開啟")
        record("02-訂單詳情", in: app)
        XCTAssertEqual(detail.summaryValue(.revenue), "$4,980")
    }

    /// 訂單讀取失敗時，顯示失敗訊息與重試鍵，不顯示空狀態
    ///
    /// - Throws: 畫面未就緒時丟出測試錯誤
    func testVerify_訂單讀取失敗() throws {
        let app = try launch(LaunchOptions(loadFailure: .orders))
        let orders = try OrdersScreen(app: app).open()
        XCTAssertTrue(orders.waitForLoadFailure(), "沒有顯示載入失敗")
        XCTAssertFalse(orders.hasEmptyState(timeout: 0), "載入失敗時顯示了空狀態")
        record("03-讀取失敗", in: app)
    }
}

// MARK: - Private Method

private extension DeviceVerifyUITests {

    /// 附上目前畫面的截圖與元素清單，測試通過也保留
    ///
    /// - Parameters:
    ///   - name: 附件名稱
    ///   - app: 受測 App
    func record(_ name: String, in app: XCUIApplication) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)

        let elements = XCTAttachment(string: app.debugDescription)
        elements.name = "\(name)-元素"
        elements.lifetime = .keepAlways
        add(elements)
    }
}
