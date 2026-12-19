---
paths:
  - "apps/ios/BuyLedgerTests/**"
---

# iOS 單元測試

- **單元測試放 `apps/ios/BuyLedgerTests/`，依 kit 鏡像正式程式碼到 Feature 層，檔名對應被測型別或功能** (如 `Features/Orders/OrderListFeatureTests.swift`)。
    - `Core/<能力>/`、`Shared/<模組>/`、`App/Testing/` 同樣鏡像；原始碼掃描與守門測試放 `Guards/`，snapshot 測試放 `SnapshotTests/`；共用 helper 與 fixture 的位置依 kit `file-templates.md` tests 一節。
- **Guards 子資料夾之間共用的掃描型別放 `Guards/Scanning/`**：Guards 的掃描 helper 被多個型別使用時才依職責獨立成型別 (如 `LayerBoundaryScanner`)，只給一個測試型別用的寫成該測試型別的 `private` 成員 (kit `static` 的判斷順序)；都不併進 TestSupport。
- **讀原始碼或設定檔的測試以 `TestPaths.iosRoot` 取得 `apps/ios`**，不以 `#filePath` 往上退固定層數：測試檔搬到其他層級時，固定層數會指錯目錄。
    - 多個測試共用一次掃描結果 (`static let` 快取) 時，前提不成立 (如目錄讀到 0 個檔) 要丟自有錯誤並以 `mapError` 包住快取的錯誤，不用 `#require`：`ExpectationFailedError` 只在第一個觸發初始化的測試記錄問題，其他測試重丟同一個錯誤時不記錄、算通過 (參考 `AccessibilityIdentifierScanTests` 的 `ProductionScanError`)。
- **掃描守門的 Swift Regex 不用 `\b` 當識別字邊界，改寫 `(?![A-Za-z0-9_])`**：Swift Regex 預設依 Unicode 斷詞，`.dateTime.month()` 中間的 `.` 不算詞界，`\.dateTime\b` 比不到；目前的 Xcode 工具鏈編譯含 lookbehind 的 regex literal 會報「lookbehind is not currently supported」，前方邊界寫 `(?:^|[^A-Za-z0-9_])`。以 Python 等其他語言事先驗證規則時，`\b` 是 ASCII 規則，結果會不同。
- **helper、fixture、nested type 所在的 extension 照 kit 的區名設 MARK**。
- **`Bool` 命名規則 (以 `is`／`has`／`can`／`should` 開頭) 同樣適用測試**。
    - 屬性、區域變數、測試參數與 `@Test(arguments:)` 的欄位都用描述事實的名稱。
    - 回傳 `Bool` 的方法也可用動詞式，如 `contains`、`matches`、`requires`。
- **預期值不可由受測程式產生**：不用 production 函式 (如正規化、選項建構、確認框工廠) 計算預期，也不把 Given 或 When 執行後從 store 讀出的值當預期，否則實作出錯時預期會跟著錯。
    - 變動的部分寫成字面值：`TestStore` 用 `$0.欄位 = 字面值`；`#expect` 以測試在 Given 自己建的輸入為底，只改要驗證的欄位。不把整筆資料展開成全欄位字面值：`TestStore` 已比對整個 State，全展開只增加 schema 新增欄位時的修改量。
    - 狀態不變時比對 Given 輸入，或 `send` 不帶 closure 讓 `TestStore` 保證沒有變更。
    - 要和預期值比對的資料不帶預設隨機值：`LedgerOrderItem` 等型別的 `id` 在 Given 固定 (如 `UUID(0)`)。
    - alert 與 confirmationDialog 的預期值一律寫完整字面值 (標題、按鈕的 role 與 action、訊息)，不呼叫正式程式碼 `Destination.State` 的建構方法；宣告位置依 kit (單一測試用區域 `let`、同型別共用 instance `private let`、跨型別共用寫 `static func`，放宣告其按鈕 action 型別的 Feature 的 TestSupport；獨立的 notice 另外宣告 action 型別時，放持有該 notice 的 Feature)；呼叫 TestSupport 成員只有一兩行時寫在各測試的使用處，不另存成 instance `private let`。
- **Swift Testing 的方法層 `-only-testing` 必須帶完整的參數列**。
    - 無參數寫 `()`，例如 `BuyLedgerTests/OrderServiceReadsTests/fetchOrders_讀取清單_不載入照片位元組()`；省略括號會安靜地選不到方法。
    - 參數化測試 (`@Test(arguments:)`) 要寫出參數標籤，例如 `refreshIfStale_快取年齡在七天門檻前後_依門檻決定是否刷新(scenario:)`；只寫 `()` 同樣會選到 0 條。
- **選擇性測試與變異驗證必須確認實際執行數大於 0 (從 xcresult 確認 `totalTestCount` ≥ 1)**：`0 tests executed` 不是通過，不能用成功退出碼判定測試有效。
    - 參數化測試有多筆案例失敗時，xcresult 摘要的 `testFailures` 只列一筆；要確認 RED 涵蓋哪些案例，在同目錄放量完即刪的探針測試，逐筆比對後以一個 `Issue.record` 列出全部不符的案例。
- **測試替身的共享可變狀態使用 `LockIsolated`**：同步記錄呼叫與取消訊號，避免自訂 actor 或 class box 帶來不必要的隔離與排程問題。
- **非同步結果不得以 `Task.yield` 輪詢**：用 `TestStore.receive`、`finish` 或注入的 clock 等待明確事件，避免排程快慢造成偶發假失敗。

## 依賴與替身

- **會拋錯的 typed throws 測試替身一律明確標註 `throws(E)`，即使區域 `let` 已指定 Service 函式型別**：不同 Swift 工具鏈的推斷結果可能不同，單一 `throw` 敘述也可能受影響；省略時 CI 可能將 closure 推成 `throws(any Error)`，讓 `.fetchFailed` 等錯誤 case 無法編譯。
- **Service 的 `testValue` 全部是 `unimplemented`，測試只覆寫會被呼叫的 closure** (如 `$0.orderService.saveOrder = { _ in }`)：未覆寫的 closure 被呼叫會回報 issue 讓該測試失敗；不為了讓測試過而補滿所有 closure。
    - 以 `XxxService.testValue` 為底再覆寫可行，底座同樣是 `unimplemented`。
- **`BuyLedgerDatabase`、`HTTPClient`、`UserDefaultsStore`、`AppConfigurationStore` 沒有 `testValue`**：測試中存取未覆寫的一律回報失敗，要用就注入 Mock。Mock 放 `BuyLedgerTests/Mocks/`。
- **Service 測試先注入下層的 Database／Client／Store (或其 Mock)，再取得 `liveValue`**：`withDependencies { $0.buyLedgerDatabase = database } operation: { OrderService.liveValue }` (參考 `OrderServiceTestSupport.makeService(database:)`)。
    - 不在另一個 `withDependencies` 的準備 closure 內取 `.liveValue`：`@Dependency` 在 `liveValue` 建立時擷取當下的 `_current`，不是正在準備的 `$0`，會拿到 live 依賴。
- **驗證「寫入失敗不落盤」用 `MockBuyLedgerDatabase` 的 `.saveFailureAfterBody` 搭磁碟 store，不用直接拋錯的替身**：拋錯替身不碰資料庫，「沒留下半套資料」恆真。
    - `.saveFailureAfterBody` 要求容器 schema 含 `ResidueProbeModels` 的探測 model，磁碟 store 以 `ResidueProbeModels.makeDiskFixture` 建立 (參考 `OrderServiceTestSupport.makeSaveFailingService(orders:)`)。
- **測試的固定時間、行事曆與時區經 trait 一次注入** (`@Suite(.dependencies(TestEnvironment.fixDateEnvironment))` 或 `@Test(.dependencies(TestEnvironment.fixDateEnvironment))`，由 `TestEnvironment.fixDateEnvironment` 設定 `date`、`calendar`、`timeZone`，三者同為 UTC)：沒有固定時區時同一時間在不同機器會落在不同日期。
    - trait 依 kit 標在需要的最小範圍，「需要」指受測路徑會讀 `\.date`、`\.calendar` 或 `\.timeZone` 依賴 (含經 helper 建立的 `TestStore`、Service)：swift-dependencies 的 `calendar`、`timeZone` 只有 `liveValue`，未注入時存取三項都會記錄 issue。
    - `@Suite(...)` 放在 `@MainActor` 之下、型別宣告正上方；`@Test(arguments:)` 的 trait 寫在 `arguments:` 之前。
    - 只注入自訂時間、不需要行事曆的測試 (如 `OrderEditFeatureDatesTests`) 不標 trait，維持自己的 `withDependencies`。
    - 例外：驗證「依注入的時區或曆法格式化」的測試不套用固定值：注入值要與執行環境不同才分得出注入值與裝置值 (如 `DaySectionTitleFormatStyleTests`、`FullTimestampFormatStyleTests` 的 `Pacific/Kiritimati` 與民國曆)。
- **本專案屬於 kit「`DependenciesTestSupport` 造成 `Dependencies` 重複」的例外：測試 target 不連結它，`.dependencies(_:)` 由 `Support/DependenciesTrait.swift` 提供** (Xcode App 的 hosted 測試 target，連結後測試 log 出現 `Class _TtC12Dependencies… is implemented in both`、注入全部失效)；重複消失後依 kit 改回函式庫。
- **單元測試 host 不建立根畫面**：`BuyLedgerApp.init` 與 `AppLaunchConfigurator.configure` 在 `RuntimeEnvironment.isUnitTesting` 時直接略過；啟動時才會呼叫的依賴 (如 `SettingsService.load`) 若寫在略過條件之外，`unimplemented` 會把 issue 歸到隨機的測試。

## TCA TestStore

- **能直接設進初始 `State` 的前置條件，不用 `send` 建立**。
    - 必須經 reducer 或 effect 才會成立的前置 (如執行中的計時 effect)，可在 Given 用 `send`／`receive`，並斷言完整狀態變化。
- **等待 effect 的操作放在 Then**：`store.finish()`、`clock.advance`、`continuation.finish()` 與 `continuation.yield(...)` 都屬此類。
- **斷言由效果派送的 action 造成的變更前，先 `await store.receive(\.actionName)`**：`store.finish()` 不代替回應與 delegate 的接收，例如訂單狀態寫入要接收 `writes.statusResponse`，有後續 delegate 時也須接收。
    - 省略這步的斷言可能只是還沒跑到就通過，屬假測試；寫法參考 `CampaignReminderFeatureTests`。
- **effect 鏈經過 `.run` 時，reducer 以 `withLock` 寫入的共享變更寫在觸發該鏈的 `send` 之後的第一個 `receive`**：`send` 自己的 closure 看不到 (effect 尚未執行)，鏈中實際寫入的那個 `receive` 又太晚，TestStore 會在斷言前先處理完整條鏈；預期放錯位置時，兩個斷言點都會出現 state mismatch (參考 TCA `SharingState.md` 的 Tests 節)。
    - reducer 在 `send` 的同一步同步寫入 (沒有經過 effect) 的共享變更，照一般 State 寫在該 `send` 的 closure。
    - 觸發的 `send` 之後整條鏈只有 `.send` (沒有 `.run` 或替身閘門) 時，`Effect.send` 是同步送出，鏈中的共享寫入在該 `send` 的 closure 就看得到，寫在那裡 (參考 `RootFeatureLoadCancellationTests`)；鏈中出現 `.run` 時才延到之後的 `receive`。
    - 鏈中有測試閘門 (替身等待 `continuation.yield`、`finish()` 才回傳) 時，TestStore 只處理到閘門前；閘門釋放後的共享寫入寫在承接回應的那個 `receive` (參考 `OrdersLoadStateTests` 的重讀測試)。
    - 非共享欄位維持在各自的步驟斷言。
- **`StackState` 的 id 由測試用的 `StackElementID` 產生器從 0 起依序配發**：`send` 的預期 closure 可直接 `append`；`receive` 的預期 closure 取號時 reducer 已配過號，`append` 會多算一號，要以 `path[id: N] = …` 明指 id。
    - 初始 State 裡先 `showDetail` 或 `append` 的元素也佔號，N 要把它們算進去。
    - 參數化測試 (`@Test(arguments:)`) 的各案例共用同一個產生器 (依賴 `testValue` 以測試為單位快取)，後面案例的 id 不從 0 起；會推入堆疊的測試拆成多個測試方法並共用 helper，不要參數化。
- **Swift 6.4 的 IRGen 會在 `Result<Void, PersistenceError>` 的 `.success`／`.failure` case key path 崩潰** (如 `receive(\.autoCloseResponse.failure)`)：這類回應只比對到 case (`receive(\.autoCloseResponse)`)，成敗以後續 action 或替身紀錄斷言。
- **`@Reducer enum` 的 case 不能以 `destination?.edit?.x = …` 設值** (setter unavailable)：production 與 TestStore 的斷言 closure 都用 `destination?.modify(\.edit) { $0.x = … }`；讀取可以用 `?.edit?.x`。
- **Feature 測試一律用 `TestStore`，不用 `Store`**：`Store` 不比對狀態變化，也不檢查未接收的 action，漏掉的變更不會讓測試失敗。只有 snapshot 測試例外：畫面只接受 `Store`。
- **binding 測試送畫面實際送出的 action**：頂層欄位與可寫的 computed property 用 `store.send(\.binding.<欄位>, 值)`。
    - `$store.draft.name` 這類巢狀欄位綁定送出的是整個 `draft`，測試也送 `store.send(\.binding.draft, 改好的草稿)`，不送 `.set(\.draft.name, …)`：`BindingAction` 要 key path 完全相等才比對得上 (見 `apps/ios/CLAUDE.md`)。
    - 同時寫一條「改其他欄位不觸發該反應」的測試，才分得出正確與錯誤實作。
- **純 `AlertState` 的 `.ifLet` 收到 `.presented` 動作後會自動清空該呈現**：清空發生在 `base._reduce` 之後，父層 reducer 仍讀得到該次呈現的值；窮舉測試依實際行為核對 `$0.xxx = nil`，不憑直覺增減。
- **`AISummaryFeature` 串流測試一律注入同一個 `TestClock`**：測試環境的 `\.continuousClock` 可能是 `ImmediateClock`，逾時計時器會搶在串流前結束。
    - `$0.continuousClock` 與串流替身共用該 clock 的 `sleep(for:)`，以 `advance(by:)` 推進；替身內不用 `ContinuousClock` 或 `Task.sleep`。
    - 測試 target 要明確連結 `Clocks` product，只靠 `ComposableArchitecture` 轉出可能在連結階段失敗。
    - 以字面值 30 秒推進時鐘到 `AISummaryFeature` 的串流上限，不新增 `DependencyValues` keyPath 當測試旋鈕。

## 跨測試共用狀態

- **測試直接改寫具名記憶體共享資料 (`@Shared(.lookupCatalog)`、`@Shared(.currencyCodes)`) 會污染同批次的其他測試**：具名鍵在 process 內共用，`BuyLedger.xctestplan` 又是字母序執行，外溢的狀態會讓排在後面的 snapshot 測試出現只在完整套件下重現、單獨跑卻通過的失敗。
    - 需要改寫的測試一律在隔離 storage 內建立 State：主檔可用 `LookupCatalog.withIsolatedStorage`，幣別與根狀態在建立 State 前注入 `defaultInMemoryStorage = InMemoryStorage()`；根狀態測試另參考 `RootFeatureTestSupport.makeIsolatedRootState`。
    - 症狀是「完整回歸紅、單獨跑綠」時先查這裡，不要改 snapshot 或重錄基準圖。
    - 測試 `UserDefaults` 相依 (例如 `UserDefaultsStore`) 時使用獨立 suite，測試前後清除 persistent domain，避免偏好值跨測試外溢。

## 錯誤斷言

- **錯誤型別不遵循 `Equatable`，斷言一律 `if case` 或 `switch` 比對 case**，不用 `#expect(throws:)` 比對整個值；需要驗證底層錯誤時斷言 `domain`、`code` 與 `localizedDescription`，不斷言物件身分。

## 守門測試 (`TestSuiteIntegrityTests`)

- **四條守門都先移除整行註解** (去掉前後空白後以 `//` 開頭的行，含 `///` 與 `// MARK:`)，並斷言掃到的 `.swift` 檔數大於 0：掃描路徑失效時測試轉紅，不會因為掃不到檔案而通過。
    - 前三條以移除註解後的整檔內容計數；第四條逐行比對，回報每個命中的「相對路徑:行號」。
- **測試目錄內關閉窮舉檢查恆為 0 處，`exhaustivity = .off` 與 `withExhaustivity(.off)` 都算**：`exhaustivityOffUpperBound` 與實際處數都是 0，只檢查總數、不檢查位置；斷言不全時補 `receive` 或明確覆寫依賴，不以關閉窮舉規避。
- **App target 內 `default: return .none` 恆為 0**：`default:` 與 `return .none` 之間隔空白、換行或行尾註解也會命中；不得用其他迂迴寫法規避 (如 `return Effect.none`)。
- **App target 的字串內插中，名稱或成員名稱含 `url`／`request` (不分大小寫) 的運算式恆為 0**：涵蓋 `\(endpoint.url)` 這類成員存取，規則本身見 `ios-integrations.md`。
    - 屬子字串比對，先存成不含 `url`／`request` 名稱的區域變數再內插等迂迴寫法抓不到。
- **`BuyLedgerTests/` 中 `SnapshotTests/` 以外的檔案不建立 `Store`**：比對 `Store(`、`Store<…>(`、`StoreOf<…>(` 的呼叫，前面不可緊接字母、數字、底線或 `.`，因此不會命中 `TestStore(` 與 `seedV16Store(`；泛型參數內可再含一層 `<…>`。
    - 以 `.init` 搭型別標註、經 typealias 或透過變數傳入的建立方式比對不到，改動這類程式時要人工複核。Feature 測試一律用 `TestStore`，見上方「TCA TestStore」。

## 完整回歸

- **`BuyLedger.xctestplan` 的 `BuyLedgerTests` 關閉平行執行 (`"parallelizable" : false`)，不得改回平行**：同一 process 內並行使用多個版本化 schema 的容器 (`SchemaMigrationTests` 與 `FeeBackfillRecords*Tests` 的舊版 schema 與其他 SwiftData 測試) 時，SwiftData `save` 會從 `KeyedEncodingContainer.encodeNil` 丟出 Objective-C 例外，整個測試 process 崩潰。
    - 再出現 `Crash: BuyLedger` 時，先查 test plan 是否被改回平行、`BuyLedgerDatabase` 的 context 是否仍關閉自動存檔 (見 `ios-data-layer.md`「訂單寫入」)，以及崩潰報告 `~/Library/Logs/DiagnosticReports/BuyLedger-*.ips` 的崩潰執行緒。

## 效能測試 (`OrdersFeaturePerformanceTests`、`OrdersFeatureFilterSheetPerformanceTests`)

- **用 `ContinuousClock` 計時加顯式上限斷言，不用 `measure { }`**：MobileBuildMCP 拆成 `build-for-testing` + `test-without-building` 執行，`.xctestrun` 讀不到 baseline，`measure` 恆為通過。
    - 門檻抓數量級退化 (約正常耗時的 6 倍)；過寬的門檻在此工具鏈下等同恆真。
    - 兩個類別都列在 `BuyLedger.xctestplan` 的 `skippedTests`，`-only-testing:BuyLedgerTests/<類別>` 不會覆寫它 (執行數為 0)；單獨跑時暫時把它移出 `skippedTests`，跑完還原。
    - 新增效能測試類別時同步加進 `skippedTests` 與 `.github/workflows/ci.yml` 的 `-skip-testing`：兩邊都依類別名列舉，漏加會讓完整回歸與 CI 跑到效能測試。

## Snapshot 測試

- **`ViewLayoutMeasurementSupport` 渲染 host 以 `additionalSafeAreaInsets` 注入安全區時，`List`／`Form` 會自行避開，與真實裝置及分欄欄位語意相反**：不以 rendered 測試驗證 `List`／`Form` 安全區置中；單元測試只驗純邊距計算，實際列位置以 live UI 幾何量測。
- **`ViewLayoutMeasurementSupport.measureLayout` 會抵銷裝置左右的系統安全區，左右安全區只來自傳入的 `additionalSafeAreaInsets`**：CI 挑最新系統的 iPhone，目前是 iPhone Duo，它的右側有系統安全區，不抵銷時同樣的容器在 CI 會變窄。
    - CI 紅時，失敗名稱看 `Collect test result bundle for upload` 步驟印出的摘要或上傳的結果檔：測試步驟 JSON 的 `testFailures` 可能是空的。
    - 本機綠時，用 CI log 的 `simulatorId` 那台裝置和同一組 `-only-testing`／`-skip-testing` 重現。
- **snapshot 測試型別用到會讀時間依賴的 reducer 時標 `@Suite(.dependencies(TestEnvironment.fixDateEnvironment))`**，測試內不直接呼叫 `Date()`；`Store` 只用 `EmptyReducer`、畫面不讀時間依賴的型別不標 (實跑兩次都通過才算不需要)。
    - 畫面不讀時間時 (如開團列表)，改在建構 State 時帶入固定的 `dateContext`，不靠 trait 提供「現在」；型別內有讀時間的 reducer 時仍要標 trait (如首頁、分析頁的 snapshot)。
    - baseline 在 `BuyLedgerTests/SnapshotTests/__Snapshots__/<測試檔名>/`：目錄跟著呼叫 `assertSnapshot` 的測試檔名 (如 `SnapshotOrdersTests.swift` 對應 `SnapshotOrdersTests/`)；拆檔或搬移測試時基準圖要連同目錄一起搬、不重錄，沒跟著搬會被當成缺少基準圖。record 流程見 `apps/ios/README.md`。
    - 新增 `Snapshot<X>Tests` 時在 `.github/workflows/ci.yml` 補一條 `-skip-testing:BuyLedgerTests/Snapshot<X>Tests`：CI 逐一列名略過快照，漏加的類別會在 CI 執行。
    - 尺寸以各測試的 `.frame` 為準：iPhone 直向 393×852 (長頁面用 393×1800)、iPad 全螢幕寬版 1024×768、大尺寸 iPhone 橫向 956×440 (要露出下方卡片時只加高，如分析頁 956×1000)。
    - 輔助字級的元件快照以頁面實際內容寬度渲染 (393 扣左右頁面邊距為 361)：元件以整個 393 寬渲染會比實機寬，抓不到金額斷字 (參考 `SnapshotOrderDetailTests` 的 361 寬案例)；長頁快照的高度要確認待驗的列真的入鏡。
    - 離屏 snapshot 中有工具列項目的畫面，導覽列下方比實機多一段空白，部分工具列圖示畫成白色 (實機正常)：工具列配色與內容的垂直位置以實機或 UI 量測為準；待驗的列被推出畫面時只加高 `.frame`，不改畫面。
    - 完整 `OrdersView` 在 393 寬會收合 `NavigationSplitView`，`.image`、`drawHierarchyInKeyWindow` 與 `.wait` 都錄成整張白圖：收合版拍 `OrdersCompactView` 包 `NavigationStack`；錄製後要目視內容，檔案大小看不出是否空白。
    - 訂單寬版清單欄拍 `OrdersRegularListContent` 320×768，包 `NavigationStack` 後渲染；離屏渲染的工具列與實機不同 (見上方)，工具列與欄位組合由 UI 測試守，snapshot 只守欄內內容。大尺寸 iPhone 橫向 (956×440) 例外，拍完整 `OrdersView`，守分欄與精簡篩選。
        - 詳情欄不拍：內容與 iPhone 推入詳情是同一份程式碼 (`OrderDetailView`)，由 iPhone 詳情截圖守；多拍一張只會讓每次調整詳情內容多重錄一張。
    - 以 sheet 內容 View 為拍攝對象時 (如 `OrderFilterSheet`、`OrderCategoryPickerSheet`) 用 `.image(drawHierarchyInKeyWindow: true)`：離屏渲染的 `.image` 會錄成整張白圖；錄製後逐張目視確認不是空白 (參考 `SnapshotOrderFilterEmptyStatesTests`)。
    - 依尺寸分類分流的畫面 (`OrdersView`) 連窄版 snapshot 也要同時注入 `.environment(\.horizontalSizeClass, …)` 與 `.environment(\.verticalSizeClass, …)`：iPhone 直向是水平 `.compact`、垂直 `.regular`，寬版是兩者都 `.regular`，iPhone 橫向是水平 `.regular`、垂直 `.compact`；只注入水平會落到 snapshot host 預設的垂直尺寸分類。
- **執行前的模擬器外觀設定見 `apps/ios/CLAUDE.md`；含 `.borderedProminent` 工具列按鈕的畫面的渲染方式見 `ios-design-system.md`**。
- **編輯表單 (訂單、開團) 逐區段拍攝，含系統 `DatePicker` 的區段不拍**：compact `DatePicker` 的日期膠囊會隨真實時間在數字、年月日與折成兩行之間切換，注入時間控制不到，整張表單的基準圖只在部分時段成立。
    - 區段以 `SnapshotSectionView` 放進分組 `Form` 單獨渲染 (它持有 `@FocusState`，供需要焦點綁定的區段建立)，以 `.image(drawHierarchyInKeyWindow: true)` 拍攝：離屏渲染畫不出系統分段控制的選取狀態。
    - 含 `DatePicker` 的區段改由單元測試守它顯示的值 (如 `OrderEditFeatureDatesTests`)、UI 測試守日期列與 App 自己格式化的時間戳 (`OrderEditDateRowUITests`、`CampaignEditDateRowUITests`)。
    - 每條 snapshot 只比對一張參考圖，不以替代圖接受不符。
- **完整回歸偶發的 snapshot mismatch 先按已知雜訊處理**：目前已知測試為 `ordersCompactView_多選模式_顯示勾選與工具列`。
    - **像素型**徵狀是肉眼完全相同、差異只在導覽列區域且最大單通道差值個位數；判斷方式是用 PIL 比對 `ImageChops.difference` 的 bbox 與最大差值。
    - 「整個文字標籤沒畫出來」的失敗不按雜訊處理：先查是否有 `ProgressViewStyle` 或其他 style 以 `configuration` 轉交的標籤畫文字 (見 `ios-design-system.md` 的進度規則)。
    - 逐條重跑 (方法層 `-only-testing` 的寫法與執行數確認見上方兩條)，單獨重跑轉綠才可判定為渲染雜訊。
    - 已知清單外的失敗，或單獨重跑仍失敗，視為真回歸；不得重錄 baseline、放寬斷言或刪除測試。
