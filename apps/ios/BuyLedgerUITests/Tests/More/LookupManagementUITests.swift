//
//  LookupManagementUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/9/24.
//

import XCTest

/// 主檔管理頁的新增、改名、刪除與失敗流程 UI 測試
@MainActor
final class LookupManagementUITests: BLUITestCase {

    // spectra-scenario: lookup-management / Add a lookup item
    /// 驗證新增「手作小物」商品類別後，清單出現該名稱
    ///
    /// - Throws: 主檔管理頁未就緒或新增操作未完成時丟出測試錯誤
    func testSaveButtonTapped_新增商品類別_清單出現新名稱() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)

        // When
        try lookupManagement.addItem(named: "手作小物")

        // Then
        let newRow = lookupManagement.itemRow(named: "手作小物")
        if !newRow.waitForExistence(timeout: 10) {
            failWithDiagnostics(in: app, "新增商品類別後清單未出現「手作小物」")
        }
    }

    // spectra-scenario: lookup-management / Rename a lookup item
    // spectra-scenario: lookup-management / iOS swipe-to-delete is retained
    // spectra-scenario: lookup-management / Renaming reaches every consumer once the write succeeds
    /// 驗證商品類別「服飾」改名為「衣著」後，管理清單只顯示「衣著」，不再有「服飾」
    ///
    /// - Throws: 改名前的商品類別列不存在時丟出測試錯誤
    func testSaveButtonTapped_商品類別改名_管理清單只顯示新名稱() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try requireCondition(
            lookupManagement.itemRow(named: "服飾").waitForExistence(timeout: 10),
            in: app,
            "改名前商品類別清單沒有「服飾」"
        )

        // When
        try lookupManagement.renameItem(from: "服飾", to: "衣著")

        // Then
        let renamedRow = lookupManagement.itemRow(named: "衣著")
        if !renamedRow.waitForExistence(timeout: 10) {
            failWithDiagnostics(in: app, "改名後商品類別清單未出現「衣著」")
        }
        XCTAssertFalse(lookupManagement.itemRow(named: "服飾").exists, "舊名稱不應留在清單")
    }

    // spectra-scenario: lookup-management / Delete a lookup item
    // spectra-scenario: lookup-management / iOS swipe-to-delete is retained
    /// 驗證確認刪除「生活雜貨」商品類別後，清單不再出現該名稱，且列數變為 3
    ///
    /// - Throws: 刪除前的商品類別列不存在時丟出測試錯誤
    func testConfirmDelete_確認刪除商品類別_清單移除該名稱() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        let deletedRow = lookupManagement.itemRow(named: "生活雜貨")
        try requireCondition(deletedRow.waitForExistence(timeout: 10), in: app, "刪除前商品類別清單沒有「生活雜貨」")

        // When
        try lookupManagement.deleteItem(named: "生活雜貨")

        // Then
        if !deletedRow.waitForDisappearance(timeout: 10) {
            failWithDiagnostics(in: app, "確認刪除後商品類別仍留在清單")
        }
        try requireCondition(lookupManagement.waitForRowCount(3), in: app, "確認刪除後清單列數不為 3")
        XCTAssertEqual(
            try requireValue(lookupManagement.itemCountHeaderLabel, in: app, "清單標題未出現"),
            "目前已建立 3 項",
            "確認刪除後標題筆數應為 3"
        )
    }

    // spectra-scenario: lookup-management / iOS swipe-to-delete is retained
    /// 驗證以滑動刪除並確認刪除沒有被引用的費用項目「包材費」後，清單不再出現該名稱，且列數變為 3
    ///
    /// - Throws: 刪除前的費用項目列不存在時丟出測試錯誤
    func testConfirmDelete_確認刪除費用項目_清單移除該名稱() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.feeItems)
        let deletedRow = lookupManagement.itemRow(named: "包材費")
        try requireCondition(deletedRow.waitForExistence(timeout: 10), in: app, "刪除前費用項目清單沒有「包材費」")

        // When
        try lookupManagement.deleteItem(named: "包材費")

        // Then
        if !deletedRow.waitForDisappearance(timeout: 10) {
            failWithDiagnostics(in: app, "確認刪除後費用項目仍留在清單")
        }
        try requireCondition(lookupManagement.waitForRowCount(3), in: app, "確認刪除後清單列數不為 3")
        XCTAssertEqual(
            try requireValue(lookupManagement.itemCountHeaderLabel, in: app, "清單標題未出現"),
            "目前已建立 3 項",
            "確認刪除後標題筆數應為 3"
        )
    }

    // spectra-scenario: lookup-management / iOS swipe-to-delete is retained
    /// 驗證以滑動刪除並確認刪除沒有設定的訂單來源「代購社團」後，清單不再出現該名稱，且列數變為 3
    ///
    /// - Throws: 刪除前的訂單來源列不存在時丟出測試錯誤
    func testConfirmDelete_確認刪除訂單來源_清單移除該名稱() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.orderSources)
        let deletedRow = lookupManagement.itemRow(named: "代購社團")
        try requireCondition(deletedRow.waitForExistence(timeout: 10), in: app, "刪除前訂單來源清單沒有「代購社團」")

        // When
        try lookupManagement.deleteItem(named: "代購社團")

        // Then
        if !deletedRow.waitForDisappearance(timeout: 10) {
            failWithDiagnostics(in: app, "確認刪除後訂單來源仍留在清單")
        }
        try requireCondition(lookupManagement.waitForRowCount(3), in: app, "確認刪除後清單列數不為 3")
        XCTAssertEqual(
            try requireValue(lookupManagement.itemCountHeaderLabel, in: app, "清單標題未出現"),
            "目前已建立 3 項",
            "確認刪除後標題筆數應為 3"
        )
    }

    /// 驗證刪除付款方式先按取消時保留，再確認刪除後清單不再出現該名稱
    ///
    /// - Throws: 付款方式列或刪除確認未就緒時丟出測試錯誤
    func testConfirmDelete_刪除付款方式先取消再確認_確認後才移除() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.paymentMethods)
        let deletedRow = lookupManagement.itemRow(named: LookupSeedFixture.cardlessPaymentMethod)
        try lookupManagement.beginDeletion(named: LookupSeedFixture.cardlessPaymentMethod)

        // When
        try app.tapAlertButton(label: "取消")

        // Then
        XCTAssertTrue(app.waitForAlertDismissal(), "選取消後刪除確認未收回")
        XCTAssertTrue(deletedRow.exists, "選取消後付款方式應保留在清單")

        // When
        try lookupManagement.deleteItem(named: LookupSeedFixture.cardlessPaymentMethod)

        // Then
        if !deletedRow.waitForDisappearance(timeout: 10) {
            failWithDiagnostics(in: app, "確認刪除後付款方式仍留在清單")
        }
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /// 驗證刪除寫入失敗時，顯示「操作失敗」提示
    ///
    /// - Throws: 刪除確認流程未完成時丟出測試錯誤
    /// - Note: 失敗提示在刪除確認收回後才呈現，因此等提示出現後再比對內容
    func testConfirmDelete_刪除寫入失敗_顯示操作失敗提示() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly)
        options.shouldFailLookupWrites = true
        options.shouldKeepViewAnimations = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)

        // When
        try lookupManagement.beginAndConfirmDeletion(named: "生活雜貨")

        // Then
        try app.assertAlertMessage(contains: "操作失敗", timeout: 10)
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    // spectra-scenario: lookup-management / Dismissing a failure notice clears it
    /// 驗證刪除寫入失敗的提示按知道了後，原列保留且列數與標題筆數不變
    ///
    /// - Throws: 刪除失敗提示未呈現時丟出測試錯誤
    /// - Note: 關閉同次刪除失敗的提示後讀回清單，確認未成功的刪除沒有移除原項目
    func testTapAlertButton_刪除失敗提示按知道了_保留項目且筆數不變() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly)
        options.shouldFailLookupWrites = true
        options.shouldKeepViewAnimations = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.beginAndConfirmDeletion(named: "生活雜貨")
        try app.assertAlertMessage(contains: "操作失敗", timeout: 10)

        // When
        try app.tapAlertButton(label: "知道了")

        // Then
        if !app.waitForAlertDismissal() {
            failWithDiagnostics(in: app, "關閉刪除失敗提示後 alert 未收回")
        }
        let retainedRow = lookupManagement.itemRow(named: "生活雜貨")
        XCTAssertTrue(retainedRow.waitForExistence(timeout: 5), "刪除寫入失敗後清單應保留「生活雜貨」")
        XCTAssertFalse(lookupManagement.loadFailureMessage.exists, "刪除寫入失敗後不應留下主檔載入錯誤文字")
        try requireCondition(lookupManagement.waitForRowCount(4), in: app, "刪除寫入失敗後清單列數不為 4")
        XCTAssertEqual(
            try requireValue(lookupManagement.itemCountHeaderLabel, in: app, "清單標題未出現"),
            "目前已建立 4 項",
            "刪除寫入失敗後標題筆數應為 4"
        )
    }

    /// 驗證長按列開啟內容選單刪除且寫入失敗時，顯示「操作失敗」提示
    ///
    /// - Throws: 內容選單刪除或確認流程未完成時丟出測試錯誤
    /// - Note: 內容選單的刪除鈕維持 destructive 角色，失敗提示在刪除確認收回後才呈現
    func testConfirmDelete_長按選單刪除寫入失敗_顯示操作失敗提示() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly)
        options.shouldFailLookupWrites = true
        options.shouldKeepViewAnimations = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)

        // When
        try lookupManagement.beginAndConfirmDeletion(named: "生活雜貨", via: .contextMenu)

        // Then
        try app.assertAlertMessage(contains: "操作失敗", timeout: 10)
    }

    /// 驗證內容選單刪除寫入失敗的提示按知道了後，原列保留且列數與標題筆數不變
    ///
    /// - Throws: 內容選單刪除失敗提示未呈現時丟出測試錯誤
    func testTapAlertButton_長按選單刪除失敗提示按知道了_保留項目且筆數不變() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly)
        options.shouldFailLookupWrites = true
        options.shouldKeepViewAnimations = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.beginAndConfirmDeletion(named: "生活雜貨", via: .contextMenu)
        try app.assertAlertMessage(contains: "操作失敗", timeout: 10)

        // When
        try app.tapAlertButton(label: "知道了")

        // Then
        if !app.waitForAlertDismissal() {
            failWithDiagnostics(in: app, "關閉內容選單刪除失敗提示後 alert 未收回")
        }
        let retainedRow = lookupManagement.itemRow(named: "生活雜貨")
        XCTAssertTrue(retainedRow.waitForExistence(timeout: 5), "內容選單刪除寫入失敗後清單應保留「生活雜貨」")
        try requireCondition(lookupManagement.waitForRowCount(4), in: app, "內容選單刪除寫入失敗後清單列數不為 4")
        XCTAssertEqual(
            try requireValue(lookupManagement.itemCountHeaderLabel, in: app, "清單標題未出現"),
            "目前已建立 4 項",
            "內容選單刪除寫入失敗後標題筆數應為 4"
        )
    }

    /// 驗證「操作失敗」提示關閉後，再次刪除「服飾」時仍會呈現刪除確認框
    ///
    /// - Throws: 失敗提示未呈現，或刪除確認框未重新呈現時丟出測試錯誤
    /// - Note: 失敗提示與刪除確認分開呈現，收回失敗提示後之後的刪除確認仍須可以開啟
    func testDeleteButtonTapped_刪除失敗提示關閉後再刪除_重新呈現確認框() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly)
        options.shouldFailLookupWrites = true
        options.shouldKeepViewAnimations = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.beginAndConfirmDeletion(named: "生活雜貨")
        try app.assertAlertMessage(contains: "操作失敗", timeout: 10)
        try app.tapAlertButton(label: "知道了")
        try requireCondition(app.waitForAlertDismissal(), in: app, "關閉刪除失敗提示後 alert 未收回")

        // When
        try lookupManagement.beginDeletion(named: "服飾")

        // Then
        try requireCondition(app.hasAlert(), in: app, "關閉失敗提示後再刪除「服飾」，刪除確認框未呈現")
    }

    // spectra-scenario: lookup-management / A notice that arrives while a form is open appears after the form closes
    /// 驗證新增表單開著時刪除失敗，通知等表單關閉後才顯示一次，按知道了後仍能開啟刪除確認框
    ///
    /// - Throws: 主檔管理、新增表單、通知或後續刪除確認框未就緒時丟出測試錯誤
    /// - Note: 刪除在新增送出後才失敗，新增再晚幾秒失敗，表單因此留著
    func testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly, language: .traditionalChinese)
        options.shouldStaggerCategoryWriteFailures = true
        options.shouldKeepViewAnimations = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.deleteItem(named: "生活雜貨")
        try lookupManagement.addItem(named: "失敗類別")
        try requireCondition(
            lookupManagement.waitForFormProblem("新增失敗，請稍後再試。", timeout: 20),
            in: app,
            "新增寫入失敗後表單未顯示原因"
        )
        try requireCondition(
            !app.hasAlert(timeout: 0),
            in: app,
            "新增表單開著時不應呈現刪除失敗通知，文字為 \(lookupManagement.presentedAlertTexts)"
        )

        // When
        try lookupManagement.discardNameForm()

        // Then
        try app.assertAlertMessage(contains: "刪除失敗，請稍後再試。", timeout: 10)
        XCTAssertEqual(app.alerts.count, 1, "表單關閉後應只有一則刪除失敗通知")

        // When
        try app.tapAlertButton(label: "知道了")
        try requireCondition(app.waitForAlertDismissal(), in: app, "刪除失敗通知未關閉")
        try requireCondition(!app.hasAlert(timeout: 2), in: app, "通知關閉後不應再呈現第二則")
        try lookupManagement.beginDeletion(named: "服飾")

        // Then
        try app.assertAlertMessage(contains: "刪除項目")
        XCTAssertTrue(lookupManagement.itemRow(named: "生活雜貨").exists, "刪除寫入失敗後清單應保留「生活雜貨」")
    }

    /// 驗證滑動刪除後在確認對話框按取消，列仍保留且列數不變，且沒有嘗試寫入
    ///
    /// - Throws: 刪除確認對話框未出現或列數不符時丟出測試錯誤
    /// - Note: 寫入失敗旗標開啟，若取消後仍嘗試寫入會出現「操作失敗」提示
    func testTapAlertButton_刪除確認按取消_項目保留且筆數不變() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly)
        options.shouldFailLookupWrites = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.beginDeletion(named: "生活雜貨")
        try requireCondition(app.hasAlert(), in: app, "滑動刪除後未出現刪除確認對話框")

        // When
        try app.tapAlertButton(label: "取消")

        // Then
        if !app.waitForAlertDismissal() {
            failWithDiagnostics(in: app, "取消刪除後確認對話框未收回")
        }
        XCTAssertFalse(app.hasAlert(timeout: 3), "取消刪除後不應出現操作失敗提示")
        XCTAssertTrue(
            lookupManagement.itemRow(named: "生活雜貨").waitForExistence(timeout: 5),
            "取消刪除後清單應保留「生活雜貨」"
        )
        try requireCondition(lookupManagement.waitForRowCount(4), in: app, "取消刪除後清單列數不為 4")
        XCTAssertEqual(
            try requireValue(lookupManagement.itemCountHeaderLabel, in: app, "清單標題未出現"),
            "目前已建立 4 項",
            "取消刪除後標題筆數應為 4"
        )
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    // spectra-scenario: shared-presentation-store / A failed write on an open form
    /// 驗證新增「失敗類別」的寫入失敗時，表單留著輸入並顯示原因，沒有另外呈現提示
    ///
    /// - Throws: 新增流程未完成時丟出測試錯誤
    func testSaveButtonTapped_新增寫入失敗_表單保留輸入並顯示原因() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly)
        options.shouldFailLookupWrites = true
        options.shouldKeepViewAnimations = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)

        // When
        try lookupManagement.addItem(named: "失敗類別")

        // Then
        if !lookupManagement.waitForFormProblem("新增失敗，請稍後再試。") {
            failWithDiagnostics(in: app, "新增寫入失敗後表單未顯示原因")
        }
        XCTAssertEqual(lookupManagement.nameFieldValue(), "失敗類別", "新增寫入失敗後應保留輸入的名稱")
        XCTAssertFalse(app.hasAlert(timeout: 0), "原因已顯示在表單上，不應另外呈現提示")
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /// 驗證新增寫入失敗後捨棄表單，清單不出現「失敗類別」，且不留下載入錯誤文字
    ///
    /// - Throws: 表單未顯示原因或捨棄未完成時丟出測試錯誤
    func testDiscardChangesButtonTapped_新增寫入失敗後捨棄_清單不出現新名稱() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly)
        options.shouldFailLookupWrites = true
        options.shouldKeepViewAnimations = true
        let app = try launch(options)
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.addItem(named: "失敗類別")
        try requireCondition(
            lookupManagement.waitForFormProblem("新增失敗，請稍後再試。"),
            in: app,
            "新增寫入失敗後表單未顯示原因"
        )

        // When
        try lookupManagement.discardNameForm()

        // Then
        XCTAssertFalse(app.hasAlert(timeout: 2), "捨棄表單後不應再呈現新增失敗的提示")
        XCTAssertFalse(lookupManagement.itemRow(named: "失敗類別").exists, "寫入失敗後清單不應出現「失敗類別」")
        XCTAssertFalse(lookupManagement.loadFailureMessage.exists, "寫入失敗後不應留下主檔載入錯誤文字")
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /// 驗證進入類別管理頁時主檔首次載入失敗，頁面顯示載入錯誤文字
    ///
    /// - Throws: App 啟動或主檔管理頁未就緒時丟出測試錯誤
    func testOpen_首次載入失敗_顯示載入錯誤文字() throws {
        // Given
        let options = LaunchOptions(seed: .lookupsOnly, loadFailure: .lookups)
        let app = try launch(options)

        // When
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)

        // Then
        if !lookupManagement.loadFailureMessage.waitForExistence(timeout: 10) {
            failWithDiagnostics(in: app, "主檔首次載入失敗時未顯示錯誤文字")
        }
    }

    // spectra-scenario: navigation-path-integrity / Lookup management presents one sheet
    /// 驗證改名表單輸入後旋轉，再續輸入的草稿仍保留在同一欄，且旋轉前後只有一個 sheet
    ///
    /// - Throws: 改名表單未就緒、旋轉失敗或欄位失去焦點時丟出測試錯誤
    func testDraftName_改名表單轉向後續輸入_草稿保留且單層sheet() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.beginRename(from: "服飾")
        try lookupManagement.replaceName("衣著")

        // When
        try rotateToLandscape(app)

        // Then
        try requireCondition(lookupManagement.isNameFieldFocused(), in: app, "旋轉後改名欄失去鍵盤焦點")

        // When
        try lookupManagement.appendName("A")

        // Then
        let value = try requireValue(lookupManagement.nameFieldValue(), in: app, "旋轉後改名欄元素不存在")
        XCTAssertEqual(value, "衣著A", "旋轉後續輸入應寫回改名欄的草稿")
        XCTAssertEqual(lookupManagement.presentedSheetCount, 1, "旋轉不應疊出第二層 sheet")
    }

    /// 驗證新增表單有未儲存內容時按取消，顯示捨棄確認
    ///
    /// - Throws: 新增表單未就緒或捨棄確認未出現時丟出測試錯誤
    func testCancelButtonTapped_新增表單有未儲存內容_顯示捨棄確認() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.beginAddItem()
        try lookupManagement.replaceName("手作小物")

        // When
        try lookupManagement.tapNameCancel()

        // Then
        try requireCondition(app.hasAlert(), in: app, "有未儲存內容時按取消未顯示捨棄確認")
    }

    // spectra-scenario: ui-test-element-identity / A custom alert button is located by its identifier
    // spectra-scenario: navigation-path-integrity / Lookup management presents one sheet
    // spectra-scenario: ui-test-element-identity / Alert buttons are addressable
    /// 驗證新增表單有未儲存內容時，捨棄確認選繼續編輯後草稿保留且仍為單層 sheet
    ///
    /// - Throws: 新增表單或捨棄確認未就緒時丟出測試錯誤
    func testTapAlertButton_捨棄確認選繼續編輯_保留草稿且單層sheet() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.beginAddItem()
        try lookupManagement.replaceName("手作小物")
        try lookupManagement.tapNameCancel()
        try requireCondition(app.hasAlert(), in: app, "有未儲存內容時按取消未顯示捨棄確認")

        // When
        try app.tapAlertButton(BLAccessibilityID.LookupManagement.discardAlertKeepEditingButton)

        // Then
        XCTAssertEqual(lookupManagement.nameFieldValue(), "手作小物", "選擇繼續編輯後草稿應保留")
        XCTAssertEqual(lookupManagement.presentedSheetCount, 1, "繼續編輯後新增表單應仍是唯一的 sheet")
    }

    // spectra-scenario: ui-test-element-identity / Alert buttons are addressable
    /// 驗證新增表單有未儲存內容時確認捨棄，表單關閉且不新增任何項目
    ///
    /// - Throws: 新增表單或捨棄確認未就緒時丟出測試錯誤
    func testDiscardChangesButtonTapped_確認捨棄_關閉表單不新增項目() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.categories)
        try lookupManagement.beginAddItem()
        try lookupManagement.replaceName("手作小物")
        try lookupManagement.tapNameCancel()
        try requireCondition(app.hasAlert(timeout: 10), in: app, "有未儲存內容時按取消未顯示捨棄確認")
        try requireCondition(lookupManagement.presentedSheetCount == 1, in: app, "捨棄前名稱表單未呈現")

        // When
        try app.tapAlertButton(BLAccessibilityID.LookupManagement.discardAlertDiscardButton)

        // Then
        if !lookupManagement.nameEditorRoot.waitForNonExistence(timeout: 10) {
            failWithDiagnostics(in: app, "確認捨棄後新增表單未關閉")
        }
        XCTAssertFalse(lookupManagement.itemRow(named: "手作小物").exists, "捨棄後清單不應新增「手作小物」")
    }

    // spectra-scenario: ui-test-element-identity / A payment method category is read from the row's value
    // spectra-scenario: ui-test-element-identity / Merged row exposes its key value
    /// 驗證付款方式「信用卡」開啟銀行匯款旗標並儲存後，該列的 accessibility value 整個等於「銀行匯款」
    ///
    /// - Throws: 付款方式管理頁或編輯表單未就緒，或旗標切換、儲存未完成時丟出測試錯誤
    func testSaveButtonTapped_信用卡開啟銀行匯款旗標_列的分類值為銀行匯款() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let lookupManagement = try LookupManagementScreen(app: app).open(.paymentMethods)
        let paymentMethodName = LookupSeedFixture.creditCardPaymentMethod
        let editor = try lookupManagement.openPaymentMethodEditor(named: paymentMethodName)

        // When
        try editor.toggleBankTransfer()
        try editor.tapSave()

        // Then
        _ = Polling().wait(timeout: 10) {
            lookupManagement.paymentMethodClassification(named: paymentMethodName) == "銀行匯款"
        }
        XCTAssertEqual(
            lookupManagement.paymentMethodClassification(named: paymentMethodName),
            "銀行匯款",
            "儲存後「信用卡」列的分類值應整個等於「銀行匯款」"
        )
    }
}
