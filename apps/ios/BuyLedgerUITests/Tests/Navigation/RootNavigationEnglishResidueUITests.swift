//
//  RootNavigationEnglishResidueUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

import XCTest

/// 英文介面的固定文字不得殘留中文
///
/// - Note: 受測 App 的系統語言維持正體中文，沒有跟著 App 內語言的文字會以中文出現
@MainActor
final class RootNavigationEnglishResidueUITests: BLUITestCase {

    // MARK: - Properties

    /// 畫面文字的型別簡稱
    fileprivate typealias ScreenText = ChineseResidueCheck.ScreenText

    // spectra-scenario: app-localization / English mode has no shipped static Chinese residue
    /// 驗證英文介面走訪各分頁與可到達的畫面時固定文字沒有中文，使用者資料、品牌名稱與識別碼原樣顯示
    func testOpen_英文介面走訪各分頁與可到達畫面_沒有中文固定文字() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .campaignsWithOrders, language: .english))

        // When
        var texts = try collectDashboardAndInsightsTexts(in: app)
        texts.formUnion(try collectOrderTexts(in: app))
        texts.formUnion(try collectCampaignTexts(in: app))
        texts.formUnion(try collectMoreTexts(in: app))
        // 無卡與銀行轉帳同時是種子的付款方式名稱，分類文字另外讀取才分得出有沒有翻譯
        let paymentMethods = try LookupManagementScreen(app: app).open(.paymentMethods)
        let cardlessClassification = paymentMethods.paymentMethodClassification(
            named: LookupSeedFixture.cardlessPaymentMethod
        )
        let bankTransferClassification = paymentMethods.paymentMethodClassification(
            named: LookupSeedFixture.bankTransferPaymentMethod
        )

        // Then
        XCTAssertEqual(
            ChineseResidueCheck.verify(texts, allowing: SeedUserContentFixture.all),
            .passed
        )
        let unchanged = [
            "林書宇",
            "Tamburins 香水 Chamo 50ml",
            "四月韓國團",
            "美妝",
            "LINE Pay",
            "BL-2604-018",
        ]
        let missing = unchanged.filter { content in
            !texts.contains { $0.text.contains(content) }
        }
        XCTAssertEqual(missing, [], "使用者資料、品牌名稱與識別碼應原樣顯示")
        XCTAssertEqual(cardlessClassification, "Cardless", "無卡分類應以英文呈現")
        XCTAssertEqual(bankTransferClassification, "Bank Transfer", "銀行匯款分類應以英文呈現")
    }

    // spectra-scenario: app-localization / English mode has no shipped static Chinese residue
    /// 驗證英文介面在沒有任何資料時，各畫面的空狀態沒有中文字
    func testOpen_英文介面的空資料畫面_沒有中文固定文字() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty, language: .english))

        // When
        var texts = try collectDashboardAndInsightsTexts(in: app)
        try OrdersScreen(app: app).open()
        texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "空訂單清單"))
        try CampaignsScreen(app: app).open()
        texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "空開團清單"))
        texts.formUnion(try collectMoreTexts(in: app))

        // Then
        XCTAssertEqual(
            ChineseResidueCheck.verify(texts, allowing: SeedUserContentFixture.languageEndonyms),
            .passed
        )
    }

    // spectra-scenario: app-localization / English mode has no shipped static Chinese residue
    /// 驗證英文介面的相對日期區段標題是 Today 與 Yesterday
    func testDateHeader_英文介面的今天與昨天訂單_區段標題為英文() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders, language: .english))
        let orders = try OrdersScreen(app: app).open()
        try XCTSkipUnless(
            try ordersLayout(in: app) == .compact,
            "日期區段標題只存在窄版清單 (compact 版面)"
        )

        // When
        let todayHeader = orders.dateHeader(index: 0)
        let yesterdayHeader = orders.dateHeader(index: 1)
        try requireCondition(
            yesterdayHeader.waitForExistence(timeout: 10),
            in: app,
            "訂單清單沒有第二個日期區段"
        )

        // Then
        XCTAssertEqual(todayHeader.label, "Today", "今天的區段標題應以英文呈現")
        XCTAssertEqual(yesterdayHeader.label, "Yesterday", "昨天的區段標題應以英文呈現")
    }

    /// 驗證固定文字含中文或沒有任何文字時檢查失敗，只有使用者資料時通過
    func testVerify_固定中文與沒有文字_檢查失敗() {
        // Given
        let userContent = ["信用卡", "林書宇"]
        let shippedText: Set<ScreenText> = [
            ScreenText(screen: "樣本", identifier: "", text: "信用卡費"),
        ]
        let userData: Set<ScreenText> = [
            ScreenText(screen: "樣本", identifier: "", text: "林書宇, 信用卡"),
        ]

        // When
        let residue = ChineseResidueCheck.verify(shippedText, allowing: userContent)
        let clean = ChineseResidueCheck.verify(userData, allowing: userContent)
        let nothing = ChineseResidueCheck.verify([], allowing: userContent)

        // Then
        XCTAssertTrue(residue.isFailed, "固定文字不能因為含有付款方式名稱而通過")
        XCTAssertEqual(clean, .passed, "只有使用者資料時應通過")
        XCTAssertTrue(nothing.isFailed, "沒有收集到任何文字時應失敗")
    }
}

// MARK: - Private Method

private extension RootNavigationEnglishResidueUITests {

    /// 收集總覽與分析分頁的文字
    ///
    /// - Parameter app: 受測 App
    /// - Returns: 兩個分頁的文字
    /// - Throws: 分頁未就緒或無法取得快照時丟出錯誤
    func collectDashboardAndInsightsTexts(in app: XCUIApplication) throws -> Set<ScreenText> {
        try DashboardScreen(app: app).open()
        var texts = try ChineseResidueCheck.collectTexts(in: app, screen: "總覽")
        try InsightsScreen(app: app).open()
        texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "分析"))
        return texts
    }

    /// 收集訂單清單、篩選、詳情、詳情選單與編輯表單的文字
    ///
    /// - Parameter app: 受測 App
    /// - Returns: 訂單相關畫面的文字
    /// - Throws: 操作失敗或無法取得快照時丟出錯誤
    /// - Note: 篩選 sheet 與返回鍵只在訂單的窄版欄位出現
    func collectOrderTexts(in app: XCUIApplication) throws -> Set<ScreenText> {
        let orders = try OrdersScreen(app: app).open()
        let layout = try ordersLayout(in: app)
        var texts: Set<ScreenText> = []
        if layout == .compact {
            let filter = try orders.openFilterSheet()
            texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "訂單篩選"))
            try filter.tapFilterCancel()
        }

        let detail = try orders.tapOrder(orderID: "BL-2604-018")
        texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "訂單詳情"))
        try detail.openMoreMenu()
        texts.formUnion(
            try ChineseResidueCheck.collectTexts(in: app, screen: "訂單詳情選單", maxSwipes: 0)
        )
        let editor = try detail.tapEdit()
        texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "訂單編輯"))
        try editor.tapCancel()

        if layout == .compact {
            try app.tapUniqueNativeBackButton()
        }
        texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "訂單清單"))
        return texts
    }

    /// 收集開團清單、詳情、詳情選單與編輯表單的文字
    ///
    /// - Parameter app: 受測 App
    /// - Returns: 開團相關畫面的文字
    /// - Throws: 操作失敗或無法取得快照時丟出錯誤
    func collectCampaignTexts(in app: XCUIApplication) throws -> Set<ScreenText> {
        let campaigns = try CampaignsScreen(app: app).open()
        var texts = try ChineseResidueCheck.collectTexts(in: app, screen: "開團清單")

        let detail = try campaigns.openDetail(campaignID: CampaignSeedFixture.koreaCampaignID)
        texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "開團詳情"))
        try detail.openMoreMenu()
        texts.formUnion(
            try ChineseResidueCheck.collectTexts(in: app, screen: "開團詳情選單", maxSwipes: 0)
        )
        let editor = try detail.tapEdit()
        texts.formUnion(try ChineseResidueCheck.collectTexts(in: app, screen: "開團編輯"))
        try editor.tapCancel()
        return texts
    }

    /// 收集更多分頁的入口清單與每個目的地的文字
    ///
    /// - Parameter app: 受測 App
    /// - Returns: 更多分頁相關畫面的文字
    /// - Throws: 操作失敗或無法取得快照時丟出錯誤
    func collectMoreTexts(in app: XCUIApplication) throws -> Set<ScreenText> {
        try RootNavigationScreen(app: app).goToMore()
        let layout = try moreLayout(in: app)
        var texts = try ChineseResidueCheck.collectTexts(in: app, screen: "更多")

        try CustomersScreen(app: app).open()
        texts.formUnion(try collectDestinationTexts(in: app, screen: "客戶", layout: layout))
        try FxScreen(app: app).open()
        texts.formUnion(try collectDestinationTexts(in: app, screen: "匯率", layout: layout))
        try QuoteScreen(app: app).open()
        texts.formUnion(try collectDestinationTexts(in: app, screen: "報價", layout: layout))

        let lookups: [(kind: LookupManagementScreen.Kind, screen: String)] = [
            (.orderSources, "訂單來源"),
            (.categories, "商品類別"),
            (.paymentMethods, "付款方式"),
            (.feeItems, "費用項目"),
            (.reconciliationStatuses, "對帳狀態"),
        ]
        for lookup in lookups {
            try LookupManagementScreen(app: app).open(lookup.kind)
            texts.formUnion(
                try collectDestinationTexts(in: app, screen: lookup.screen, layout: layout)
            )
        }

        try SettingsScreen(app: app).open()
        texts.formUnion(try collectDestinationTexts(in: app, screen: "設定", layout: layout))
        return texts
    }

    /// 收集更多分頁目前目的地的文字，窄版面收集後返回入口清單
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - screen: 畫面名稱
    ///   - layout: 更多分頁的欄位版面
    /// - Returns: 目的地畫面的文字
    /// - Throws: 返回失敗或無法取得快照時丟出錯誤
    func collectDestinationTexts(
        in app: XCUIApplication,
        screen: String,
        layout: ListDetailLayout
    ) throws -> Set<ScreenText> {
        let texts = try ChineseResidueCheck.collectTexts(in: app, screen: screen)
        if layout == .compact {
            try app.tapUniqueNativeBackButton()
        }
        return texts
    }
}
