# iOS／iPadOS 平台指引

本檔記錄 `apps/ios` 隨時適用的硬規則與 gotcha；跨平台規範見根目錄 [`CLAUDE.md`](../../CLAUDE.md)，環境設定與 build／test 流程見本目錄 [`README.md`](README.md)。

只和特定目錄相關的規則放在根目錄 `.claude/rules/`，讀到相符檔案時自動載入：

| 規則檔 | 涵蓋 |
| --- | --- |
| `ios-data-layer.md` | 容器與注入、訂單寫入、跨檔不變式、SwiftData 遷移 |
| `ios-navigation.md` | 根導覽與啟動、App 鎖定、呈現、焦點與鍵盤 |
| `ios-design-system.md` | Design System 結構、格式化與字級、色彩、系統元件 |
| `ios-accessibility-localization.md` | Dynamic Type、無障礙、本地化 |
| `ios-integrations.md` | 外部 API、EventKit |
| `ios-firebase-privacy.md` | Firebase、隱私清單、簽署設定 |
| `ios-unit-tests.md` | TestStore、守門測試、效能與 snapshot 測試 |
| `ios-ui-tests.md` | XCUITest |

## 技術棧 gotcha

- **`SWIFT_DEFAULT_ACTOR_ISOLATION = nonisolated`，不改成 `MainActor`**：`MainActor` 會讓 SwiftData `@Model` 與 `@ModelActor` 編不過；需要主執行緒的型別個別標 `@MainActor`。
- **`$store.draft.name` 這類巢狀欄位綁定，SwiftUI 會寫回整個 `draft`，送出 `.set(\.draft, …)`**：TCA 的 `BindingAction ~=` 要求 key path 完全相等，reducer 的 `.binding(\.draft.name)` 永遠不成立。
  - 要對單一欄位的變更反應時，在 State 加可寫的 computed property 並讓畫面綁定它 (開團表單的 `CampaignEditFeature.State.draftName`，reducer 比對 `.binding(\.draftName)`)；其他欄位的變更走 `case .binding:`。
- **`Feature.State` 上顯式標註的 `Sendable` 是編譯期契約，不可當冗餘刪除** (`struct State: … Sendable` 與 `extension ….State: Sendable` 的宣告)：刪掉後 State 混入非 Sendable 成員也不會報錯，且沒有測試會轉紅。
  - 其餘 State 尚未統一標註是刻意保留的範圍，不要以此為由移除既有標註。
- **`MemberImportVisibility` 已開啟：只 `import ComposableArchitecture` 的檔 (如 reducer，不 `import SwiftUI`) 若寫 `TextState("…")` 字面值或插值，要另外 `import Foundation`**：字面值走 `LocalizedStringResource` 初始化器，缺 import 會編譯失敗。
  - `TextState` 一律直接寫字面值 (含插值)，不先組成 `String` 再傳入：`StringProtocol` 初始化器走 verbatim，不經本地化。
- **Apple 原生框架 (SwiftUI、SwiftData、CloudKit、Swift Charts、Xcode 工具鏈) 除了 Context7 也以 Xcode 27 MCP 內建的 Apple Documentation Search (`DocumentationSearch`) 對照**；兩邊文件矛盾時列出差異與建議選項問使用者。

## 建置與開發指令

### 工具選擇

- **不退回原生 `xcodebuild`／`xcrun`／`simctl`**：`mobilebuildmcp` 做不到或無法使用時改用 Xcode 27 MCP (`mcp__xcode__*`)。原生指令的明文例外有三項：
  - 發版一律跑 `scripts/upload-testflight.sh` (以 `xcodebuild archive`／`-exportArchive` 打包上傳，MobileBuildMCP 沒有對應工具)，不另寫 xcodebuild 指令。
    - 腳本不遞增 build 號，執行前先提交版號；代為上傳前先取得使用者確認。
  - CI (`.github/workflows/ci.yml`) 以 `npm install -g mobilebuildmcp@<釘選版本>` 安裝 CLI，build 與 test 仍經它執行；升級 CLI 時同步更新釘選版本。
  - 唯讀讀取 result bundle 摘要用 `xcrun xcresulttool get test-results summary --path <bundle>` (MobileBuildMCP 與 Xcode MCP 都沒有等價工具)。
- **實測橫向畫面用 Xcode 27 MCP 的 `orientation` 指令**：`mobilebuildmcp` 沒有轉向指令，Device Hub 轉向不能驗證版面。
  - Xcode MCP 的裝置互動 (`DeviceInteraction*`) 只接受 iOS 27 以上的模擬器。
  - 前提與流程見 `.claude/rules/ios-ui-tests.md`「轉向測試」段；該檔只在碰到 UI 測試檔時自動載入，不寫 UI 測試的實測要主動讀。
- **會讓 Xcode 開啟 BuyLedger 的 Xcode MCP 工具 (如 `BuildProject`、`RunSomeTests`、`RenderPreview`) 用完要看 `git status --short`**：Xcode 開啟 BuyLedger 時可能刪除 `Package.resolved`。

### 專案檔與版號

- **只在發佈到 TestFlight 前把 `CURRENT_PROJECT_VERSION` +1，其餘建置 (build、build-and-run、裝到實機、test) 都不遞增**：同一版號上傳的 build 號不可重複，其他建置不散佈，遞增只製造雜訊。
  - 版號 (含 `MARKETING_VERSION`) 一律直接編輯 `project.xcproj`，App 與兩個測試 target 同步；不用 `agvtool` (寫死讀 `project.pbxproj`，不支援 JSON 格式)。
- **加 SPM 產品直接編輯 `project.xcproj`**，改完以 `mobilebuildmcp` 建置確認套件解析與連結。
  - 原始碼直接具名使用 TCA 傳遞相依的 API (如 `@Shared`／`SharedKey`) 時，該套件產品要加入 `BuyLedger` 與 `BuyLedgerTests` 的連結清單：只靠 `@_exported import` 會編譯通過、連結失敗 (`Undefined symbols ... nominal type descriptor`)。

### 模擬器建置

- **跑 App 用 `build-and-run`**，不先 `build` 再 `build-and-run`。
- **iOS 與 iPadOS simulator build 共用 `build.db`，要序列化 (`cmd1 && cmd2`)**：並行會 `database is locked`。
- **看詳細 build error 加 `mobilebuildmcp --log-level error <subcommand>`**，否則只回 `BUILD FAILED`。
- **模擬器以識別碼指定，先 `mobilebuildmcp simulator list` 查**，不寫死名稱；CI 找不到符合版本的執行環境時 job 要明確失敗，不退回舊版。
- **erase 模擬器是安全的復原手段**，不影響 `DatePicker` 的日期格式。
- **跑 snapshot 測試前把外觀鎖淺色** (`mobilebuildmcp simulator-management set-appearance --mode light`)：自動外觀入夜切深色會讓整批 baseline 誤判失敗。

### UI 測試

- **單元與 UI 測試的本機執行預設跑模擬器**：iPhone 17 (iOS 27.2) 與 iPad Air 11-inch (M4) (iPadOS 27.2)，以 `mobilebuildmcp simulator list` 查到的識別碼固定同一台，走 `mobilebuildmcp simulator test`；單元測試 (含守門與 snapshot) 跑 iPhone 17，UI 測試兩台各跑一次。
  - 跑前執行 `mobilebuildmcp simulator-management set-appearance --simulator-id <模擬器識別碼> --mode light`：snapshot 基準是 iPhone 17 iOS 27.2 模擬器淺色模式錄製的。
  - 跑 UI 測試前確認模擬器不在硬體鍵盤狀態，兩台都先單獨跑 `OrderEditKeyboardDismissUITests` 通過才算前提成立，重開模擬器後狀態可能回到硬體鍵盤 (處理方式見 `.claude/rules/ios-ui-tests.md`)；失敗時先修環境，不改產品端鍵盤工具列。
  - 守門測試執行時會讀原始碼，執行期間不可改檔。
- **需要實機時 (硬體相依或使用者指定) 改跑 iPhone 12 (iOS 26.x)**：以 UDID 固定同一台，走 `mobilebuildmcp device test`。Automatic signing 的 device build 要帶 `-allowProvisioningUpdates -allowProvisioningDeviceRegistration`。
  - 實機前置：開啟 UI 自動化、未接硬體鍵盤、解鎖。
  - 讀 repo 原始碼的守門測試 (實機讀不到 Mac 上的檔案，一定失敗) 與 snapshot 測試仍跑 iPhone 17 iOS 27.2 模擬器。
- **完整 UI 主回歸只在 change 的最終驗收跑一次**：中途的 task 與合併各自已驗證過的分支，只跑實際改到區域的受影響類別，加上跨區跳轉進該區的測試與冒煙 `RootNavigationLaunchUITests`、`RootNavigationOrientationUITests`；各自驗證過的內容不必重跑。
  - 要跑完整回歸先說明理由並取得使用者同意；`.claude/hooks/full-ui-regression-guard.sh` 在 `test_sim` 或 `mobilebuildmcp … test` 帶未指定類別的 `-only-testing:BuyLedgerUITests`，或 CLI 以 `BuyLedgerUITests` scheme 執行卻沒有指定類別時要求確認。
- **`BuyLedgerUITests` 走獨立 scheme**：`-only-testing` 跑 UI 測試要指定 `BuyLedgerUITests` scheme，指定 `--scheme BuyLedger` 會回「isn't a member of the specified test plan or scheme」。
  - 全功能回歸用 `--extra-args -only-testing:BuyLedgerUITests --extra-args -skip-testing:BuyLedgerUITests/LaunchPerformanceTests`，不靠 `--extra-args -testPlan` (CLI 會忽略、退回 scheme 預設的效能計畫)；單一類別用 `-only-testing:BuyLedgerUITests/<類別>`。
  - 測試計畫：`BuyLedger.xctestplan` (單元測試，鎖 zh-Hant／TW、字母序執行)、`BuyLedgerUITests.xctestplan` (UI 主回歸，鎖 zh-Hant／TW、關閉隨機順序、排除效能測試)、`BuyLedgerUITests-Performance.xctestplan` (效能)；三份都只統計 App target 覆蓋率、不設門檻。
- **MCP `test_sim` 超過 30 分鐘沒有回應會被 Claude Code 中止，但 xcodebuild 仍在背景跑完**：一次送出的 UI 測試範圍控制在約 25 分鐘內 (iPad 比 iPhone 慢)；已被中止時不要重送，等 xcodebuild 行程結束後從回傳的 log 讀 `Executed … tests` 與 `** TEST EXECUTE SUCCEEDED **`。
- **session defaults 帶 `projectPath` 時，`mobilebuildmcp device test --test-products-path` 會回 `Mutually exclusive parameters provided: testProductsPath, projectPath`**：重用 test products 要拿掉 project 參數，或直接重新 build。
- **訂單編輯表單 TextField 偶發的「Activation point invalid」屬環境雜訊**：失敗的測試與元素在連續重跑間不一致即為雜訊，單獨重跑轉綠即可，不改測試碼或放寬斷言；同一條穩定重現才是真缺陷。

### `ui-automation` 實測

- **不用 `type-text` 輸入**：它走 Mac 當前輸入法，注音模式會轉換數字與英文字母，中文字直接被拒絕 (只支援美式鍵盤字元)。
  - 數字改點軟體數字鍵盤的按鍵元素；UI 測試碼內的輸入用 `XCUIElement.typeText`。
  - iPad 的數字鍵盤按鍵不在 `snapshot-ui` 內，也不可改用 `key-press`／`key-sequence`：硬體按鍵會讓模擬器進入硬體鍵盤狀態，軟體鍵盤不再出現，鍵盤相關 UI 測試整批失敗；到 Device Hub 切換 Simulate Hardware Keyboard 可恢復，重開模擬器後又會回來。iPad 上需要輸入數字的實測改寫成量完即刪的暫時 XCUITest。
- **`simulator launch-app` 會結束並重開 App**，不會把背景中的 App 帶回前景：驗證背景與前景改按 `ui-automation button --button-type lock`，再按兩次 `home` 喚醒並解鎖。
  - 一閃即過的畫面 (如自動解鎖) 用 `simulator record-video` 錄影逐格確認。
  - 回傳的 OSLog 檔只擷取啟動後一小段時間，Runtime Logs 檔 (stdout) 才持續到 App 結束：需要跨背景與前景觀察的暫時診斷用 `print`。
- **`--launch-args`／`--extra-args` 的純數字值會驗證失敗** (如 `-test-iterations 3`)，改用 `--json '{"launchArgs":[...]}'`／`--json '{"extraArgs":[...]}'`；`-BLUITest` 模式的設定存在記憶體，驗證「重開後仍保留設定」要以正式模式啟動。
  - `-BLUITest` 模式會關閉 UIView 動畫：要看轉場或逐格確認動畫時加 `-BLUITestKeepViewAnimations`，或改用正式模式。
- **`snapshot-ui` 預設輸出的目標清單有數量上限，鍵盤按鍵常被截掉**：找不到元素時改讀 `--output json --verbose` 的 `elements` (含全部元素與 identifier)。
  - 選單展開時，被選單蓋住的同名元素 (如狀態膠囊與狀態選單項目) 仍在快照內：依標籤找 ref 時取選單項目，點到被蓋住的元素會觸發該座標上的選單項目。
- **列位於分頁列範圍下方時 `touch` 會點到分頁列**，先捲動讓目標露出再點。
- **sheet 內 `List` 最後一列的 `touch`／`tap` 可能回報成功卻沒觸發** (同一 sheet 其他列正常)：改以 XCUITest 驗證 (正式 UI 測試，或量完即刪的暫時測試)，不反覆重試。
- **iPad 模擬器多工模式維持「全螢幕 App」**：「視窗 App」模式下 `snapshot-ui` 取不到可及性樹。
- **iPhone Duo 模擬器有內外兩個顯示器**：`ui-automation screenshot` 無法指定顯示器而失敗，Xcode DeviceInteraction 擷取只拍外螢幕 (Open 時全黑)。Open 與縮放畫面以 macOS `screencapture` 截 Device Hub 畫布、AX 以 `snapshot-ui` 取；Closed 的版面量測用 Xcode 階層。
  - Device Hub 的 Device 選單「Enter Resize Mode」可拖曳把手連續縮放 Duo (iPad 為灰色)，以「Exit Resize Mode」回到原姿勢。
  - Open 下 `ui-automation swipe` 與 Device Hub 拖曳可能捲不動清單：改在 Closed 以 Xcode DeviceInteraction 操作後再展開 (選取跨姿勢保留)。
- **進系統設定用 `simulator launch-app --bundle-id com.apple.Preferences` 後 `snapshot-ui`／`tap`**，不需要 `computer-use`；設定頁的開關與滑桿不一定取得到 ref。

### 其他

- **macOS BSD `sed -E` 清尾隨空白用 `[[:space:]]+$`，不用 `[ \t]`**：`[ \t]` 會匹配字面的反斜線與 `t`，吃掉行尾的 t，落在註解或字串內時編譯器不會發現。

## 架構分層

### 依賴方向

- **`Core/` 與 `Shared/` 不引用 `Features/` 的任何型別**：依賴只能向下；Core 需要的 API client 放 `Core/Networking/`，領域層的 fallback 表放 `Core/Domain/`。
  - 組裝根例外：`App/Testing/` 的 `BLUITest*` 認得所有 feature，與 `App/AppLaunchConfigurator` 同層，不放 Core。
  - 只有程式碼依賴算違規，文件註解以反引號引用 Feature 符號不算。
  - `LayerBoundaryTests` 動態掃描 `Core/` 與 `Shared/` 守門，`App/` 刻意不掃。
- **`Shared/` 依 kit 屬 Core 層級，`Core/` 可以引用它**：例如 `Core/Formatters` 的樣式使用 `Shared/Localization` 的 `AppLanguage` 與 `CurrencyDisplayName`；`Shared/DesignSystem/` 反過來不使用 Core 的格式樣式 (見 `ios-design-system.md`)。
- **`Shared/DesignSystem/` 不引用 `Core/Domain/` 的領域型別，也不 import `ComposableArchitecture`**：可重用元件以 primitive 或 Design System 自有型別接收資料，架構相依留在 Feature 端。
  - `LayerBoundaryTests` 掃描 `Core/Domain/` 全部檔案的宣告名稱，並以變異驗證確認兩條守門真的會轉紅。
- **商業邏輯與資料計算 (彙總、分組、排序) 放 reducer 或可測試的 helper，給畫面顯示的格式化寫成 `FormatStyle` (見 `ios-design-system.md`)**，View (含 Swift Charts) 只負責呈現。

### Feature 之間

- **綁 store 的畫面只吃自己 feature 的 scoped store**：跨 feature 資料走根 feature 單向同步的唯讀投影，純顯示值 (如目前的 App 語言) 走建構參數。
  - `Features/` 內只有 `RootView` 與 `RootNavigationLayout` 可宣告根 store，由 `LayerBoundaryTests.filesDeclaringRootStore_功能目錄_僅由兩個根導覽宿主持有` 鎖住 (App 進入點 `BuyLedgerApp` 建立並持有根 store，不在掃描範圍)；`MoreView` 只持有 `MoreFeature` 的 scoped store。
  - 投影的變更監看集中在 `RootFeature.body` 尾端的連續 `onChange(of:)`，涵蓋訂單 (開團與「更多」的 `$orders`、總覽與分析的副本)、開團 (`orders.$campaigns`、總覽與分析的副本)、載入狀態 (「更多」的 `$ordersLoadState`、總覽與分析的副本)、偏好 (`appLock.isBiometricUnlockEnabled`、`dashboard.monthlyProfitGoalTWD`、`more.preferences`、`orders.defaultCurrency`、`orders.aiSummarySettings`) 與辨識類型 (`more.biometryType`)；漏掛一條會讓畫面顯示舊資料而不易察覺。
- **跨 feature 意圖由子層 reducer 以 delegate 交給根 feature**：畫面只送自身 Feature 的 `view` action，由 reducer 轉成 delegate；Root 的 view case 與子層 delegate case 呼叫同一個 `RootNavigationOperations` 方法 (如 `showOrders(customer:state:)`、`showCampaign(named:state:)`)，不以 `.send` 轉成另一個根 case，也不新增平行的根 action；`RootNavigationOperations` 不改「更多」的堆疊，「更多」的深連結送 `MoreFeature` 的請求 action。
- **父層不以 `.send` 或 reducer case 送出、攔截子層的 `.view(...)` action**。
- **父層要求子層載入或套用資料時送專用請求 action，子層是有 View 的容器也一樣**：請求只由父層送、子層 reducer 處理，不代替使用者互動。
  - Root 對 Orders 送 `rootRequest(OrdersRootRequest)` (`load`、`cascade`、`receiptStatusChange`、`storedOrdersApply`、`optionAdditionCompleted`)，由容器轉給載入、寫入或呈現子 Feature；需要父層處理的結果經 delegate 回報，其餘成功結果由共用資料觀察。
  - 例外：無 View 的呈現與導覽子 Feature (`OrdersPresentationFeature`、`OrdersDetailNavigationFeature`、`CampaignPresentationFeature`) 在同一次更新內必須完成的呈現與導覽 (Root 開新訂單、寫入結果關閉表單、顯示詳情、表單關閉收尾)，由容器直接呼叫子 State 的 `mutating` 方法；寫入失敗等一次性通知仍送 `noticeRequested` action，維持下一個 action 才呈現的時序。
- **子層啟動所需資料在建立 State 時帶齊，首幀不依賴額外的載入 action**：`BuyLedgerApp` 讀出的設定快照與 App 版本直接傳入 `RootFeature.State`；設定頁推入時由 `MoreFeature` 以偏好與辨識類型的投影建立 `SettingsFeature.State`。

### Reducer 與 State

- **Feature 過大、需要拆檔時依 `tca-architecture.md` 的拆分順序**：`Path`／`Destination` 移到 `<Name>+Path.swift`／`<Name>+Destination.swift` → 可獨立的流程抽成子 Feature 以 `Scope` 組合。
  - 沒有自己 View 的子 Feature 不設 `view` 分組，由父層轉送 (如 `QuoteRateFeature`、`PaymentMethodCorrectionFeature`、`OrdersPresentationFeature`、`RootLaunchFeature`)。
- **重複的計算或讀寫分派收進同域輔助型別**：
  - 依 kit「命名空間以成員為單位判斷」：只被一個型別呼叫的成員 (Feature 與它的 `State`、`Destination` 算同一個) 寫回該型別本體，不另立輔助 enum (「方便獨立測試」不算理由，測試改經呼叫端驗證)；被兩個以上型別呼叫時才收進無 case 的 enum，只放 `static func`，以明確參數溝通 (如 `OrderCategoryGroups`、`OrderStatusRules`)。
  - 需要依賴的讀寫分派放持有依賴值的 struct，由 reducer 以自己的 `@Dependency` 建立 (如 `LookupItemOperations`)。
  - 需要 reducer 解析後的時間與行事曆的操作放持有這兩個值的 struct，由 reducer 以注入的 `date.now`、`calendar` 建立 (如 `RootNavigationOperations`)。
  - 輔助型別不宣告 `@Dependency`，也不呼叫 `Date()`／`UUID()`／`Calendar.current`，由 reducer 解析後傳入；被它跨檔呼叫的 State 方法或靜態工廠要是 internal。
  - 投影擁有者 (含 `OrdersFeature`、`CampaignFeature`) 的主檔以外不接收 `inout` 容器 State，也不外傳可寫的共享引用：讀容器狀態產生結果的計算寫成主檔內容器 `State` 的方法，只回傳結果值 (如 `OrdersFeature.State.requestOutcome(for:context:formID:)`、`writeOutcome(for:)`)，由容器 reducer 套用，避免繞過投影與共享寫入守門。
- **主 switch 維持窮舉、零預設分支**：`TestSuiteIntegrityTests` 守門，不得改寫成 `default:` 換行再 `return .none` 等規避形式。
  - 因型別檢查逾時拆成多段 `Reduce` 時，段間以明列的 case 清單交出，不用預設分支；每段抽成具名方法，以 `Reduce(段名)` 組合。
- **草稿型別標 `@ObservableState`**：只標 `Equatable` 會退化成整張表單重繪；非同步載入的欄位不參與草稿相等比較，另以旗標追蹤。

### 錯誤與診斷訊息

- **自訂錯誤型別以 `underlying` 保留原始錯誤，不遵循 `Equatable`**：帶底層失敗的 case 宣告 `underlying: any Error & Sendable`，純分類 case (如 `APIError.http(statusCode:)`) 維持原形狀。
  - 框架錯誤 (SwiftData、Foundation、EventKit、URL loading、`DecodingError`) 一律 `error as NSError` 橋接：typed catch 拿到的是 `any Error`，`as NSError` 是唯一無條件成立且保留 domain、code、userInfo 的轉換。
  - App 自己定義的錯誤原樣承載、不橋接 (目前只有 `RecordDecodingError`)：橋接會把結構化欄位壓成字串，呼叫端與測試就無法 pattern-match。
  - App 自己判斷出的狀況不偽造 `NSURLErrorDomain` 等框架 domain，需要可辨識的診斷碼時用自有 domain (如 `com.leoho.BuyLedger.networking`)。
  - 只有真的顯示給使用者的錯誤型別才遵循 `LocalizedError` (目前只有 `PersistenceRecoveryError`，經 `PersistenceFailureFeature` 以無型別 catch 取 `localizedDescription`)。
- **使用者可見訊息與診斷輸出不內插完整 URL 或 `URLRequest`** (含 `absoluteString`／`description` 等攤平存取)：避免憑證外洩；`TestSuiteIntegrityTests` 以子字串比對守門，改名後再內插等迂迴寫法仍要人工複核。

### 寫法

- **View 內呼叫 State 上的 instance method 走 `store.state.method(...)`**，不透過 `@dynamicMemberLookup` 的 `store.method(...)`。
- **不用 `switch`／`if` 運算式賦值** (`let x = switch …`)：先宣告 `let x: T` 再於各分支賦值；在 `@ViewBuilder` 內與 result builder 衝突時抽成 helper。
- **不為補註解新增顯式 `init`**：能用合成的 memberwise init 就用；只有需要 `@ViewBuilder` trailing closure、無標籤的語意化參數、驗證、轉換或相依注入時才寫。

## 環境相依性與依賴注入

### Service、Client 與 Store

- **TCA 相依一律以 `DependencyValues` 的 key path 取用** (如 `\.orderService`、`\.buyLedgerDatabase`)：Feature 與 App 組合根取用 Service，Service 的 `liveValue` 以相同方式取得 Database、Client、Store 等技術相依。
- **Feature 的業務操作由 `Sendable` Service struct 提供，每個操作一個 closure**：`liveValue` 必須是 computed property 並以 key path 注入相依，不用 `static let` 固定第一次解析到的依賴。
  - Client 與 Store 只提供技術操作：`HTTPClient` 負責 HTTP 傳輸，`UserDefaultsStore` 只讀寫偏好值，`AppConfigurationStore` 只讀取並正規化 Info.plist 設定；設定 key 與快照組裝留在 `SettingsService`，API key 名稱留在使用端 (匯率是 `ExchangeRateEndpoint`；AI 摘要依供應商由 `AISummaryProvider.apiKeyConfigurationKey` 提供)。
  - 只有會失敗的操作才用 typed throws，不為符合型別樣板加 `throws` (如 `UserDefaultsStore`、`AppConfigurationStore`、`SettingsService.load`／`save`)。
  - effect 內把 Service 錯誤傳進 `Result<_, PersistenceError>` 時寫 `do throws(PersistenceError) { … } catch { … }`：一般 `do`／`catch` 的 `error` 是 `any Error`，編不過。
- **Feature 專屬 Service 只被所屬 Feature 引用**：Feature 之間的資料經父層投影或 delegate 交給，不直接取用他人的 Service。
- **每個 Feature 至多一個以資料庫為下層的 Service** (`Features/<Feature>/Data/` 內取用 `buyLedgerDatabase` 者)：同一交易要同時改主檔與訂單時，寫入必須在擁有者 Service 的同一次 `database.write` 內 (如 `LookupService.renameItem`、`CampaignService.renameCampaign`)。
  - 系統 framework 的 Service (`CalendarReminderService`、`OpenSettingsService`、`PhotoService`) 不以資料庫為下層，不計入。
  - 以上兩條與只有 `Features/Lookups/` 可寫入主檔目錄 (見 `ios-data-layer.md`) 由 `BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanTests.swift` 掃描 production 程式碼守門；`Core/` 的共用 Service 與 `App/` 組合根 (含 `App/Testing/`) 不受限。

### SwiftData 容器與範例資料

- **Production 的 SwiftData 容器在同一 process 只建立一個**：多個容器會讓同一 process 的資料狀態不一致 (即使 SQLite 同名)。現行由 `BuyLedgerDatabaseKey.liveValue` 從 `PersistenceContainer.bootstrap` 取得，遷移見「過渡例外」。
  - Service 透過 `@Dependency(\.buyLedgerDatabase)` 共用該 Database，不另建容器或存取全域單例；工廠函式 (`make`、`makeBootstrap`) 維持 `private`。
- **Production `liveValue` 不載入範例資料**，首次啟動是真正的空狀態；`LedgerOrder.sampleOrders`、`FxRateSnapshot.fallback` 只用於 Preview 與測試。
  - 不以 Database 為下層的 Service 由各自的 `previewValue` 提供固定假資料。
  - 以 Database 為下層的 Service 共用一個記憶體 Database，只 seed 一次 `LedgerOrder.sampleOrders` 與 `CurrencyCode.defaults` (幣別快取標成永不過期，Preview 不發網路請求)；其 `previewValue` 通過環境 assert 後回傳 `liveValue`。

### 時間、地區與識別碼

- **production code 走 `@Dependency`，不直接呼叫 `Date()`／`UUID()`／`Locale.current`／`TimeZone.current`／`Calendar.current`** (dependency 註冊處除外)。
  - Reducer 在 `// MARK: - Dependencies` 宣告 `@Dependency(\.date) private var date`，以 `date.now`、`uuid()` 取值。
  - 遵循 `View` 的型別 (含以 extension 遵循者) 本體不宣告 `@Dependency`，production 不引用 `Calendar.current`／`Calendar.autoupdatingCurrent`；由 `DependencyConventionScanTests` 的畫面規則掃描守門。
- **需要現在時間的衍生資料由 reducer 把注入值寫進 State 的 `dateContext`**，State 的 computed property 與畫面據此推導，不呼叫 `Date()`。
  - `OrderListFeature`、`CampaignListFeature` 在 `view(.task)` 與 `view(.retryTapped)` 寫入後再請容器載入，不能被載入去重略過；`OrderMergeFeature` 建立時帶入清單的 `dateContext`，缺少時由容器以注入值建立。
  - `DashboardFeature`、`InsightsFeature` 同樣在 `view(.task)` 與 `view(.retryTapped)` 覆寫後送 `delegate(.refresh)`；統計與 `screenState` 以記錄的日期推導，尚未記錄時顯示載入骨架。
  - App 回到前景 (`AppLockFeature` 的 `delegate(.didBecomeActive)`) 與系統重大時間變更 (Root 於 `view(.task)` 送 `.launch(.loadRequested)` 後，`RootLaunchFeature` 起監聽 `SignificantTimeChangeService`，以 `delegate(.significantTimeChanged)` 交 Root) 時，Root 以注入的 `date.now`、`calendar` 呼叫開團、訂單容器、首頁與分析頁的 `refreshDateContext` 重寫。

### 測試的相依

- **測試的相依預設值必須讓漏接設定立即失敗**：Service 的 `testValue` 每個 closure 都用 `unimplemented(...)`，有回傳值時給中性 `placeholder`，回傳 stream 時給立即結束的 stream。
  - Feature 測試只覆寫會呼叫到的 closure；直接測 Service 的 `liveValue` 時，明確注入所需 Client、Store 與 Database。
  - Client、Store、Database 不宣告 `testValue`，測試以 `withDependencies` 注入替身，避免誤連正式網路或資料庫。
- **測試的固定時間、行事曆與時區經 trait 一次注入** (`@Suite(.dependencies(TestEnvironment.fixDateEnvironment))` 或 `@Test(.dependencies(TestEnvironment.fixDateEnvironment))`，由 `TestEnvironment.fixDateEnvironment` 設定 `date`、`calendar`、`timeZone`，三者同為 UTC)：沒有固定時區時同一時間在不同機器會落在不同日期。
  - 例外：驗證「依注入的時區或曆法格式化」的測試，注入值要與執行環境不同才分得出注入值與裝置值 (如 `DaySectionTitleFormatStyleTests`、`FullTimestampFormatStyleTests` 的 `Pacific/Kiritimati` 與民國曆)，不套用固定值。
- **本專案屬於 kit「`DependenciesTestSupport` 造成 `Dependencies` 重複」的例外：測試 target 不連結它，`.dependencies(_:)` 由 `Support/DependenciesTrait.swift` 提供** (Xcode App 的 hosted 測試 target，連結後測試 log 出現 `Class _TtC12Dependencies… is implemented in both`、注入全部失效)；重複消失後依 kit 改回函式庫。

## ios-dev-kit 規範與專案差異

- **程式風格、排版、MARK 分區與新檔樣板一律依 `/ios-dev-kit`**：分區見 `references/formatting.md`，TCA Feature 型別見 `references/tca-architecture.md`，新檔從 `assets/templates/` 複製 (樣板選擇表見 `references/file-templates.md`)。
  - 改到的檔整檔對齊，不因只改一行延後；未改到的檔不順手重排。
  - 以下是本專案與 kit 不同或 kit 未涵蓋的規則。

### Feature 目錄

- **Feature 依 kit 分 `Presentation/`、`Domain/`、`Data/`，沒有內容的層不建資料夾**：根畫面放 `Presentation/Root/`。
  - 無畫面的子 Feature 也各自一個資料夾，資料夾名等於型別前綴 (如 `Presentation/CampaignLoad/`)。
  - 只給單一畫面用的子 View 放該畫面資料夾；跨畫面共用的放 `Presentation/Components/`；用到本 Feature 型別或離不開業務名詞的 `FormatStyle` 放 `Presentation/Formatting/`，其餘自訂樣式放 `Core/Formatters/` (kit「Formatters」)。自己型別的顯示文字與狀態樣式寫在該型別的主檔，不另開跨檔 extension (kit「Extension 的使用時機」)。
  - 檔案多的畫面資料夾再依用途分 `Views/`、`Queries/`、`Models/`、`Requests/`、`Plans/` 等子資料夾，Feature 本體留在畫面資料夾最上層 (如 `Orders/Presentation/OrderEdit/`)。
  - `Data/` 只平放 Service 主檔與只給 Service 內部用的型別，有多個 Service 也不分子資料夾：內部用的型別包含傳輸型別 (請求與回應的編解碼型別) 與依主檔種類拆出的讀寫輔助型別 (如 `LookupCatalogRecords`、`NameLookupRecords`、`PaymentMethodRecords`)。
    - 依主檔種類拆出的輔助型別命名為 `<Name>Records`：無 case enum，對外只放同步 `static func` (內部可另有 private 巢狀值型別與常數)，只在當次呼叫內使用呼叫端傳入的 `ModelContext`，不另取依賴、不保存 `context`、不自行 `save()` (kit「資料存取 helper」)。
    - 最外層入口限 Service 主檔的 `liveValue`、Database 實作與版本化 migration callback，Records 之間傳同一個 `context` 互呼也算；遷移專用的放 `Core/Persistence/` (如 `FeeBackfillRecords`)。
    - 內部 helper 依 kit「函式拆分」：只在一處使用、未達 15 行的寫回呼叫處；同一函式內重複 3 行以上、達 15 行的獨立演算法，或被兩個以上函式使用的，才留 `private static func`；local function 只用於同一函式內重複、需要捕捉外層變數、未達 15 行的邏輯。
    - 不宣告 `DependencyKey`、不以 `@Dependency` 取用資料庫；不以跨檔 extension 拆 Service (ios-dev-kit 明列避免)。
    - Service 的錯誤型別與交給 Presentation 的值型別放 `Domain/` (如 `OrderError`、`CampaignReminderLink`)。

### 測試

- **UI 測試以 `-BLUITest` 加一組 `-BLUITest<名稱>` 啟動參數指定資料與情境**，不用 kit 的 `-uiTesting` 加 `launchEnvironment["UITEST_SCENARIO"]`：參數由 `LaunchOptions` 組出、App 端 `BLUITestConfiguration` 解析，沒有 `-BLUITest` 時整套測試掛鉤都不生效。
  - 新增情境時在 `LaunchOptions` 與 `BLUITestConfiguration` 各加對應欄位，不改走環境變數；UIKit 本身認得的系統參數 (如 `-UIPreferredContentSizeCategoryName`) 只加在 `LaunchOptions`。
- **UI 測試型別繼承 `BLUITestCase`，啟動一律經 `launch(_:)`**，取代 kit 的 `launchApp()`：`BLUITestCase` 設定 `continueAfterFailure = false`，讓失敗在第一個失敗點停止。`LaunchPerformanceTests` 不經此路徑，見 `.claude/rules/ios-ui-tests.md`。
- **`wait*` 回傳 `Bool`，不加 `@discardableResult`**：kit `coding-style.md` 的「對齊系統 API」例外只限鏡像系統 API 的方法，套用到自訂的 `wait*` 是本專案的解讀，比照 `waitForExistence(timeout:)`；丟棄結果時編譯器會警告，呼叫端要處理結果。
- **UI 旅程測試允許多組 When／Then**：kit 原文「一個測試只允許一組 When／Then」，本專案只對跨步驟連續的旅程例外 (後一組 When 承接前一組留下的狀態，拆開會失去連續性)；每組 When 配自己的 Then，預期值仍寫字面值。前提型多組改寫成 Given，可拆型拆成各自的測試。

### 既有架構 (新程式碼沿用現行寫法)

- **`MoreFeature` 是 App 殼層的分頁宿主**，沒有自己的領域資料；它的 `Path` 引用其他 Feature 模組的 Feature 型別，視為 kit「跨 Feature 模組導航只在 App 層」的殼層例外，目錄暫留 `Features/More/`，待 App 殼層重整 (`RootFeature` 改名 `AppFeature`) 時一併調整。
- **設定寫入維持 reducer 內同步呼叫**：讓連續輸入依序保存，避免非同步效果重排快照。
- **供其他畫面使用的結果、State 比畫面活得久且以載入中旗標去重的讀取，或生命週期由 App 管理的 `Effect`，不依賴 `.task` 取消管理**：`.task` 只送出不等待，讀取由載入器去重，長效監聽以 `CancelID` 加 `cancelInFlight: true` 取代前一次；`ios-navigation.md` 的 `.task` 條目優先於 kit `tca-architecture.md` 的 Effect 條目 (監聽靠離開畫面取消、`CancelID` 只給使用者動作)。
  - 只該在畫面存在時執行的工作仍可等待 `finish()`，呼叫點要寫 `task-finish-exempt` 理由。

### 依 kit、例外先個案討論

- **`@Shared` 依 kit 規範，要用 `.inMemory` key 時先與使用者個案討論**：現行的 `.inMemory` key 有主檔目錄 `.lookupCatalog` 與幣別清單 `.currencyCodes`；另有容器內的無鍵共享資料，寫入責任見 `ios-data-layer.md`。
  - `OrdersFeature` 持有無鍵共享訂單，建立時把同一引用交給子層；只有 `OrdersLoadFeature` 與 `OrderWritesFeature` 在 reducer 內以 `withLock` 更新，容器不寫，清單與詳情只拿 `SharedReader`；載入狀態也由 `OrdersLoadFeature` 共享給容器與清單。
  - `CampaignFeature` 以無鍵 `@Shared` 持有開團、訂單投影、提醒連結與只看未收款；`MoreFeature.State.orders` 與 `MoreFeature.State.ordersLoadState` 是客戶頁讀取的訂單投影與訂單載入狀態投影。開團與「更多」的訂單投影及載入狀態投影僅由 Root 更新，不能與 Orders 的資料來源混用。
  - `OrdersFeature.State.campaigns` 是無鍵 `@Shared` 開團投影，清單以同一份 `SharedReader` 讀取；容器可寫，但只有 Root 在 reducer 內以 `orders.$campaigns.withLock` 同步，`Guards/ProjectionWriteBoundary/` 的守門測試 (`ProjectionWriteBoundary*Tests`) 守住訂單範圍的寫入、可寫引用外傳與重綁。
  - Root 的 `RootLaunchFeature` 載入幣別快取，非空才寫入 `.currencyCodes`；Orders 以 `@SharedReader(.currencyCodes)` 建立表單選項，讀取失敗或空結果保留原值。

### 過渡例外

局部改動沿用各項的現行位置與寫法，不順手遷移，避免混用架構。

- **待另開 change 縮減本節時處理 (與 `RootFeature` 改名 `AppFeature` 同一批)**：
  - 錯誤型別：Orders 的 Service 用 `OrderError`，Campaigns 與 Lookups 沿用共用的 `PersistenceError`，不另立 `<Feature>Error`。
  - Service 直接呼叫系統 framework (例如 EventKit、PhotosUI、LocalAuthentication、UIApplication)。
  - `AppLaunchConfigurator` 以參數預設值注入 `CrashDiagnosticsClient`，預設正式實作並可由呼叫端替換。
- **暫不遷移**：跨檔 extension 自己型別的既有檔 (`OrderStatus+Presentation`、`OrderDraft+WriteResult`、`LedgerOrder+OrderMutation`、`LedgerOrder+Samples`) 維持現狀；新程式不再新增這類檔。
- **已決定改依 kit、尚未遷移**：
  - `BLUITestHarness` 的可變 `static var modelContainer` 與 static I/O 函式，待連同 `AppLaunchConfigurator` 的啟動持有關係一起整理。
  - `PersistenceContainer.bootstrap` 以 `static let` 保存 production 容器，違反 kit「正式程式碼不以 `static` 保存 Database 與儲存容器」，待另開 change 改由 App 進入點建立一次、以 `prepareDependencies` 注入 Database，開啟結果直接傳給啟動流程；進入點先以 `RuntimeEnvironment` 判斷，只有正式啟動建立磁碟容器，Preview 沿用 `previewValue`、單元測試不注入、UI 測試依 `-BLUITest` 注入測試資料庫 (`prepareDependencies` 撤不回已開啟的磁碟資料庫)。遷移要驗證 `BuyLedgerApp.init` 與 `AppDelegate` 設定的執行順序、degraded 時的復原與畫面切換，以及 UI 測試 harness 不重複準備同一個依賴。

## 已裁定的產品決策

- **App 沒有資料匯出或備份出口，store 維持系統預設檔案保護等級 (裝置首次解鎖後可讀)**：store 含客戶姓名、備註與照片，此取捨由使用者裁定並接受，不是疏漏。
  - 未記錄的省略不得僅因無人反對就視為已接受，本條即是該項記錄。
  - store 開不起來時的救援是 `PersistenceFailureFeature` 把檔案搬到隔離備份目錄，不依賴匯出功能。
