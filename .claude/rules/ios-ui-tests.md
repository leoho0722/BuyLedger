---
paths:
  - "apps/ios/BuyLedgerUITests/**"
  - "apps/ios/BuyLedger/App/Testing/**"
  - "apps/ios/BuyLedgerTests/Guards/UITestConvention/**"
---

# iOS UI 自動化測試 (XCUITest)

`BuyLedgerUITests` 共用 `Support/`、Page Object (`Screens/`) 與 `App/Testing/` 的啟動掛鉤；執行方式、測試計畫與雜訊判讀見 `apps/ios/CLAUDE.md` 的「建置與開發指令」。

- **`BuyLedgerUITests` target 不能 `import Testing` (建置錯誤 `_Testing_Unavailable`)**：UI target 內不啟動 App 的純值自檢 (如 `AdaptiveLayoutCheckCounterexampleTests`) 也用 XCTest。
- **只存在於單一版面的功能，測試以 compact／regular 版面明確宣告適用範圍，不判斷裝置是 iPhone 或 iPad**：測試方法 `throws`，到達判斷版面所需的畫面後立刻宣告 `XCTSkipUnless`，再接其他 Given 步驟；要轉向後才能判斷的，轉向後立刻宣告。skip 條件只能是版面，不得因元素找不到或其他狀態而 skip；skip 訊息寫明版面限制。
    - 根導覽專屬案例：`launch` 後即可用 `try AppNavigator(app: app).rootLayout()` 取得 `RootLayout` (`.regular` 或 `.compact`)；側邊欄或頂部分頁列為 `.regular`，底部分頁列為 `.compact`，判不出來時失敗。
    - 訂單功能專屬案例：先 `try OrdersScreen(app: app).open()` 切到訂單分頁，再以 `try ordersLayout(in: app)` (`XCTestCase+PlatformScope.swift`) 取得 `ListDetailLayout` (`.regular` 為並排、`.compact` 為收合)；在訂單前景之前判斷會因無法辨識 Orders 前景欄位而失敗。
    - 更多功能專屬案例：先 `try RootNavigationScreen(app: app).goToMore()` 切到更多分頁並等入口清單就緒，再以 `try moreLayout(in: app)` 判斷 (依入口清單與目前工具是否並排)，不以 `rootLayout()` 代替：根導覽與功能內的分欄各自決定。

## 定位與 identifier

identifier 的定位原則、常數的定義形式與命名、App 端掛載位置 (兩端共用) 見 `ios-accessibility-identifiers.md`；本節只收 XCUITest 端的查詢規則。

- **合併朗讀的列在 XCUITest 歸為 `staticText`**，查詢用 `app.descendants(matching: .any)[id]`，不用 `otherElements`。
- **系統控制項掛不上 identifier 時，以位置或文字定位的例外收在 `Support/` 的共用 helper 或單一 Page Object 內，測試檔不直接查詢；其餘仍以 identifier 定位**：返回鍵、搜尋欄、注音鍵盤、alert、`Menu`、`Picker`、導覽列標題與根分頁都已有 helper，新增例外前先查 `Support/`。
    - 會操作的例外 (點擊、輸入、捲動、收鍵盤) 連同定位收在 helper 或單一 Page Object，依位置時的順序來自 App 端列舉、或以系統控制項消失與否確認結果，也屬此類；只讀量測或比對的例外收在共用 helper，不做操作。
    - 系統返回鍵帶語言無關的 identifier `BackButton` (`SystemAccessibilityID.backButton`)。
    - alert 按鈕：能自掛 identifier 的自訂 `.alert` 用 `tapAlertButton(_:)` 依 identifier 點擊；沒有掛 identifier 的確認框、提示與系統 alert 用 `tapAlertButton(label:)` 依按鈕文字點擊 (計畫已鎖語言)。
    - iPadOS 27 的 `Menu` 內 `Picker(.inline)` 選項帶不出 identifier，`tapMenuItem` 的呼叫端傳可見標籤作回退 (計畫已鎖語言)。
    - 判斷導覽列標題是否可見用 `isNavigationBarTitleVisible(_:)`，不以導覽列的 identifier 判定：搜尋結束後大標題可能變空白，導覽列的 identifier 仍是標題，無法分辨。要量某一欄導覽列的框線時，以框線或 `app.navigationBars.matching(identifier:)` 挑出該導覽列，屬系統容器查詢，可留在測試檔。
    - 以執行期 ID 為鍵的列 (`BLAccessibilityID` 的 `row` 系列) 以 identifier 前綴加名稱 (`BEGINSWITH`) 定位，不以顯示文字比對。
- **查系統容器是否存在與量框線不算受控例外，允許留在測試檔**：alert 是否呈現、鍵盤、視窗、分頁列、狀態列與導覽列的框線。量測容器與保留區時以 `app.windows.firstMatch`、`app.tabBars.firstMatch`、`app.statusBars.firstMatch` 取框線，不用它們切換分頁；狀態列可能被系統隱藏 (如 iPhone 橫向)，不存在時不納入保留區，存在卻取不到框線就失敗。
- **sheet 層數以 Page Object 計數自己的根 identifier**：SwiftUI sheet 不在 `app.sheets` 內。`LookupManagementScreen.presentedSheetCount` 計名稱表單根，`OrderEditScreen.presentedRootCount` 計訂單編輯根；sheet 內的元素仍以 identifier 定位。
- **push 目的地的返回鍵在 iPad 要 scope 到目的地那條導覽列**：`app.navigationBars.buttons.firstMatch` 可能點到側邊欄的鈕而關掉整個 sheet，改用 `tapBackButton(inNavigationBarContaining:)`。
- **sheet 疊在有搜尋欄的畫面上時，`app.searchFields.firstMatch` 會取到底層那一個**：iPad 的側邊欄版面讓底層 Orders 搜尋欄排在前面，iPhone 恰好順序相反所以不會中；改用 `app.hittableSearchField()` 取第一個可互動的，取不到就 `stopWithDiagnostics`。同型陷阱也適用於其他在 sheet 內重複出現的系統元件。

## 失敗與停止

- **會讓測試失敗的函式只有一種契約**：`UITestError.stopped(message:)` 是停止訊號，丟出前失敗已記錄，接住後繼續不會撤銷失敗，因此測試與 helper 都不接住它來繼續 (預期失敗的區塊除外)。
    - Support 與 Page Object 中會讓測試失敗的函式標 `throws(UITestError)`，帶 `file: StaticString = #filePath, line: UInt = #line` 並往下傳，失敗位置指向測試裡的呼叫行；呼叫端寫 `try screen.tapEdit()`，不再包一層 `requireCondition`。
    - 唯一的丟錯出口是 `XCUIApplication.stopWithDiagnostics(_:file:line:)`，附截圖與可及性樹後丟出；`requireCondition(_:in:_:)` 與 `requireValue(_:in:_:)` 以它實作。Support 與 Page Object 只經它記錄失敗，不直接呼叫 `failWithDiagnostics` (兩個 Diagnostics 檔除外，由 `UITestConventionScanTests` 的失敗出口規則守住)。
    - 有備援路徑的 helper (`tapMenuItem` 先 identifier 後標籤、`tapRootTab` 先分頁列後側邊欄、`dismissNumericKeyboard` 分段) 先以不會失敗的 `wait*`、`has…(timeout:)` 或純查詢述詞試各個備援，最後一個也不成立才 `stopWithDiagnostics`。可忽略的收尾動作改用不會失敗的等待，不以 `try?` 或 `do`／`catch` 吞掉停止訊號。
    - 版面判定回傳列舉，判不出來時失敗，不回傳 `nil` (`rootLayout()`、`ordersLayout(in:)`、`moreLayout(in:)`)；測試自己比對值後宣告 skip。
    - 函式依形狀分五種，規則依形狀：
        - **會失敗的動作**：`throws(UITestError)`，帶 `file`、`line`。點擊、輸入、捲動、`reveal…` 露出動作，以及回傳列舉的版面判定 (如 `rootLayout()`) 都屬此類。
        - **`wait*`**：回傳 `Bool`，不加 `@discardableResult`，逾時回傳 `false` 且不失敗，呼叫端必須處理結果；kit `coding-style.md`「對齊系統 API」的例外只限鏡像系統 API 的方法，套用到自訂的 `wait*` 是本專案的解讀 (比照 `waitForExistence(timeout:)`)，丟棄結果時編譯器會警告。
        - **純查詢**：`is`／`has`／`contains` 開頭的述詞與屬性，不等待、不失敗、不做動作。
        - **等待型述詞**：`has…(timeout:)`，逾時內成立回傳 `true`，立即判斷傳 `timeout: 0`，語意同 `waitForExistence`。省略 `timeout` 時會以預設逾時等待，寫立即判斷時必須明確傳 `0`。
        - **狀態讀取**：`is…(file:line:) throws(UITestError)`，必要元素不存在即失敗，存在時回傳狀態。
    - 述詞 (純查詢、等待型述詞、狀態讀取) 都不做捲動或點擊；需要先露出的，由呼叫端在 Given 或 When 呼叫 `reveal…`。
    - 讀值與框線查詢回傳 Optional，區分「不存在」與「空值」。
- **UI 測試型別繼承 `BLUITestCase`，啟動一律經 `launch(_:)`**，取代 kit 的 `launchApp()`：`BLUITestCase` 設定 `continueAfterFailure = false`，讓失敗在第一個失敗點停止，單次記錄依賴它；會失敗的 helper 只在 `BLUITestCase` 子類別使用。
    - `LaunchPerformanceTests` 與 `AdaptiveLayoutCheckCounterexampleTests` 不繼承它，也不呼叫這些 helper。
    - `LaunchPerformanceTests` 不經 `BLUITestCase.launch(_:)` 啟動：它量測正式冷啟動路徑，帶 `-BLUITest` 會改量 harness 路徑，這是唯一的啟動例外；它以 `-settings.telemetryConsent denied` 指定偏好，才不會停在同意頁。
- **預期失敗的區塊**：區塊前設 `continueAfterFailure = true`，在 `XCTExpectFailure(strict: true)` 內以 `do`／`catch` 接住停止訊號，`issueMatcher` 比對診斷訊息，區塊後設回 `false`。`catch` 只接住這個區塊的停止訊號，接住後接著執行 Then。
- **測試的 Given 與 When 以 `try requireCondition`／`try requireValue` 建立前置，不用 `XCTAssert*`**：Then 只放斷言，`XCTAssert*` 與需要截圖及可及性樹時的 `failWithDiagnostics(in:_:)` 都放在 Then。Then 內不夾帶動作，動作移到 When 或 Given 的收尾。
- **`Polling().wait` 的條件 closure 不丟錯**：要丟錯的量測在 closure 外側記下錯誤，輪詢結束後再丟出。

## 進入畫面與 helper 放置

- **根導覽可抵達的畫面提供 instance `open(file:line:)`** (Page Object 形狀依 kit)：簽章為 `throws(UITestError) -> Self`，切到目的地並等前景就緒 (載入中、內容、空狀態、載入失敗或已推入的詳情) 才回傳。需要內容的測試再 `try requireCondition(screen.waitUntilReady(), in: app, "...")`；`waitUntilReady` 只等根 identifier，不等內容。
    - 前景就緒判定選固定在畫面上方的元素 (參考 `QuoteScreen.open()` 以幣別選擇鈕判定)：內容下方的卡片在英文或較大字級下可能被推到分頁列後方，就緒判定會失敗。
    - 需要對象參數的畫面多一個參數，如 `try LookupManagementScreen(app: app).open(.categories)`。
    - 由其他畫面呈現或推入的畫面，由呈現它的 Page Object 動作在新畫面就緒後回傳，如 `OrdersScreen.tapAddOrder(file:line:)` 回傳 `OrderEditScreen`、`CampaignsScreen.openDetail(campaignID:file:line:)`、`OptionPickerScreen.tapAdd(file:line:)` 回傳 `OrderEditAddOptionScreen`、`OptionPickerScreen.tapAddPaymentMethod(file:line:)` 回傳 `PaymentMethodEditorScreen`、`OrdersScreen.openAISummary(file:line:)` 回傳 `AISummaryScreen`。
    - 動作可能呈現 alert 或畫面時，依結果拆成兩個動作：以 alert 結束的保留原名 (`OrdersScreen.tapAISummary` 在 AI 未開啟時呈現提示 alert)，回傳畫面的另取 `open…`／`tapAdd…` 名稱，讓每個函式的結果只有一種。
    - `RootNavigationScreen.goTo*` 只給各 Page Object 的 `open()` 內部，以及受測對象就是根導覽的測試使用 (切換根分頁本身、「更多」入口清單)；其他測試進畫面一律用 `try <Screen>(app: app).open()`。
    - 測試只有在畫面沒有 Page Object 時才直接以 identifier 查詢 App 元素；有 Page Object 的畫面一律經它。測試裡重寫導覽的本地 helper 改呼叫進入點後刪除；只串接 Page Object 呼叫的多步前置可留作該測試型別的 private 成員。
- **導覽只放 Page Object**；`XCTestCase` extension 放需要 `XCTestCase` 的 `require*`、共用斷言、版面判定與轉向，`<TypeUnderTest>TestSupport.swift` 只放該資料夾專用、不查詢畫面的斷言與固定值；會查詢畫面或截圖的共用斷言，各畫面通用的寫在 `XCTestCase` extension，針對特定版面或對象的整組斷言寫成持有 `app` 的 struct (如 `OrdersRegularColumnVerifier`)；只比對傳入的值、失敗時才附診斷截圖的斷言不算查詢畫面。
- **共用 helper 依使用範圍放置**：只有一個測試資料夾使用的 `<TypeUnderTest>TestSupport.swift` 放該資料夾，跨資料夾共用的放 `Support/` 或 Page Object；持有 `app` 的 struct 一律放 `Support/`，命名守門只允許 `Tests/` 下有 `*UITests.swift` 與 `*TestSupport.swift`。`<TypeUnderTest>TestSupport.swift` 的斷言與 Support 相同，失敗時經 `stopWithDiagnostics` 丟錯 (如 `Tests/Orders/Filters/OrdersUITestSupport.swift`)。
    - 放置規則以本條為準，不寫進 spec。
- **helper 與固定值寫成 `struct` 與 instance 成員，只有固定幾個值的寫成 `enum`**，例如 `LaunchOptions.LoadFailure`；`static` 的條件和正式程式碼相同，見 `apps/ios/CLAUDE.md`「ios-dev-kit 的適用範圍」，多個型別共用的種子編號與系統識別碼 (`LookupSeedFixture`、`SystemAccessibilityID`) 才是沒有 case 的 `enum` 加 `static let`。

## 命名與測試結構

- **類別與檔名依 kit 命名**：`<Screen>UITests`；同一畫面有多個測試型別時用 `<Screen><行為>UITests`；流程跨越根目的地的歸 `RootNavigation<行為>UITests`；不用 `SmokeTests` 後綴，冒煙類別同樣以受測對象命名 (如 `RootNavigationLaunchUITests`)。一個型別涵蓋多個畫面時依畫面拆型別，拆出的檔留在原資料夾。
    - 沒有 Page Object 的受測對象 (「更多」入口清單、App 啟動、UI 測試 harness) 以受測對象命名：「更多」入口清單屬根導覽，歸 `RootNavigation<行為>UITests`。
    - 保留原名：`LaunchPerformanceTests` (kit 的 `<TypeUnderTest>PerformanceTests`)、`AdaptiveLayoutCheckCounterexampleTests` (不啟動 App 的純值檢查)。
- **方法依 kit 命名為 `test<Member>_<情境>_<預期>`**，後兩段用正體中文；`<Member>` 首字大寫，縮寫照來源名稱的寫法 (如 `testAISummaryTapped_`)，來源以小寫的兩個字母縮寫開頭時兩個字母都大寫 (如 `aiKeySource` 寫成 `testAIKeySource_`)。`<Member>` 依序取：
    - 共用 Store 的意圖名稱 (如 `testSearchTextChanged_`)，含 alert 上執行動作的按鈕送出的意圖；輸入、焦點、`Picker` 選取這類綁定不算；畫面出現 (`ScreenAppeared`) 也不算，進入畫面取 `open`。
    - 沒有對應意圖的 (綁定、版面量測、轉向、系統手勢) 取 Page Object 方法名，再沒有才取 Support 方法名；alert 上只關閉提示、維持原狀的按鈕 (取消、知道了、繼續編輯) 不論有沒有意圖都取 `tapAlertButton`。
    - 旅程測試取旅程中重複的操作 (如 `testTabSelected_`)，沒有時取連續性主體 (如 `testDraft_`)。
- **Given／When／Then**：
    - 前提型多組 When／Then 把前面幾組改寫成 Given；可拆型拆成各自的測試，名稱各自描述行為。
    - **旅程測試允許多組 When／Then**：後一組 When 承接前一組留下的狀態，拆開會失去連續性；每組 When 配自己的 Then，預期值仍寫字面值。kit 原文「一個測試只允許一組 When／Then」在此例外。

## 預期值

- **預期值以鎖定語言 (zh-Hant／TW) 的字面值比對**：定位到之後的內容比對，預期值寫字面值，不從 production 格式化程式推導。
    - 例外：App 端已把測試要驗的狀態放進合併列的 `accessibilityValue` (幣別列、付款方式列、訂單詳情根)，測試讀整個值比對，不在 label 裡找子字串。

## 資料與相依

- **UI 測試以 `-BLUITest` 加一組 `-BLUITest<名稱>` 啟動參數指定資料與情境**，不用 kit 的 `-uiTesting` 加 `launchEnvironment["UITEST_SCENARIO"]`：參數由 `LaunchOptions` 組出、App 端 `BLUITestConfiguration` 解析，沒有 `-BLUITest` 時整套測試掛鉤都不生效。
    - 新增情境時在 `LaunchOptions` 與 `BLUITestConfiguration` 各加對應欄位，不改走環境變數；載入失敗與驗證情境的新值另要列進 App 端型別的 `all`，漏列時 App 只印警告並當成沒有指定。
    - UIKit 本身認得的系統參數只加在 `LaunchOptions`，不經 `BLUITestConfiguration`：驗證輔助字級用 `LaunchOptions.contentSizeCategory`，序列化為 `-UIPreferredContentSizeCategoryName` (參考 `OrdersRegularAccessibilitySizeUITests`)。
    - 正式啟動與 UI 測試走相同的組裝步驟，只有 `AppPlatform` 不同：固定時間、固定識別碼與外部服務的替身寫在 `AppPlatform(configuration:)`，測試的 container (in-memory 或 persistent) 與啟動掛鉤寫在 `BLUITestHarness`，由 `AppLaunchConfigurator` 呼叫；整套 harness 以 `#if DEBUG` 圈住。
      - 訂單、開團與主檔的讀取失敗寫在 `BLUITestLedgerQueryFault`，寫入失敗寫在 `BLUITestLedgerWriteFault`；幣別清單與匯率的失敗寫在 `AppPlatform(configuration:)` 的替身，AI 模型選單的失敗寫在 `BackendClient(configuration:credentialRequests:)`。
      - 帳本的失敗要在建立任何 Store 之前以 `injectLedgerFaultsIfNeeded(into:)` 放進共用物件：查詢建立之後不再改變讀取的方式。
      - `BuyLedgerDatabase` 的 `resolveStoreDirectory` 如實傳入：in-memory 傳 `nil`，persistent 傳回傳 store 所在目錄的 closure，不一律標成 in-memory。
      - 測試預設把種子資料直接寫進共用資料庫，不開啟 SwiftData (被開啟時 App 直接終止)。只有驗證匯入、切換或復原的測試帶 `-BLUITestMigration switched` (種子先寫進 SwiftData，啟動時匯入並切換)，驗證沒有完成切換時的阻擋畫面帶 `notSwitched`，驗證第一次安裝的正式流程帶 `newInstallation` (沒有種子)。
      - 驗證共用資料庫不能使用時的畫面，先以檔案資料庫與 `switched` 啟動一次，再以 `LaunchOptions.shouldDamageSharedDatabase` 重新啟動 (參考 `LaunchRecoveryUITests`)。
- **測試前以 `LaunchOptions` 指定 seed profile 與語言**：模擬器首次啟動是空狀態。
    - UI 測試預設記為不同意收集紀錄，直接進入主內容；要驗證同意頁時指定 `LaunchOptions.showsTelemetryConsent`，重新啟動時沿用上一次的選擇 (參考 `TelemetryConsentUITests`)。
- **外部相依一律走 test double**：`PhotoService`／`CalendarReminderService`／`ExchangeRateService` 在 UI 測試模式換成不開系統彈窗、不打網路的替身。
    - AI 憑證與模型選單由 `BackendClient(configuration:credentialRequests:)` 以後端的格式回傳，憑證同樣加密：測試走正式的取得與解封流程，不另外替換 `SharedBackendAIProvider`。憑證被拒絕後換新由 `shared/` 的測試涵蓋，UI 測試沒有這個情境。
- **延遲讀取秒數由 `LaunchOptions.readDelaySeconds` 傳給 App**：預設 8 秒，只在 `ordersDelayed`、`ordersFirstReadOnly`、`exchangeRatesDelayed` 載入失敗時以 `-BLUITestReadDelaySeconds` 帶入；失敗等待的逾時由 `LaunchOptions.delayedReadFailureTimeout` 推導，不在各測試自行加餘裕。
    - `ordersFirstReadOnly` 只延遲會失敗的那一次，重試不等待。總覽的共用 Store 在啟動時就開始讀取，要在其他畫面看到這次失敗時，把秒數調到足以先開啟那個畫面。
- **UI 測試模式關閉 UIView 動畫，App 與 harness 都不重新開啟；驗證呈現競態的測試以 `LaunchOptions.shouldKeepViewAnimations` 保留動畫**：iPad 模擬器上轉向、鍵盤輸入或搜尋欄切換之後，同一個 App 程序可能每次等閒置都等滿 60 秒 (log 出現 `App animations complete notification not received`)，直到 App 被終止；關閉動畫後不再出現。
    - 驗證「sheet、確認框或提示關閉之後接著呈現提示或確認框」的測試要帶 `shouldKeepViewAnimations`：這類競態只發生在關閉動畫期間，沒有動畫時測試偵測不到 (參考 `LookupManagementUITests` 的刪除寫入失敗案例)。
    - 等框線穩定、鍵盤就位、等視窗轉向等 helper 照常保留：保留動畫的測試仍需要它們，也是日後移除這個設定的前提。
    - UI 測試不驗證動畫本身 (時長、減少動態效果的替代動畫)，這類行為改由單元測試或正式模式、實機確認。
    - 判讀：未保留動畫的測試再出現這段訊息時，先確認 harness 的設定仍在；設定仍在，或訊息出現在保留動畫的測試，就記錄觸發前的步驟並回報，不自行改 helper 或 App。
- **找不到 App 元素一律失敗並附截圖與可及性樹，不用 `XCTSkip` 掩蓋**：`XCTSkip` 只留給真正的外部環境差異 (如系統文字選單)，並寫明原因。
    - iPadOS 數字 Popover 的關閉區域會攔截再次點同一欄位的點擊：驗證再次點擊的測試在 Popover 呈現時可明確 skip，並寫明原因。
- **版面差異由 `AppNavigator` 吸收** (判定與點選方式見 `rootLayout()`、`tapRootTab` 的 doc comment)：compact 含 iPhone 任何方向與 iPad 窄視窗。
    - 需要單獨叫出側邊欄時用 `revealSidebarIfCollapsed()`；分頁列溢出時它不可用，因為它要求五個根分頁同時可見。
    - 走位置順序退回時會輸出 `[BLUITest] root tab fallback used`，懷疑根分頁 identifier 失效時以此標記確認。
    - 根分頁列在直向且英文語系可能溢出，More 被收進系統「下一頁」箭頭 (該按鈕無 identifier、標籤隨語言變)。切根分頁只走 `AppNavigator` 或 `RootNavigationScreen`，不直接點分頁列或「下一頁」。
- **欄位歸屬以 `Support/XCTestCase+HorizontalBounds.swift` 取得的 frame 比對**：iPadOS 26 的內容會延伸到浮動側邊欄底下，捲動容器 (如 `Orders.listRoot`) 的左緣是 0，不能當欄位的左界；改用側邊欄右緣或畫面內可見的列當左界。
    - iPadOS 27 的詳情欄 (根容器、空狀態容器與導覽列) 會延伸到清單欄底下，框線從清單欄左緣起：詳情欄位置改用內容錨點 (`XCTestCase+PlatformScope.swift` 的詳情框量測)，導覽列以右緣超出清單欄判定為詳情欄。
    - 量欄寬時以左右內距相同的列推算 (`2 × (捲動容器右緣 − 列中心)`)；欄寬隨量到的視窗座標更新，斷言前在逾時內重量。

## 輸入、捲動與鍵盤

- **表單下半的數字欄在其他文字欄輸入前先填**：別欄鍵盤升起後會蓋住它而聚焦失敗；被捲走時 `swipeDown` 回頂端再輸入。
    - 收數字鍵盤一律走共用 helper `XCUIElement.dismissNumericKeyboard`，`OrderEditScreen.dismissChargedAmountKeyboard` 亦經它，測試碼不自行點完成鍵。
    - 共用 helper 不得改按系統收鍵盤鍵、送 return、依裝置或系統版本分支，或以 `XCTSkip` 掩蓋；只有專門測試外部限制時才可明確 skip。
- **只差幾點露出底緣的欄位用 `XCUIApplication.waitUntilHittableByGentleDrag(_:within:)`，不用整頁 `swipeUp`**：整頁 swipe 帶慣性，會把目標衝出螢幕；這個 helper 以小幅、無慣性的拖曳捲進可點位置，回傳目標是否可點。
    - 此 helper 要求目標已在可及性樹上；離屏未渲染的惰性列走下一條。
- **惰性容器與 Form 的離屏 cell 可能存在但 frame 無效，直接查 `isHittable` 會讓 XCTest 記錄失敗**：透過 `Support/XCUIElement+Waiting.swift` 的 `isHittableOnScreen` 先排除不存在、座標非有限值或空 frame 的元素，再查可點性；等待用 `waitUntilHittable`，不能只以 `exists` 判斷已完成排版。
    - 查詢對到多個元素時 (如 identifier 擴散到圖表內的文字) 讀 `frame` 也會記錄失敗，`isHittableOnScreen` 以 `firstMatch` 判斷；新增讀 `frame` 的 helper 比照處理。
    - 目標不可點時由 `XCUIApplication+Scrolling.swift` 的 helper 捲動後再等，不用 `isHittable` 述詞輪詢，避免 XCTest 先記錄失敗而走不到捲動備援。
    - 水平 `ScrollView` 內的照片縮圖列相同。
- **`Form` 內的 `Toggle` 要點內層 `switches.firstMatch`，不點外層開關元素**：外層元素涵蓋整列，點它的中心會落在標題文字上而不切換 (參考 `CampaignEditScreen.toggleReminder`、`CampaignDetailScreen.toggleUnpaidOnly`)。
    - 切換後以開關的 `value` 或切換造成的畫面變化斷言，否則沒切到也會假通過。
- **List 惰性建立：sheet 停在 medium 高度或清單較長時，可視區外的列與組標題不在可及性樹上**：讀值或點擊前先捲動露出，以格子位置簽章不再變化判斷到底再換方向，不用固定次數盲滑 (參考 `XCUIApplication.reveal`)。
    - sheet 內往上找不用 `swipeDown()`：清單到頂端時帶慣性的下滑會把沒有未套用變更的 sheet 拉掉，改用 `press(forDuration:thenDragTo:withVelocity:thenHoldForDuration:)` 慢速輕拖並停住再放開。
- **`swipeUp`／`swipeDown` 帶慣性，捲動後要點擊的元素先等 `frame` 連續兩次相同**：清單減速中點下去只會停住捲動、不會觸發按鈕 (參考 `XCUIElement.waitUntilStableAndHittable`)。
- **iPhone 模擬器第一鍵盤是注音，整段 `typeText` 含連續數字時第二個數字起會打成注音符號**：打完一個數字鍵盤就切回注音面板；含數字的文字逐字呼叫 `typeText` (參考 `XCUIApplication.typeSearchText`)。iPad 注音鍵盤有數字列，不會重現。
    - 逐字輸入也才抓得到「輸入一個字後失焦」這類缺陷：整段 `typeText` 會在畫面重繪前打完。
- **`scrollDismissesKeyboard(.interactively)` 無法以 XCUITest 合成手勢觸發，不寫 UI 測試守它 (產品端仍保留)**：`OrderEditKeyboardDismissUITests` 只覆蓋 return 鍵與數字鍵盤完成鍵兩條路徑。
- **iPadOS 27 的數字鍵盤可能是浮動面板，或貼在欄位旁的 Popover，兩者都沒有工具列完成鍵**：收數字鍵盤一律走 `dismissNumericKeyboard`，依畫面元素分流，不依裝置或系統版本。
    - 模擬器處於硬體鍵盤狀態時軟體鍵盤不出現，數字欄會被判成浮動面板，失敗訊息為「數字鍵盤未呈現，無法收起」、「數字鍵盤或 Popover 未能收起 (呈現方式：浮動數字面板)」或「點欄位左側後，未取得鍵盤焦點或鍵盤與數字 Popover 框線未穩定」：屬環境狀態，不改 helper 也不改 App，處理步驟見 `apps/ios/README.md`「Troubleshooting」的「模擬器硬體鍵盤狀態」。
- **輸入 helper 依賴 App 的聚焦行為**：App 保證數字欄焦點由無到有時清空草稿、文字欄聚焦時游標在尾端；改這兩項行為會讓 `clearAndType`／`appendText` 失準 (兩者的行為見 doc comment)。
    - 接續輸入用 `appendText`，不用「點欄位再 `typeText`」：已聚焦時再次點擊會把游標移到點擊位置，可能把文字插進中間。
    - 驗證聚焦落點的測試例外：用 `tapLeftToFocus` 點欄位左側再 `typeText`，不經這兩個 helper，游標沒放到尾端時字才會插在前面，測試才守得住。
    - 搜尋欄清空用內建清除鈕，不送刪除鍵；聚焦中再次點擊會移動游標，清空後需確認焦點仍在該欄。
- **表單 sheet 會隨鍵盤升起整個上移，鍵盤也常在打字後才升起**：點擊與輸入走 `tapAfterWaiting`、`clearAndType`／`appendText`、`tapAlertButton` 等會等框線穩定的 helper (等待細節見各自的 doc comment)。
    - 只用座標或快取 frame 的點擊不經此等待，要自行處理。

## 轉向測試

- **轉向類測試的預期值取自直向的版面判定，斷言的是「轉向前後版面不變」**：這只適用直向與橫向同一版面的測試裝置 (iPhone 17、iPad Air)；換到直向收合、橫向並排的裝置時，要改成依版面寫字面值並宣告 skip。
- **轉向測試 (`XCUIDevice.shared.orientation`) 一律經轉向 helper**：setter 只設定裝置方向，不等介面轉完就斷言，會在直向取得 compact 版面而誤判通過；改用 `Support/XCTestCase+Orientation.swift` 的 `rotateToLandscape`，轉回直向用 `rotateToPortrait`，兩者都會等視窗方向確定才返回。
- **橫向時 `XCTAttachment(screenshot:)` 的截圖只擷取到部分畫面**：判讀版面以可見部分為準，不因看不到右側元素就判定版面錯誤；需要完整畫面時另以 `mobilebuildmcp ui-automation screenshot` 取得。

## 常駐掃描守門

`BuyLedgerTests/Guards/UITestConvention/` 的 `UITestConventionScanTests` 以原始碼掃描守門三條：測試檔檔名 (`*UITests.swift` 或 `*TestSupport.swift`)、`@discardableResult` 回傳 `Bool` 與非拋錯失敗出口 (後兩條的規則見「失敗與停止」)；違規時回報「相對路徑:行號」與說明，新增檔名例外時寫進 `UITestConventionScanner` 的例外清單並附理由。
