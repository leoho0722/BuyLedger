---
paths:
  - "apps/ios/BuyLedgerTests/**"
---

# iOS 單元測試

- **單元測試的資料夾鏡像正式程式碼到 Feature 層** (`Core/<能力>/`、`Shared/<模組>/`、`App/Testing/` 同樣鏡像)：原始碼掃描與守門測試放 `Guards/`，snapshot 測試放 `SnapshotTests/`，財務公式與帳本 checksum 的跨平台對照測試與其支援型別放 `Parity/` (匯率、幣別清單、AI 憑證、AI 摘要的失敗分類、偏好、AI 供應商目錄與顯示格式的案例放 `Parity/Platform/`)，從 Swift 呼叫共用 Kotlin 模組的測試放 `SharedBridge/`。
- **Guards 子資料夾之間共用的掃描型別放 `Guards/Scanning/`**：Guards 的掃描 helper 被多個型別使用時才依職責獨立成型別 (如 `LayerBoundaryScanner`)，只給一個測試型別用的寫成該測試型別的 `private` 成員；都不併進 TestSupport。
- **測試工具寫成 `struct` 與 instance 成員，`TestSupport` 也一樣**，不依 kit 寫成沒有 case 的 `enum`；`static` 的條件和正式程式碼相同，見 `apps/ios/CLAUDE.md`「ios-dev-kit 的適用範圍」。
    - 只有固定幾個值的型別寫成 `enum`，不寫成帶 `static let` 的 `struct`：清單由 `CaseIterable` 產生，新增一個值時掃描與參數化測試不會漏掉它；參數化測試的情境 `struct` 不在此限，見下一點。
    - 測試另外保留 `static` 的只有參數化測試的情境表與它引用的常數 (測試實例存在之前就要讀取)、整個程序共用的快取與鎖，以及 `unset`、`fixture(…)` 這類現成的替身與資料。
- **讀原始碼或設定檔的測試以 `TestPaths().iosRoot` 取得 `apps/ios`**，不以 `#filePath` 往上退固定層數：測試檔搬到其他層級時，固定層數會指錯目錄。
    - 多個測試共用一次掃描結果時依 kit 的 `static let` 例外寫法，目錄讀到 0 個檔也包成自有錯誤 (參考 `AccessibilityIdentifierScanTests` 的 `ProductionScanError`)。新增守門測試時優先用 `GuardSourceSnapshots` 已有的結果，沒有對應的處理方式或要掃合成目錄時才自己讀檔。
- **掃描守門的 Swift Regex 不用 `\b` 當識別字邊界，改寫 `(?![A-Za-z0-9_])`**：Swift Regex 預設依 Unicode 斷詞，`.dateTime.month()` 中間的 `.` 不算詞界，`\.dateTime\b` 比不到；目前的 Xcode 工具鏈編譯含 lookbehind 的 regex literal 會報「lookbehind is not currently supported」，前方邊界寫 `(?:^|[^A-Za-z0-9_])`。以 Python 等其他語言事先驗證規則時，`\b` 是 ASCII 規則，結果會不同。
- **預期值不可由受測程式產生**：不用 production 函式 (如正規化、選項建構、確認框工廠) 計算預期，也不把 When 執行後從受測物件讀出的值當預期，否則實作出錯時預期會跟著錯。
    - Given 從受測物件讀出的值只用來驗證操作前後相同 (例如 `path` 的元素以識別值比較，寫不出字面值)，不用來驗證內容正確。
    - 變動的部分寫成字面值，以測試在 Given 自己建的輸入為底，只改要驗證的欄位；不把整筆資料展開成全欄位字面值，那只增加新增欄位時的修改量。
    - 要和預期值比對的資料不帶預設隨機值：`LedgerOrderItem` 等型別的 `id` 在 Given 固定 (如 `UUID(0)`)。
- **Swift Testing 的方法層 `-only-testing` 必須帶完整的參數列**。
    - 無參數寫 `()`，例如 `BuyLedgerTests/LegacyOrderReaderTests/fetchOrders_讀取清單_不載入照片位元組()`；省略括號會安靜地選不到方法。
    - 參數化測試 (`@Test(arguments:)`) 要寫出參數標籤，例如 `refreshIfStale_快取年齡在七天門檻前後_依門檻決定是否刷新(scenario:)`；只寫 `()` 同樣會選到 0 條。
- **選擇性測試與變異驗證必須確認實際執行數大於 0 (從 xcresult 確認 `totalTestCount` ≥ 1)**：`0 tests executed` 不是通過，不能用成功退出碼判定測試有效。
    - 參數化測試有多筆案例失敗時，xcresult 摘要的 `testFailures` 只列一筆；要確認 RED 涵蓋哪些案例，在同目錄放量完即刪的探針測試，逐筆比對後以一個 `Issue.record` 列出全部不符的案例。
- **非同步結果不得以 `Task.yield` 輪詢**：等待明確的事件 (`Signal`、`SharedStoreHost.waitUntil(_:)`、`waitForOutputs()`、`ObservationTestSupport().wait(until:)`)，或以 `ManualClock` 推進時間，避免排程快慢造成偶發假失敗。
    - 這些等待在條件一直不成立時不會返回，使用的 suite 或測試要標 `.timeLimit(.hangLimit)`。上限只用來發現卡住，不寫較短的時間：CI 的虛擬機偶爾整台停住，停頓落在哪個測試，哪個就會逾時。
    - 沒有事件可以等 (畫面排版與捲動) 時用 `BoundedPolling`，不以時鐘計算期限：停頓結束時期限已過，受測的工作還沒有機會執行就判定失敗。
    - 正式程式以 `.utility` 執行、測試又要等它做完的工作，優先權由外部傳入，測試使用 `.userInitiated`：CI 的核心被其他程式占滿時，低優先權的工作幾分鐘都排不到，測試會逾時。

## 依賴與替身

- **會拋錯的 typed throws 測試替身一律明確標註 `throws(E)`，即使區域 `let` 已指定 Service 函式型別**：不同 Swift 工具鏈的推斷結果可能不同，單一 `throw` 敘述也可能受影響；省略時 CI 可能將 closure 推成 `throws(any Error)`，讓 `.fetchFailed` 等錯誤 case 無法編譯。
- **替身從 `.unset` 開始，只換掉用到的操作** (如 `CurrencyMetadataService.unset`、`AppPlatform.unset`)：沒有指定的操作被呼叫時以 `Issue.record` 讓測試失敗並指名操作，才看得出受測程式多呼叫了什麼；不寫安靜回傳空值的替身。
    - 新增 Service 或操作時，在 `Support/<名稱>+TestSupport.swift` 的 `unset` 以 `UnsetOperation` 補上。
- **共用資料庫的內容以 `SharedOrderTestAccess`、`SharedCampaignTestAccess` 與 `SharedLookupTestAccess` 準備與讀回**，不為了測試在正式程式新增寫入入口；環境以 `SharedTestLedger().withEnvironment` 建立，結束時會關閉並刪除檔案。
- **驗證「寫入失敗不落盤」用 `MockBuyLedgerDatabase` 的 `.saveFailureAfterBody` 搭磁碟 store，不用直接拋錯的替身**：拋錯替身不碰資料庫，「沒留下半套資料」恆真。
    - `.saveFailureAfterBody` 要求容器 schema 含 `ResidueProbeModels` 的探測 model，磁碟 store 以 `ResidueProbeDiskStore` 建立 (參考 `BuyLedgerDatabaseWriteFailuresTests`)。
- **現在時間、曆法、時區與語系以參數傳入固定值** (`TestEnvironment()` 的 `fixedNow` 與 `fixedCalendar()`)，不讀取執行環境的值 (`DependencyConventionScanTests` 守門)；需要多個識別碼時用 `UUIDSequence`。
    - 例外：驗證「依傳入的時區或曆法格式化」的測試不用這組固定值：傳入的值要與執行環境不同，才分得出傳入值與裝置值 (如 `DaySectionTitleFormatStyleTests`、`FullTimestampFormatStyleTests` 的 `Pacific/Kiritimati` 與民國曆)。
- **單元測試 host 不建立根畫面**：`BuyLedgerApp.init` 在 `RuntimeEnvironment.isUnitTesting` 時、`AppLaunchConfigurator.configure` 在 `LaunchMode` 不是 `.standard` 時直接略過；新增的啟動工作若寫在略過條件之外，會在每次測試時讀寫 host App 的正式資料。

## Coordinator 與共用 Store

- **Coordinator 的測試以 `MockAppStoreFactories` 取代全部 Store 工廠**，不建立共用模組的 Store：以 `emit(_:)` 發出輸出、`show(_:)` 換狀態，以 `hasReceived(_:)` 檢查意圖，以 `closeCounts` 檢查 Store 有沒有關閉；前往其他分頁的目的地以 `DestinationLog` 記錄。
- **`<Feature>StoreFactoryTests` 以真的共用 Store 驗證 `ViewState` 的對映與接線**，Store 的規則本身由 `shared/` 的測試涵蓋，不在 Swift 重寫一遍。

## 跨測試共用狀態

- **測試 `UserDefaults` 相依 (例如 `UserDefaultsStore`) 時使用獨立 suite，測試前後清除 persistent domain**，避免偏好值跨測試外溢。
    - 「完整回歸紅、單獨跑綠」時先查有沒有跨測試共用的狀態，不要改 snapshot 或重錄基準圖。

## 錯誤斷言

- **錯誤斷言依 kit；需要驗證底層錯誤時斷言 `domain`、`code` 與 `localizedDescription`，不斷言物件身分**。

## 守門測試 (`URLInterpolationScanTests`)

- **App target 的字串內插不放名稱含 `url`／`request` 的運算式** (規則見 `ios-integrations.md`)：屬子字串比對，先存成不含這些名稱的區域變數再內插等迂迴寫法抓不到，要人工複核。

## 完整回歸

- **`BuyLedger.xctestplan` 的 `BuyLedgerTests` 關閉平行執行 (`"parallelizable" : false`)，不得改回平行**：同一 process 內並行使用多個版本化 schema 的容器 (`SchemaMigrationTests` 與 `FeeBackfillRecords*Tests` 的舊版 schema 與其他 SwiftData 測試) 時，SwiftData `save` 會從 `KeyedEncodingContainer.encodeNil` 丟出 Objective-C 例外，整個測試 process 崩潰。
    - 再出現 `Crash: BuyLedger` 時，先查 test plan 是否被改回平行、`BuyLedgerDatabase` 的 context 是否仍關閉自動存檔 (見 `ios-data-layer.md`「SwiftData 的讀寫」)，以及崩潰報告 `~/Library/Logs/DiagnosticReports/BuyLedger-*.ips` 的崩潰執行緒。

## 效能測試 (`AISummaryStorePerformanceTests`、`QuoteTypingPerformanceTests`、`ResidentTabsPerformanceTests`、`SharedLedgerPerformanceTests`、`SharedStoreHostPerformanceTests`)

- **用 `ContinuousClock` 計時加顯式上限斷言，不用 `measure { }`**：MobileBuildMCP 拆成 `build-for-testing` + `test-without-building` 執行，`.xctestrun` 讀不到 baseline，`measure` 恆為通過。
    - 門檻抓數量級退化 (約正常耗時的 6 倍)；過寬的門檻在此工具鏈下等同恆真。
    - `AISummaryStorePerformanceTests` 例外，只記錄時間、不設上限：測試通過不代表沒有退化，要看 log 的數字。
    - `QuoteTypingPerformanceTests`、`ResidentTabsPerformanceTests`、`SharedLedgerPerformanceTests`、`SharedStoreHostPerformanceTests` 的門檻只適用最佳化的建置，Debug 建置超過門檻不代表退化；執行步驟見 `apps/ios/README.md` 的「效能測試」。
    - 效能測試類別都列在 `BuyLedger.xctestplan` 的 `skippedTests`，`-only-testing:BuyLedgerTests/<類別>` 不會覆寫它 (執行數為 0)；單獨跑時暫時把它移出 `skippedTests`，跑完還原。
    - 新增效能測試類別時同步加進 `skippedTests` 與 `.github/workflows/ci.yml` 的 `-skip-testing`：兩邊都依類別名列舉，漏加會讓完整回歸與 CI 跑到效能測試。

## Snapshot 測試

- **`ViewLayoutMeasurer` 渲染 host 以 `additionalSafeAreaInsets` 注入安全區時，`List`／`Form` 會自行避開，與真實裝置及分欄欄位語意相反**：不以 rendered 測試驗證 `List`／`Form` 安全區置中；單元測試只驗純邊距計算，實際列位置以 live UI 幾何量測。
- **`ViewLayoutMeasurer.measureLayout` 會抵銷裝置左右的系統安全區，左右安全區只來自傳入的 `additionalSafeAreaInsets`**：CI 依 `ci.yml` 的「Resolve simulator by identifier」挑最新執行環境的 iPhone，機型可能帶左右系統安全區 (如 iPhone Duo)，不抵銷時同樣的容器在 CI 會變窄。
    - CI 紅時，失敗名稱看 `Collect test result bundle for upload` 步驟印出的摘要或上傳的結果檔：測試步驟 JSON 的 `testFailures` 可能是空的。
    - 本機綠時，用 CI log 的 `simulatorId` 那台裝置和同一組 `-only-testing`／`-skip-testing` 重現。
- **比對 `ViewLayoutMeasurer.show` 顯示的視窗畫面時，只擷取左右安全區以內、導覽列以外的範圍**：`show` 不抵銷裝置的系統安全區，iPhone Duo 的工具列直排在側邊的安全區，玻璃效果剛顯示時與之後的像素不同；一起比對時「相同」的斷言會失敗，「不同」的斷言會恆真 (參考 `CampaignListLanguageSwitchTests`)。
- **畫面以固定的畫面值拍攝** (直接傳入 `viewState`，需要宿主時用 `<Feature>StoreFactory.Handle(fixed:)`)，不建立共用 Store，也不讀現在時間：月份、期間與金額都已經算在畫面值裡。
    - baseline 在 `BuyLedgerTests/SnapshotTests/__Snapshots__/<測試檔名>/`：目錄跟著呼叫 `assertSnapshot` 的測試檔名 (如 `SnapshotOrdersTests.swift` 對應 `SnapshotOrdersTests/`)；拆檔或搬移測試時基準圖要連同目錄一起搬、不重錄，沒跟著搬會被當成缺少基準圖。record 流程見 `apps/ios/README.md`。
    - 新增 `Snapshot<X>Tests` 時在 `.github/workflows/ci.yml` 補一條 `-skip-testing:BuyLedgerTests/Snapshot<X>Tests`：CI 逐一列名略過快照，漏加的類別會在 CI 執行。
    - 輔助字級的元件快照以頁面實際內容寬度渲染 (393 扣左右頁面邊距為 361)：元件以整個 393 寬渲染會比實機寬，抓不到金額斷字 (參考 `SnapshotOrderDetailTests` 的 361 寬案例)；長頁快照的高度要確認待驗的列真的入鏡。
    - 離屏 snapshot 中有工具列項目的畫面，導覽列下方比實機多一段空白，部分工具列圖示與文字畫成白色，`LKChip` 的左右緣也會多出短線 (App 內都正常)：工具列配色與內容的垂直位置以實機或 UI 量測為準；待驗的列被推出畫面時只加高 `.frame`，不改畫面。
    - 完整 `OrdersView` 在 393 寬會收合 `NavigationSplitView`，`.image`、`drawHierarchyInKeyWindow` 與 `.wait` 都錄成整張白圖：收合版拍 `OrdersCompactView` 包 `NavigationStack`；錄製後要目視內容，檔案大小看不出是否空白。
    - 訂單寬版清單欄拍 `OrdersRegularListContent` 320×768，包 `NavigationStack` 後渲染；離屏渲染的工具列與實機不同 (見上方)，工具列與欄位組合由 UI 測試守，snapshot 只守欄內內容。大尺寸 iPhone 橫向 (956×440) 例外，拍完整 `OrdersView`，守分欄與精簡篩選。
        - 詳情欄不拍：內容與 iPhone 推入詳情是同一份程式碼 (`OrderDetailView`)，由 iPhone 詳情截圖守；多拍一張只會讓每次調整詳情內容多重錄一張。
    - 以 sheet 內容 View 為拍攝對象時 (如 `OrderFilterSheet`、`OrderCategoryPickerSheet`) 用 `.image(drawHierarchyInKeyWindow: true)`：離屏渲染的 `.image` 會錄成整張白圖；錄製後逐張目視確認不是空白 (參考 `SnapshotOrderFilterEmptyStatesTests`)。
    - 高度超過 2,700 點的畫面不用 `drawHierarchyInKeyWindow`：主視窗一次最多擷取 8192 像素高 (三倍解析度約 2,730 點)，超過時錄成整張空白的圖。改以 `TallViewImageRenderer` 分段擷取，再用 `.image` 比對；離屏渲染的 `.image` 沒有這個限制 (參考 `SnapshotCampaignDetailTests`)。
    - 依尺寸分類分流的畫面 (`OrdersView`) 連窄版 snapshot 也要同時注入 `.environment(\.horizontalSizeClass, …)` 與 `.environment(\.verticalSizeClass, …)`：iPhone 直向是水平 `.compact`、垂直 `.regular`，寬版是兩者都 `.regular`，iPhone 橫向是水平 `.regular`、垂直 `.compact`；只注入水平會落到 snapshot host 預設的垂直尺寸分類。
- **執行前的模擬器外觀設定見 `apps/ios/CLAUDE.md`；含 `.borderedProminent` 工具列按鈕的畫面的渲染方式見 `ios-design-system.md`**。
- **編輯表單 (訂單、開團) 逐區段拍攝，含系統 `DatePicker` 的區段不拍**：compact `DatePicker` 的日期膠囊會隨真實時間在數字、年月日與折成兩行之間切換，注入時間控制不到，整張表單的基準圖只在部分時段成立。
    - 區段以 `SnapshotSectionView` 放進分組 `Form` 單獨渲染 (它持有 `@FocusState`，供需要焦點綁定的區段建立)，以 `.image(drawHierarchyInKeyWindow: true)` 拍攝：離屏渲染畫不出系統分段控制的選取狀態。
    - 含 `DatePicker` 的區段改由單元測試守它的值與時間戳文字 (如 `OrderEditBindingsTests`、`OrderEditDisplayTextTests`)、UI 測試守日期列與 App 自己格式化的時間戳 (`OrderEditDateRowUITests`、`CampaignEditDateRowUITests`)。
    - 每條 snapshot 只比對一張參考圖，不以替代圖接受不符。
- **完整回歸偶發的 snapshot mismatch 先按已知雜訊處理**：目前已知測試為 `ordersCompactView_多選模式_顯示勾選與工具列`。
    - **像素型**徵狀是肉眼完全相同、差異只在導覽列區域且最大單通道差值個位數；判斷方式是用 PIL 比對 `ImageChops.difference` 的 bbox 與最大差值。
    - 「整個文字標籤沒畫出來」的失敗不按雜訊處理：先查是否有 `ProgressViewStyle` 或其他 style 以 `configuration` 轉交的標籤畫文字 (見 `ios-design-system.md` 的進度規則)。
    - 逐條重跑 (方法層 `-only-testing` 的寫法與執行數確認見上方兩條)，單獨重跑轉綠才可判定為渲染雜訊。
    - 已知清單外的失敗，或單獨重跑仍失敗，視為真回歸；不得重錄 baseline、放寬斷言或刪除測試。
