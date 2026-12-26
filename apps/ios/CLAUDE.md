# iOS／iPadOS 平台指引

本檔記錄 `apps/ios` 隨時適用的硬規則與 gotcha；跨平台規範見根目錄 [`CLAUDE.md`](../../CLAUDE.md)，環境設定與 build／test 流程見本目錄 [`README.md`](README.md)。

只和特定目錄相關的規則放在根目錄 `.claude/rules/`，讀到相符檔案時自動載入：

| 規則檔 | 涵蓋 |
| --- | --- |
| `ios-data-layer.md` | 容器與注入、訂單寫入、跨檔不變式、SwiftData 遷移 |
| `ios-data-migration.md` | SwiftData 與共用資料庫：匯入、切換、雙寫、比對、對齊、回退、狀態檔、遠端紀錄 |
| `ios-navigation.md` | 根導覽與啟動、App 鎖定、呈現、焦點與鍵盤 |
| `ios-design-system.md` | Design System 結構、格式化與字級、色彩、系統元件 |
| `ios-accessibility-localization.md` | Dynamic Type、無障礙、本地化 |
| `ios-accessibility-identifiers.md` | `accessibilityIdentifier` 定位、常數命名、掛載位置 |
| `ios-integrations.md` | 外部 API、EventKit |
| `ios-firebase-privacy.md` | Firebase、隱私清單、簽署設定 |
| `ios-unit-tests.md` | TestStore、守門測試、效能與 snapshot 測試 |
| `ios-ui-tests.md` | XCUITest 測試碼：Page Object、失敗與停止、輸入與鍵盤、轉向 |

## 技術棧 gotcha

- **`SWIFT_DEFAULT_ACTOR_ISOLATION = nonisolated`，不改成 `MainActor`**：`MainActor` 會讓 SwiftData `@Model` 與 `@ModelActor` 編不過；需要主執行緒的型別個別標 `@MainActor`。
- **`$store.draft.name` 這類巢狀欄位綁定，SwiftUI 會寫回整個 `draft`，送出 `.set(\.draft, …)`**：TCA 的 `BindingAction ~=` 要求 key path 完全相等，reducer 的 `.binding(\.draft.name)` 永遠不成立。
  - 要對單一欄位的變更反應時，在 State 加可寫的 computed property 並讓畫面綁定它 (開團表單的 `CampaignEditFeature.State.draftName`，reducer 比對 `.binding(\.draftName)`)；其他欄位的變更走 `case .binding:`。
- **`Feature.State` 上顯式標註的 `Sendable` 是編譯期契約，不可當冗餘刪除** (`struct State: … Sendable` 與 `extension ….State: Sendable` 的宣告)：刪掉後 State 混入非 Sendable 成員也不會報錯，且沒有測試會轉紅。
  - 其餘 State 尚未統一標註是刻意保留的範圍，不要以此為由移除既有標註。
- **`MemberImportVisibility` 已開啟：只 `import ComposableArchitecture` 的檔 (如 reducer，不 `import SwiftUI`) 若寫 `TextState("…")` 字面值或插值，要另外 `import Foundation`**：字面值走 `LocalizedStringResource` 初始化器，缺 import 會編譯失敗。
  - `TextState` 一律直接寫字面值 (含插值)，不先組成 `String` 再傳入：`StringProtocol` 初始化器走 verbatim，不經本地化。
- **Apple 原生框架 (SwiftUI、SwiftData、Swift Charts、Xcode 工具鏈) 另查 Xcode 27 MCP 的 `DocumentationSearch`**：與其他文件矛盾時以建置或實測判定，判不出來才列出差異問使用者。

## 建置與開發指令

### 工具選擇

- **`mobilebuildmcp` 做不到或無法使用時改用 Xcode 27 MCP (`mcp__xcode__*`)**，原生指令的明文例外只有三項：
  - 發版一律跑 `scripts/upload-testflight.sh` (以 `xcodebuild archive`／`-exportArchive` 打包上傳，MobileBuildMCP 沒有對應工具)，不另寫 xcodebuild 指令。
    - 腳本不遞增 build 號，執行前先提交版號；代為上傳前先取得使用者確認。
    - KMP 遷移期間只在 `features/kmp-3.0.0` 執行，其他分支會被拒絕；唯一例外是以 `--renew=<tag>` 續期回退用的 build。
  - CI (`.github/workflows/ci.yml`) 以 `npm install -g mobilebuildmcp@<釘選版本>` 安裝 CLI，build 與 test 仍經它執行；升級 CLI 時同步更新釘選版本。
  - 唯讀讀取 result bundle：摘要用 `xcrun xcresulttool get test-results summary --path <bundle>`，匯出截圖等附件用 `xcrun xcresulttool export attachments --path <bundle> --output-path <資料夾>` (MobileBuildMCP 與 Xcode MCP 都沒有等價工具)。
- **實測橫向畫面用 Xcode 27 MCP 的 `orientation` 指令**：`mobilebuildmcp` 沒有轉向指令；Device Hub 的旋轉鈕只轉外框，Orientation 選單也不一定讓介面轉向 (iPad 會轉、iPhone 17 Pro Max 不會)，兩者都不能驗證橫向版面；`orientation` 讓介面跟著轉，並回傳完整的橫向截圖。
  - Xcode MCP 的裝置互動 (`DeviceInteraction*`) 只接受 iOS 27 以上的模擬器，與實機 XCUITest 無關。
  - 互動交給載入 `xcode-integration:device-interaction` skill 的子代理：以 `DeviceInteractionStartSession` (不綁 workspace) 開連線，`DeviceInteractionSynthesize` 帶 `activationBundleId` 操作；以結構檔的 `Application UI orientation` 與 Window frame 確認方向。
  - 建置走 `mobilebuildmcp` (`build-and-run` 裝好再連線)，不讓 Xcode 建置。
  - 首次使用要在 Xcode 授權 MCP：授權時開另一個空白專案，不開 BuyLedger 專案 (原因見下方 `Package.resolved` 條目)。
  - 連線回報 cannot be connected 時關掉 session，以新名稱重開：同名 session 短時間內不能重用；用完一定要 `DeviceInteractionEndSession`。
  - Device Hub 開著不影響 Xcode MCP 轉向。
- **會讓 Xcode 開啟 BuyLedger 的 Xcode MCP 工具 (如 `BuildProject`、`RunSomeTests`、`RenderPreview`) 用完要看 `git status --short`**：Xcode 開啟 BuyLedger 時可能刪除 `Package.resolved`。

### 專案檔與版號

- **只在發佈到 TestFlight 前把 `CURRENT_PROJECT_VERSION` +1，其餘建置 (build、build-and-run、裝到實機、test) 都不遞增**：同一版號上傳的 build 號不可重複，其他建置不散佈，遞增只製造雜訊。
  - 版號 (含 `MARKETING_VERSION`) 一律直接編輯 `project.xcproj`，App 與兩個測試 target 同步；不用 `agvtool` (寫死讀 `project.pbxproj`，不支援 JSON 格式)。
- **加 SPM 產品直接編輯 `project.xcproj`**，改完以 `mobilebuildmcp` 建置確認套件解析與連結。
  - 原始碼直接具名使用 TCA 傳遞相依的 API (如 `@Shared`／`SharedKey`) 時，該套件產品要加入 `BuyLedger` 與 `BuyLedgerTests` 的連結清單：只靠 `@_exported import` 會編譯通過、連結失敗 (`Undefined symbols ... nominal type descriptor`)。

### 模擬器建置

- **iOS 與 iPadOS simulator build 共用 `build.db`，要序列化 (`cmd1 && cmd2`)**：並行會 `database is locked`。
- **看詳細 build error 加 `mobilebuildmcp --log-level error <subcommand>`**，否則只回 `BUILD FAILED`。
- **模擬器以識別碼指定，先 `mobilebuildmcp simulator list` 查**，不寫死名稱；CI 找不到符合版本的執行環境時 job 要明確失敗，不退回舊版。
- **erase 模擬器是安全的復原手段**。

### UI 測試

- **單元與 UI 測試的本機執行預設跑模擬器**：iPhone 17 (iOS 27.2) 與 iPad Air 11-inch (M4) (iPadOS 27.2)，以 `mobilebuildmcp simulator list` 查到的識別碼固定同一台，走 `mobilebuildmcp simulator test`；單元測試 (含守門與 snapshot) 跑 iPhone 17，UI 測試兩台各跑一次。
  - 跑前執行 `mobilebuildmcp simulator-management set-appearance --simulator-id <模擬器識別碼> --mode light` 把外觀鎖淺色：snapshot 基準是 iPhone 17 iOS 27.2 模擬器淺色模式錄製的，自動外觀入夜切深色會讓整批 baseline 誤判失敗。
  - 跑 UI 測試前確認模擬器不在硬體鍵盤狀態，兩台都先單獨跑 `OrderEditKeyboardDismissUITests` 通過才算前提成立，重開模擬器後狀態可能回到硬體鍵盤 (處理方式見 `apps/ios/README.md`「Troubleshooting」的「模擬器硬體鍵盤狀態」)；失敗時先修環境，不改產品端鍵盤工具列。
  - 守門測試執行時會讀原始碼，執行期間不可改檔。
- **需要實機時 (硬體相依或使用者指定) 改跑 iPhone 12 (iOS 26.x)**：以 UDID 固定同一台，走 `mobilebuildmcp device test`。Automatic signing 的 device build 要帶 `-allowProvisioningUpdates -allowProvisioningDeviceRegistration`。
  - 實機前置：開啟 UI 自動化、未接硬體鍵盤、解鎖。
  - 讀 repo 原始碼的守門測試 (實機讀不到 Mac 上的檔案，一定失敗) 與 snapshot 測試仍跑 iPhone 17 iOS 27.2 模擬器。
- **完整 UI 主回歸只在 change 的最終驗收跑一次**：中途的 task 與合併各自已驗證過的分支，只跑實際改到區域的受影響類別，加上跨區跳轉進該區的測試與冒煙 `RootNavigationLaunchUITests`、`RootNavigationOrientationUITests`；各自驗證過的內容不必重跑。
  - 要跑完整回歸先說明理由並取得使用者同意；`.claude/hooks/full-ui-regression-guard.sh` 偵測到未指定類別的 UI 測試時會要求確認。
- **`BuyLedgerUITests` 走獨立 scheme**：`-only-testing` 跑 UI 測試要指定 `BuyLedgerUITests` scheme，指定 `--scheme BuyLedger` 會回「isn't a member of the specified test plan or scheme」。
  - 全功能回歸用 `--extra-args -only-testing:BuyLedgerUITests --extra-args -skip-testing:BuyLedgerUITests/LaunchPerformanceTests`，不靠 `--extra-args -testPlan` (CLI 會忽略、退回 scheme 預設的效能計畫)；單一類別用 `-only-testing:BuyLedgerUITests/<類別>`。
- **MCP `test_sim` 超過 30 分鐘沒有回應會被 Claude Code 中止，但 xcodebuild 仍在背景跑完**：一次送出的 UI 測試範圍控制在約 25 分鐘內 (iPad 比 iPhone 慢)；已被中止時不要重送，等 xcodebuild 行程結束後從回傳的 log 讀 `Executed … tests` 與 `** TEST EXECUTE SUCCEEDED **`。
- **session defaults 帶 `projectPath` 時，`mobilebuildmcp device test --test-products-path` 會回 `Mutually exclusive parameters provided: testProductsPath, projectPath`**：重用 test products 要拿掉 project 參數，或直接重新 build。
- **訂單編輯表單 TextField 偶發的「Activation point invalid」屬環境雜訊**：失敗的測試與元素在連續重跑間不一致即為雜訊，單獨重跑轉綠即可，不改測試碼或放寬斷言；同一條穩定重現才是真缺陷。
- **模擬器上轉向測試失敗且 App 視窗維持直向時，先重開模擬器再重跑，重開後仍失敗才是真問題**：模擬器長時間連續跑後，`XCUIDevice.shared.orientation` 可能只改變裝置方向、介面不轉，屬環境狀態，不是產品或測試缺陷。
  - 判別：轉向測試以「轉向後 App 視窗寬仍未大於高」(`XCTestCase+Orientation.swift` 的失敗訊息) 失敗，且單獨重跑同樣失敗；沒有特定測試類別會穩定觸發，不必逐類排查，也不改測試碼或放寬等待。
  - 重開模擬器的步驟見 `apps/ios/README.md`「Troubleshooting」的「重開模擬器」。

### `ui-automation` 實測

- **不用 `type-text` 輸入**：它走 Mac 當前輸入法，注音模式會轉換數字與英文字母，中文字直接被拒絕 (只支援美式鍵盤字元)。
  - 數字改點軟體數字鍵盤的按鍵元素；UI 測試碼內的輸入用 `XCUIElement.typeText`。
  - iPad 的數字鍵盤按鍵不在 `snapshot-ui` 內，也不可改用 `key-press`／`key-sequence`：硬體按鍵會讓模擬器進入硬體鍵盤狀態，軟體鍵盤不再出現，鍵盤相關 UI 測試整批失敗；到 Device Hub 切換 Simulate Hardware Keyboard 可恢復，重開模擬器後又會回來。iPad 上需要輸入數字的實測改寫成量完即刪的暫時 XCUITest。
- **`simulator launch-app` 會結束並重開 App**，不會把背景中的 App 帶回前景：驗證背景與前景改按 `ui-automation button --button-type lock`，再按兩次 `home` 喚醒並解鎖。
  - 一閃即過的畫面 (如自動解鎖) 用 `simulator record-video` 錄影逐格確認。
  - 回傳的 OSLog 檔只擷取啟動後一小段時間，Runtime Logs 檔 (stdout) 才持續到 App 結束：需要跨背景與前景觀察的暫時診斷用 `print`。
- **`--launch-args`／`--extra-args` 的純數字值會驗證失敗** (如 `-test-iterations 3`)，改用 `--json '{"launchArgs":[...]}'`／`--json '{"extraArgs":[...]}'`；每次以 `-BLUITest` 啟動都會用啟動參數覆寫保存的設定，驗證「重開後仍保留設定」要以正式模式啟動。
  - `-BLUITest` 模式會關閉 UIView 動畫：要看轉場或逐格確認動畫時加 `-BLUITestKeepViewAnimations`，或改用正式模式。
- **`snapshot-ui` 預設輸出的目標清單有數量上限，鍵盤按鍵常被截掉**：找不到元素時改讀 `--output json --verbose` 的 `elements` (含全部元素與 identifier)。
  - 選單展開時，被選單蓋住的同名元素 (如狀態膠囊與狀態選單項目) 仍在快照內：依標籤找 ref 時取選單項目，點到被蓋住的元素會觸發該座標上的選單項目。
- **列位於分頁列範圍下方時 `touch` 會點到分頁列**，先捲動讓目標露出再點。
- **sheet 內 `List` 最後一列的 `touch`／`tap` 可能回報成功卻沒觸發** (同一 sheet 其他列正常)：改以 XCUITest 驗證 (正式 UI 測試，或量完即刪的暫時測試)，不反覆重試。
- **iPad 模擬器多工模式維持「全螢幕 App」**：「視窗 App」模式下 `snapshot-ui` 取不到可及性樹。
- **進系統設定用 `simulator launch-app --bundle-id com.apple.Preferences` 後 `snapshot-ui`／`tap`**，不需要 `computer-use`；設定頁的開關與滑桿不一定取得到 ref。

### 其他

- **macOS BSD `sed -E` 清尾隨空白用 `[[:space:]]+$`，不用 `[ \t]`**：`[ \t]` 會匹配字面的反斜線與 `t`，吃掉行尾的 t，落在註解或字串內時編譯器不會發現。

## 架構分層

### 依賴方向

- **`Core/` 與 `Shared/` 不引用 `Features/` 的任何型別**：依賴只能向下；Core 需要的 API client 放 `Core/Networking/`，領域層的 fallback 表放 `Core/Domain/`。
  - 組裝根例外：`App/Testing/` 的 `BLUITest*` 認得所有 feature，與 `App/AppLaunchConfigurator` 同層，不放 Core。
  - 只有程式碼依賴算違規，文件註解以反引號引用 Feature 符號不算。
  - `LayerBoundaryTests` 動態掃描 `Core/` 與 `Shared/` 守門，`App/` 刻意不掃。
- **呼叫共用 Kotlin 程式碼，或以 Swift 實作它的介面時，先讀 [`shared/CLAUDE.md`](../../shared/CLAUDE.md) 的「對 Swift 公開的介面」、「非同步、串流與檔案」與「從 Swift 使用」**：例外、併發與物件釋放的行為和一般 Swift 型別不同，違反時可能編譯通過、執行時才終止 App。
- **`Shared/` 依 kit 屬 Core 層級，`Core/` 可以引用它**：例如 `Core/Formatters` 的樣式使用 `Shared/Localization` 的 `AppLanguage` 與 `CurrencyDisplayName`；`Shared/DesignSystem/` 反過來不使用 Core 的格式樣式 (見 `ios-design-system.md`)。

### Feature 之間

- **綁 store 的畫面只吃自己 feature 的 scoped store**：跨 feature 資料走根 feature 單向同步的唯讀投影，純顯示值 (如目前的 App 語言) 走建構參數。
  - `Features/` 內只有 `RootView` 與 `RootNavigationLayout` 可宣告根 store，由 `LayerBoundaryTests.filesDeclaringRootStore_功能目錄_僅由兩個根導覽宿主持有` 鎖住 (App 進入點 `BuyLedgerApp` 建立並持有根 store，不在掃描範圍)；`MoreView` 只持有 `MoreFeature` 的 scoped store。
  - 投影的變更監看集中在 `RootFeature.body` 尾端的連續 `onChange(of:)`：新增跨 feature 投影 (含 `@Shared` 投影) 要在此補一條；漏掛不會編譯失敗，只會讓畫面顯示舊資料而不易察覺。新增的監看放在關閉共用 Store 的那一條之前，它要留在最後才比對得到前面所有的變更。
- **跨 feature 意圖由子層 reducer 以 delegate 交給根 feature**：畫面只送自身 Feature 的 `view` action，由 reducer 轉成 delegate；Root 的 view case 與子層 delegate case 呼叫同一個 `RootNavigationOperations` 方法 (如 `showOrders(customer:state:)`、`showCampaign(named:state:)`)，不以 `.send` 轉成另一個根 case，也不新增平行的根 action；`RootNavigationOperations` 不改「更多」的堆疊，「更多」的深連結送 `MoreFeature` 的請求 action。
  - 接 `shared/` Store 的畫面 (如客戶頁、設定頁與 AI 摘要) 送意圖給 Store，父層以單一函式把 Store 的輸出轉成自己的 action (如 `MoreFeature.action(forCustomers:)`)；沒有輸出的畫面 (如匯率頁與報價頁) 輸出型別用 `Never`，不寫這個函式。
  - 上述「不新增平行的根 action」的例外是根分頁的 Store 輸出：Root 以 `dashboardOutput`、`insightsOutput` 接住。元素移除時還沒取走的輸出要補送，那時元素已經是 `nil`，不能再送 `.dashboard(.delegate(...))`。
- **接共用 Store 的畫面只收 `viewState` 與 `send`，有輸入欄或自己的呈現時改收 `SharedStoreHost`** (參考 `CustomersView`)：不持有 Store、不讀 Kotlin 的狀態，Preview 與快照才能直接傳入固定的值。
  - Kotlin 狀態只在 `<Feature>ViewState` 的 init 對映一次，內容都是 Swift 的值型別；金額讀不懂時是 `nil` 並記下欄位名稱，畫面顯示「—」。
  - `<Feature>ViewState`、`<Feature>StoreFactory` 和根畫面放同一個資料夾；handle 只由父 Feature 以工廠建立，放進它的 Path 或 State，移除元素時由 Root 統一關閉。
  - 測試以 `Mock<Feature>StoreFactory` 交出固定的狀態與輸出；真的 Store 只在 `SharedBridge/` 的測試建立。
- **新增接共用 Store 的畫面時，兩處漏掉不會編譯失敗**：新的狀態容器放 handle 時，`RootFeature.State.sharedStores` 要列出它，否則畫面關閉後 Store 不會立刻關閉，還沒取走的輸出也不會送達；新增只給 Debug 使用的 Kotlin 入口時，`scripts/embed-kotlin-shared.sh` 的名單要加上它。
- **父層不以 `.send` 或 reducer case 送出、攔截子層的 `.view(...)` action**。
- **父層要求子層載入或套用資料時送專用請求 action，子層是有 View 的容器也一樣**：請求只由父層送、子層 reducer 處理，不代替使用者互動。
  - Root 對 Orders 送 `rootRequest(OrdersRootRequest)`，由容器轉給載入、寫入或呈現子 Feature；需要父層處理的結果經 delegate 回報，其餘成功結果由共用資料觀察。
  - 例外：無 View 的呈現與導覽子 Feature (`OrdersPresentationFeature`、`OrdersDetailNavigationFeature`、`CampaignPresentationFeature`) 在同一次更新內必須完成的呈現與導覽 (Root 開新訂單、寫入結果關閉表單、顯示詳情、表單關閉收尾)，由容器直接呼叫子 State 的 `mutating` 方法；寫入失敗等一次性通知仍送 `noticeRequested` action，維持下一個 action 才呈現的時序。
  - 例外：訂單的寫入回應要在同一次更新內取消較舊的讀取並重新讀取，`OrdersFeature` 直接設定載入子 Feature 的 `isHoldingRefreshes` 並呼叫 `restartRefresh(sequence:state:)`；改成送 action 時，較舊的讀取會先蓋掉寫入的結果。
- **子層啟動所需資料在建立 State 時帶齊，首幀不依賴額外的載入 action**：`BuyLedgerApp` 讀出的設定快照與 App 版本直接傳入 `RootFeature.State`；設定頁由它的 `shared/` Store 在建立時讀出保存的偏好與辨識類型，`MoreFeature` 只傳入 App 版本。

### Reducer 與 State

- **沒有自己 View 的子 Feature 不設 `view` 分組，由父層轉送** (如 `PaymentMethodCorrectionFeature`、`OrdersPresentationFeature`、`RootLaunchFeature`)。
- **重複的計算或讀寫分派收進同域輔助型別**：
  - 需要依賴的讀寫分派放持有依賴值的 struct，由 reducer 以自己的 `@Dependency` 建立 (如 `LookupItemOperations`)。
  - 需要 reducer 解析後的時間與行事曆的操作放持有這兩個值的 struct，由 reducer 以注入的 `date.now`、`calendar` 建立 (如 `RootNavigationOperations`)。
  - 輔助型別不宣告 `@Dependency`，也不呼叫 `Date()`／`UUID()`／`Calendar.current`，由 reducer 解析後傳入；被它跨檔呼叫的 State 方法或靜態工廠要是 internal。
  - 投影擁有者 (含 `OrdersFeature`、`CampaignFeature`) 的主檔以外不接收 `inout` 容器 State，也不外傳可寫的共享引用：讀容器狀態產生結果的計算寫成主檔內容器 `State` 的方法，只回傳結果值 (如 `OrdersFeature.State.requestOutcome(for:context:formID:)`、`writeOutcome(for:)`)，由容器 reducer 套用，避免繞過投影與共享寫入守門。
- **主 switch 維持窮舉、零預設分支**：`TestSuiteIntegrityTests` 守門，不得改寫成 `default:` 換行再 `return .none` 等規避形式。
  - 因型別檢查逾時拆成多段 `Reduce` 時，段間以明列的 case 清單交出，不用預設分支；每段抽成具名方法，以 `Reduce(段名)` 組合。
- **草稿型別標 `@ObservableState`**：只標 `Equatable` 會退化成整張表單重繪；非同步載入的欄位不參與草稿相等比較，另以旗標追蹤。

### 錯誤與診斷訊息

- **自訂錯誤型別帶底層失敗的 case 宣告 `underlying: any Error & Sendable`** (`underlying` 與不遵循 `Equatable` 依 kit)：純分類 case (如 `APIError.http(statusCode:)`) 維持原形狀。
  - 框架錯誤 (SwiftData、Foundation、EventKit、URL loading、`DecodingError`) 一律 `error as NSError` 橋接：typed catch 拿到的是 `any Error`，`as NSError` 是唯一無條件成立且保留 domain、code、userInfo 的轉換。
  - App 自己定義的錯誤原樣承載、不橋接 (如 `RecordDecodingError`)：橋接會把結構化欄位壓成字串，呼叫端與測試就無法 pattern-match。
  - App 自己判斷出的狀況不偽造 `NSURLErrorDomain` 等框架 domain，需要可辨識的診斷碼時用自有 domain (如 `com.leoho.BuyLedger.networking`)。

### 寫法

- **View 內呼叫 State 上的 instance method 走 `store.state.method(...)`**，不透過 `@dynamicMemberLookup` 的 `store.method(...)`。
- **不用 `switch`／`if` 運算式賦值** (`let x = switch …`)：先宣告 `let x: T` 再於各分支賦值；在 `@ViewBuilder` 內與 result builder 衝突時抽成 helper。
- **不為補註解新增顯式 `init`**：能用合成的 memberwise init 就用；只有需要 `@ViewBuilder` trailing closure、無標籤的語意化參數、驗證、轉換或相依注入時才寫。

## 環境相依性與依賴注入

### Service、Client 與 Store

- **Client 與 Store 只提供技術操作**：`HTTPClient` 負責 HTTP 傳輸，`UserDefaultsStore` 只讀寫偏好值，`AppConfigurationStore` 只讀取並正規化 Info.plist 設定；設定 key 與快照組裝留在 `SettingsService` (和 `shared/` 的 `PreferencesCodec` 讀寫同一份內容，key 與格式要一起改，`preferences-cases` 案例檔比對兩邊)，API key 名稱留在使用端 (匯率是 `ExchangeRateEndpoint`；AI 摘要由 `shared/` 的供應商目錄 `AiSummaryProviderOption` 提供，`AISummaryProvider.apiKeyConfigurationKey` 要與它相同)。
  - 只有會失敗的操作才用 typed throws，不為符合型別樣板加 `throws` (如 `UserDefaultsStore`、`AppConfigurationStore`、`SettingsService.load`／`save`)。
- **Feature 專屬 Service 只被所屬 Feature 引用**：Feature 之間的資料經父層投影或 delegate 交給，不直接取用他人的 Service。
- **每個 Feature 至多一個以資料庫為下層的 Service** (`Features/<Feature>/Data/` 內取用 `buyLedgerDatabase` 者)：同一交易要同時改主檔與訂單時，寫入必須在擁有者 Service 的同一次 `database.write` 內 (如 `LookupService.renameItem`、`CampaignService.renameCampaign`)。
  - 系統 framework 的 Service (`CalendarReminderService`、`OpenSettingsService`、`PhotoService`) 不以資料庫為下層，不計入。
  - 以上兩條由 `BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanTests.swift` 掃描 production 程式碼守門；`Core/` 的共用 Service 與 `App/` 組合根 (含 `App/Testing/`) 不受限。

### SwiftData 容器與範例資料

- **Production 的 SwiftData 容器在同一 process 只建立一個**：多個容器會讓同一 process 的資料狀態不一致 (即使 SQLite 同名)。由 `BuyLedgerApp.init` 建立一次 `LaunchPersistence`，經 `AppLaunchConfigurator` 注入 `buyLedgerDatabase`、`persistenceStatus` 與遷移引擎；沒有注入時 `liveValue` 直接中止，不另開容器。
  - Service 透過 `@Dependency(\.buyLedgerDatabase)` 共用該 Database，不另建容器或存取全域單例；`makeBootstrap` 只由 `AppLaunchConfigurator` 呼叫，`make` 維持 `private`。
- **Production `liveValue` 不載入範例資料**，首次啟動是真正的空狀態；`LedgerOrder.sampleOrders`、`FxRateSnapshot.fallback` 只用於 Preview 與測試。
  - Preview 的記憶體 Database 只 seed 一次 `LedgerOrder.sampleOrders` 與 `CurrencyCode.defaults`，幣別快取標成永不過期，Preview 不發網路請求；`previewValue` 的寫法依 kit。

### 資料遷移 (SwiftData → 共用資料庫)

- **以哪一個資料庫為主只由版本內的常數 `PrimaryLedgerStore.current` 與遷移狀態檔決定**，不加 App 內的開關或遠端設定：在執行中改變，進行中的寫入會寫到已經不是主要來源的一邊。
- **切換到共用資料庫之後，不得清空、移開或重建它**：它是唯一最新的一份。只有使用者在阻擋畫面選擇「以舊資料繼續」時才移開，檔案仍保留。
- **每次出 build 之前以 2.7.0 的 tag 演練換回與再升級**，步驟見 `README.md` 的「換回 2.7.0」：2.7.0 的程式碼不會再改，只在目前的程式碼模擬驗不到它讀不讀得懂新的檔案。
- **對遷移的操作一律以 `MigrationService.send` 交給 `MigrationEngine`**，不直接呼叫匯入、移開共用資料庫或搬移檔案的程式：引擎一次只執行一項請求，同時執行兩項會互相改掉對方正在使用的檔案。其他規則見 `ios-data-migration.md`。

### 時間、地區與識別碼

- **production code 走 `@Dependency`，不直接呼叫 `Date()`／`UUID()`／`Locale.current`／`TimeZone.current`／`Calendar.current`** (dependency 註冊處除外)。
  - 遵循 `View` 的型別 (含以 extension 遵循者) 本體不宣告 `@Dependency`，production 不引用 `Calendar.current`／`Calendar.autoupdatingCurrent`；由 `DependencyConventionScanTests` 的畫面規則掃描守門。
- **需要現在時間的衍生資料由 reducer 把注入值寫進 State 的 `dateContext`**，State 的 computed property 與畫面據此推導，不呼叫 `Date()`。
  - 接 `shared/` Store 的畫面 (如總覽與分析) 不用 `dateContext`：共用模組在每次計算時自己讀取時間與曆法。
  - 清單 Feature 在 `view(.task)` 與 `view(.retryTapped)` 先寫入注入值，再請容器載入，不能被載入去重略過；由清單開出的子 Feature 建立時帶入清單的 `dateContext`。
  - App 回到前景與系統重大時間變更時，Root 經 `RootNavigationOperations.refreshDateContexts(state:)` 以注入的 `date.now`、`calendar` 重寫各容器的 `dateContext`；新增持有 `dateContext` 的容器要加進這個方法。

### 測試的相依

- **Service 的 `testValue` 依 kit 全部 `unimplemented`；回傳 stream 的 closure 以立即結束的 stream 當 placeholder**。

## ios-dev-kit 規範與專案差異

- **程式風格、排版、MARK 分區與新檔樣板一律依 `/ios-dev-kit`**：分區見 `references/formatting.md`，TCA Feature 型別見 `references/tca-architecture.md`，新檔從 `assets/templates/` 複製 (樣板選擇表見 `references/file-templates.md`)。
  - 改到的檔整檔對齊，不因只改一行延後；未改到的檔不順手重排。
  - 以下是本專案與 kit 不同或 kit 未涵蓋的規則。

### Feature 目錄

- **Feature 依 kit 分 `Presentation/`、`Domain/`、`Data/`，沒有內容的層不建資料夾**：根畫面放 `Presentation/Root/`。
  - 無畫面的子 Feature 也各自一個資料夾，資料夾名等於型別前綴 (如 `Presentation/CampaignLoad/`)。
  - 檔案多的畫面資料夾再依用途分 `Views/`、`Queries/`、`Models/`、`Requests/`、`Plans/` 等子資料夾，Feature 本體留在畫面資料夾最上層 (如 `Orders/Presentation/OrderEdit/`)。
  - `Data/` 只平放 Service 主檔與只給 Service 內部用的型別 (傳輸型別、依主檔種類拆出的 `<Name>Records`，以及遷移期間的 `<Feature>Mirror`、`<Feature>WriteBack` 與 `Shared<Feature>Adapter`)，有多個 Service 也不分子資料夾；Records 依 kit `file-templates.md`「data/Records.swift」，對外只放同步 `static func`，最外層入口限 Service 主檔讀寫 SwiftData 的實作 (`.swiftData(database:)`)、Database 實作與版本化 migration callback (Records 之間傳同一個 `context` 互呼也算)。

### 既有架構 (新程式碼沿用現行寫法)

- **`MoreFeature` 是 App 殼層的分頁宿主**，沒有自己的領域資料；它的 `Path` 引用其他 Feature 模組的 Feature 型別，視為 kit「跨 Feature 模組導航只在 App 層」的殼層例外，目錄暫留 `Features/More/`，待 App 殼層重整 (`RootFeature` 改名 `AppFeature`) 時一併調整。
- **設定的寫入只由 `shared/` 的設定頁 Store 執行，TCA 端讀 `RootFeature.State.preferences`**：Store 依修改的順序寫入，每次修改同時以 `delegate(.preferencesChanged)` 交給 Root，寫入結束後保存的內容和送出的不同 (例如寫入失敗) 時再送一次，App 鎖定、訂單預設幣別與 AI 摘要等 TCA 讀者才會得到保存的值；從別處寫入偏好時 Root 不會知道。
- **`.task` 與長效 `Effect` 的取消管理依 `ios-navigation.md` 的 `.task` 條目，優先於 kit `tca-architecture.md` 的 Effect 條目** (kit 寫監聽靠離開畫面取消、`CancelID` 只給使用者動作)。

### 依 kit、例外先個案討論

- **`@Shared` 依 kit 規範，要用 `.inMemory` key 時先與使用者個案討論**：現行的 `.inMemory` key 有主檔目錄 `.lookupCatalog` 與幣別清單 `.currencyCodes`；另有容器內的無鍵共享資料，寫入責任見 `ios-data-layer.md`。

### 過渡例外

局部改動沿用各項的現行位置與寫法，不順手遷移，避免混用架構。

- **待另開 change 縮減本節時處理 (與 `RootFeature` 改名 `AppFeature` 同一批)**：
  - 錯誤型別：Orders 的 Service 用 `OrderError`，Campaigns 與 Lookups 沿用共用的 `PersistenceError`，不另立 `<Feature>Error`。
  - Service 直接呼叫系統 framework (例如 EventKit、PhotosUI、LocalAuthentication、UIApplication)。
  - `AppLaunchConfigurator` 以參數預設值注入 `CrashDiagnosticsClient`，預設正式實作並可由呼叫端替換。
- **暫不遷移**：跨檔 extension 自己型別的既有檔 (`OrderStatus+Presentation`、`OrderDraft+WriteResult`、`LedgerOrder+OrderMutation`、`LedgerOrder+Samples`) 維持現狀；新程式不再新增這類檔。
- **已決定改依 kit、尚未遷移**：
  - `BLUITestHarness` 的 static I/O 函式，待連同 `AppLaunchConfigurator` 的啟動持有關係一起整理。

## 已裁定的產品決策

- **App 沒有資料匯出或備份出口，store 維持系統預設檔案保護等級 (裝置首次解鎖後可讀)**：store 含客戶姓名、備註與照片，此取捨由使用者裁定並接受，不是疏漏。
  - 未記錄的省略不得僅因無人反對就視為已接受，本條即是該項記錄。
  - store 開不起來時的救援是 `PersistenceFailureFeature` 把檔案搬到隔離備份目錄，不依賴匯出功能。
