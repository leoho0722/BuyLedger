# iOS／iPadOS 平台指引

本檔記錄 `apps/ios` 隨時適用的硬規則與 gotcha；跨平台規範見根目錄 [`CLAUDE.md`](../../CLAUDE.md)，環境設定與 build／test 流程見本目錄 [`README.md`](README.md)。

只和特定目錄相關的規則放在根目錄 `.claude/rules/`，讀到相符檔案時自動載入：

| 規則檔 | 涵蓋 |
| --- | --- |
| `ios-data-layer.md` | 容器與注入、帳本的讀取與寫入、跨檔不變式、SwiftData 遷移 |
| `ios-data-migration.md` | SwiftData 與共用資料庫：匯入、比對、切換、退役、啟動判斷與復原、狀態檔、遠端紀錄 |
| `ios-navigation.md` | 根導覽與啟動、App 鎖定、呈現、焦點與鍵盤 |
| `ios-design-system.md` | Design System 結構、格式化與字級、色彩、系統元件 |
| `ios-accessibility-localization.md` | Dynamic Type、無障礙、本地化 |
| `ios-accessibility-identifiers.md` | `accessibilityIdentifier` 定位、常數命名、掛載位置 |
| `ios-integrations.md` | 外部 API、EventKit |
| `ios-firebase-privacy.md` | Firebase、隱私清單、簽署設定 |
| `ios-unit-tests.md` | 依賴與替身、守門測試、效能與 snapshot 測試 |
| `ios-ui-tests.md` | XCUITest 測試碼：Page Object、失敗與停止、輸入與鍵盤、轉向 |

## 技術棧 gotcha

- **`SWIFT_DEFAULT_ACTOR_ISOLATION = nonisolated`，不改成 `MainActor`**：`MainActor` 會讓 SwiftData `@Model` 與 `@ModelActor` 編不過；需要主執行緒的型別個別標 `@MainActor`。
- **Apple 原生框架 (SwiftUI、SwiftData、Swift Charts、Xcode 工具鏈) 另查 Xcode 27 MCP 的 `DocumentationSearch`**：與其他文件矛盾時以建置或實測判定，判不出來才列出差異問使用者。

## 建置與開發指令

### 工具選擇

- **`mobilebuildmcp` 做不到或無法使用時改用 Xcode 27 MCP (`mcp__xcode__*`)**，原生指令的明文例外只有四項：
  - 發版一律跑 `scripts/upload-testflight.sh` (以 `xcodebuild archive`／`-exportArchive` 打包上傳，MobileBuildMCP 沒有對應工具)，不另寫 xcodebuild 指令。
    - 腳本不遞增 build 號，執行前先提交版號；代為上傳前先取得使用者確認。
    - 只在 `features/kmp-3.0.0` 或 `release/ios-3.0` 打包，其他分支會被拒絕；唯一例外是以 `--renew=<tag>` 續期回退用的 build。`--check-config` 只檢查本機設定、不打包，任何分支都能執行。
  - CI (`.github/workflows/ci.yml`) 以 `npm install -g mobilebuildmcp@<釘選版本>` 安裝 CLI，build 與 test 仍經它執行；升級 CLI 時同步更新釘選版本。
  - CI 的 `.github/scripts/boot-quiet-simulator.sh` 以 `xcrun simctl` 開啟模擬器並確認背景服務已停用 (MobileBuildMCP 不能等候開機完成，也不能在模擬器內執行指令)；App 開始用到清單內的系統服務時，把它從清單移除。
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
- **`Shared/` 屬 Core 層級，`Core/` 可以引用它**：例如 `Core/Formatters` 的樣式使用 `Shared/Localization` 的 `AppLanguage` 與 `CurrencyDisplayName`；`Shared/DesignSystem/` 反過來不使用 Core 的格式樣式 (見 `ios-design-system.md`)。

### Coordinator 與 Feature 之間

- **每個分頁一個 Coordinator，`AppCoordinator` 每個視窗一份**：分頁的 Coordinator 持有自己的 `path`、`sheet`、提示與共用 Store 的 handle，不引用其他分頁的 Coordinator。
  - 「更多」底下的 Feature 共用 `MoreCoordinator` 的堆疊，不另立 Coordinator：同一個分頁只有一個導覽堆疊。
  - 跨視窗共用的狀態 (啟動、App 鎖定、同意頁、寫入失敗通知、介面語言) 放在整個行程只有一份的 `AppSession`，不放進 `AppCoordinator`。
  - `AppCoordinator` 只由組裝根與根畫面使用 (`AppCoordinatorReferenceTests` 的允許清單守門)，其他畫面與分頁的 Coordinator 以注入的 `navigate` 交出目的地；分頁之間不互相引用由 `FeatureCoordinatorReferenceTests` 守門。
  - 目前的介面語言來自 `AppSession` 的狀態，只由 `RootView` 讀 `AppCoordinator.language`，再以建構參數往下傳；其他畫面使用這個參數或 `@Environment(\.locale)`，不從根 Coordinator 讀 (`AppCoordinatorLanguageReadTests` 守門)。
  - 常駐分頁 (總覽、訂單、開團、分析) 的 Coordinator 在 `tabSelected()` 與 `tabDeselected()` 把 `TabVisibilityChanged` 交給它的共用 Store：Store 在離開期間不重新計算，漏掉顯示的那一次會停在舊的內容。
- **`path` 的元素與 sheet 持有 `SharedStoreHandle`，以識別值比較**：Store 的壽命等於導覽元素，移除元素就關閉 Store。
- **關閉動畫期間可能收到下一個呈現要求的 Coordinator，要先保留要求** (目前是 `OrdersCoordinator`)：關閉完成前呈現的項目會被系統丟棄，寫法見 `.claude/rules/ios-navigation.md`。
- **Feature 之間不引用對方的 View**，畫面由 Coordinator 組合：例外是 `MoreCoordinator` 的 `Route`、`OrdersCoordinator` 呈現的 AI 摘要、App 殼層，以及總覽的最近訂單共用的 `OrderRowView`。沒有測試守門，審查時人工確認。
- **跨 Feature 的目的地只在 `AppCoordinator.navigate(to:)` 解讀**：畫面只送意圖給自己的 Store，Store 決定要去哪裡並送出輸出，分頁的 Coordinator 在 `receive(_:)` 以注入的 `navigate` 交給它。
  - 兩個平台共用同一組目的地 (`AppDestination`)：在畫面或分頁的 Coordinator 另外決定時，兩邊的導覽會不同。
- **處理輸出、目的地與 `Route` 的 `switch` 逐一列出每個 case，不寫 `default`** (`receive(_:)`、`AppCoordinator.navigate(to:)`、`<Feature>ViewOutput` 以 `output.sealedType()` 對映)：共用模組新增輸出或目的地時，才會由編譯器標出還沒處理的地方；用預設分支略過時，畫面沒有反應也沒有錯誤。沒有測試守門，審查時人工確認。
- **接共用 Store 的畫面只收 `viewState` 與 `send`，有輸入欄或自己的呈現時改收 `SharedStoreHost`** (參考 `CustomersView`)：不持有 Store、不讀 Kotlin 的狀態，Preview 與快照才能直接傳入固定的值。
  - Kotlin 狀態只在 `<Feature>ViewState` 的 init 對映一次，內容都是 Swift 的值型別；金額讀不懂時是 `nil` 並記下欄位名稱，畫面顯示「—」。
  - `<Feature>ViewState`、`<Feature>StoreFactory` 和根畫面放同一個資料夾；沒有輸出的畫面 (如匯率頁與報價頁) 輸出型別用 `Never`。
  - 工廠的 `make` 標 `@MainActor @Sendable`，正式的工廠由 `init(environment:)` 建立，不用 `MainActor.assumeIsolated`。
  - 工廠依分頁分組 (`OrdersStoreFactories`、`CampaignsStoreFactories`、`MoreStoreFactories`)，Coordinator 只收自己分頁的一組：新增畫面時把工廠加進所屬分頁的那一組，不把整份 `AppStoreFactories` 傳給分頁。
  - Coordinator 要寫單元測試 (如 `AppCoordinatorTests`、`MoreCoordinatorTests`)：導覽與呈現的規則只在這裡，沒有其他單元測試。測試以 `MockAppStoreFactories` 交出固定的狀態與輸出，真的 Store 只用在驗證對映與接線的測試 (如 `OrderEditStoreFactoryTests` 與 `SharedBridge/`)。
- **畫面的共用 Store 的 handle 只由 Coordinator 以工廠建立，放進它的屬性、`path` 或 `sheet`，每次改變都包在 `update(_:)`**：`SharedStoreOwner` 比對前後的 `sharedStores`，關閉移除的 Store 並補送還沒取走的輸出；沒有經過 `update(_:)` 時不會關閉。
- **新增接共用 Store 的畫面時，兩處漏掉不會編譯失敗**：Coordinator 有新的地方放 handle 時，它的 `sharedStores` 要列出，否則畫面關閉後 Store 不會立刻關閉，還沒取走的輸出也不會送達；新增只給 Debug 使用的 Kotlin 入口時，`scripts/embed-kotlin-shared.sh` 的名單要加上它。
- **第一個畫面需要的值在建立物件時就帶齊**：保存的語言由 `AppSessionStore` 建立時讀出，`AppSession` 的第一份狀態就有；App 版本由 `AppLaunchConfigurator.makeCoordinatorDependencies(legacyStore:ledger:notifyForeground:)` 傳入。等畫面出現才載入時，啟動會先以錯的語言顯示一次。

### 錯誤與診斷訊息

- **自訂錯誤型別帶底層失敗的 case 宣告 `underlying: any Error & Sendable`** (`underlying` 與不遵循 `Equatable` 依 kit)：純分類 case (如 `APIError.http(statusCode:)`) 維持原形狀。
  - 框架錯誤 (SwiftData、Foundation、EventKit、URL loading、`DecodingError`) 一律 `error as NSError` 橋接：typed catch 拿到的是 `any Error`，`as NSError` 是唯一無條件成立且保留 domain、code、userInfo 的轉換。
  - App 自己定義的錯誤原樣承載、不橋接 (如 `RecordDecodingError`)：橋接會把結構化欄位壓成字串，呼叫端與測試就無法 pattern-match。
  - App 自己判斷出的狀況不偽造 `NSURLErrorDomain` 等框架 domain，需要可辨識的診斷碼時用自有 domain (如 `com.leoho.BuyLedger.networking`)。

### 寫法

- **不用 `switch`／`if` 運算式賦值** (`let x = switch …`)：先宣告 `let x: T` 再於各分支賦值；在 `@ViewBuilder` 內與 result builder 衝突時抽成 helper。
- **標在型別、方法與計算屬性上的 `@MainActor`、`@ViewBuilder`、`@Test` 等標記獨立一行，多個時一行一個**：儲存屬性上的標記 (如 `@State`) 不受這條限制。
- **泛型參數加上限制後放不進一行時，限制改寫成同一行的 `where`，參數不逐行排開** (參考 `SharedStoreSource`)：這一行可以超過 100 字元。
- **closure 型別放不進一行時在參數的括號內換行** (參考 `SharedStoreSource.readIfChanged`)，不在冒號後面換行；沒有參數時維持一行，可以超過 100 字元。
- **不為補註解新增顯式 `init`**：能用合成的 memberwise init 就用；只有需要 `@ViewBuilder` trailing closure、無標籤的語意化參數、驗證、轉換或相依注入時才寫。

## 環境相依性與依賴注入

### Service、Client 與 Store

- **Client 與 Store 只提供技術操作**：`HTTPClient` 負責 HTTP 傳輸，`UserDefaultsStore` 只讀寫偏好值，`AppConfigurationStore` 只讀取並正規化 Info.plist 設定；設定 key 與快照組裝留在 `SettingsService` (和 `shared/` 的 `PreferencesCodec` 讀寫同一份內容，key 與格式要一起改，`preferences-cases` 案例檔比對兩邊)，設定的名稱留在使用端 (後端主機名稱是 `BackendClient.ConfigurationKey.host`)。
  - 只有會失敗的操作才用 typed throws，不為符合型別樣板加 `throws` (如 `UserDefaultsStore`、`AppConfigurationStore`、`SettingsService.load`／`save`)。
- **Feature 專屬 Service 只被所屬 Feature 引用**：每個畫面的共用 Store 自己讀取需要的帳本內容，不為了資料取用其他 Feature 的 Service。
- **帳本的讀寫由 `shared/` 的 repository 負責，Feature 不新增以資料庫為下層的 Service**：同一筆資料只有一個寫入的地方，同一次交易要同時改主檔與訂單的規則也只寫在那裡。
  - `Features/<Feature>/Data/Legacy…Reader` 只在匯入前後讀取 SwiftData 供比對，不寫入。
  - `PersistenceRecoveryService` 搬移打不開、讀不出來或寫不出備份的 SwiftData 檔案，是唯一以資料庫為下層的 Service。
  - 以上兩條由 `BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanTests.swift` 掃描 production 程式碼守門；`Core/` 的共用 Service 與 `App/` 組合根 (含 `App/Testing/`) 不受限。

### SwiftData 容器與範例資料

- **Production 的 SwiftData 容器在同一 process 最多建立一個，需要匯入時才建立**：多個容器會讓同一 process 的資料狀態不一致 (即使 SQLite 同名)。`BuyLedgerApp.init` 以 `AppLaunchConfigurator.prepareLegacyStore()` 取得還沒開啟的 `LegacyStore`，由它開啟一次並保管；不另建容器或存取全域單例。
  - 啟動時不先開啟：已經切換的裝置不需要它，打不開或開啟時終止都不應該擋住帳本。
  - `makeBootstrap` 只由 `AppLaunchConfigurator` 呼叫，`make` 維持 `private`。
- **正式 App 不載入範例資料**，首次啟動是真正的空狀態；`SampleLedger().orders`、`FXRateSnapshot.sample` 只用於 Preview 與測試。
  - Preview 的記憶體 Database 只 seed 一次 `SampleLedger()` 的 `orders` 與 `currencyCodes`，幣別快取標成永不過期，Preview 不發網路請求；`previewValue` 寫在型別的主檔，以 `#if DEBUG` 包住。

### 資料遷移 (SwiftData → 共用資料庫)

- **以哪一個資料庫為主只由遷移狀態檔決定**，不加 App 內的開關或遠端設定：在執行中改變，進行中的寫入會寫到已經不是主要來源的一邊。
- **切換到共用資料庫之後，不得自動清空、移開或重建它**：它是唯一最新的一份。只有使用者在阻擋畫面選擇並確認之後才移開，檔案仍保留。
- **退役的 SwiftData 不自動匯入、不刪除**：它只到停止寫回時為止 (狀態檔的 `legacyDataThrough`)，自動匯入會讓舊資料看起來像目前的帳本。要再匯入一次只能由使用者在復原畫面選擇，畫面要寫出資料截止的日期。
- **每次出 build 之前以之前的 build 演練換回與再升級**，步驟見 `README.md` 的「換回之前的 build」：它們的程式碼不會再改，只在目前的程式碼模擬驗不到讀不讀得懂新的檔案。
- **對遷移的操作一律以 `MigrationService.send` 交給 `MigrationEngine`**，不直接呼叫匯入、移開共用資料庫或搬移檔案的程式：引擎一次只執行一項請求，同時執行兩項會互相改掉對方正在使用的檔案。唯一的例外是使用者選擇把 SwiftData 的檔案移到備份目錄 (`recoverLegacyStore`)，由 `MigrationLaunchPreparer` 直接執行：SwiftData 打不開的失敗畫面出現時引擎不接受處置，執行期間畫面不能再選其他動作，做完一定要重新啟動。其他規則見 `ios-data-migration.md`。

### 時間、地區與識別碼

- **系統的時間、時區、曆法、語系、時鐘與識別碼只在 `App/AppPlatform.swift` 讀取**，其他物件一律由 `init` 或參數收到，不呼叫 `Date()`／`UUID()`／`Locale.current`／`TimeZone.current`／`Calendar.current`。
  - `AppPlatform` 是正式 App、UI 測試與 Preview 唯一的切換點，只在 `BuyLedgerApp.init` 建立一次；新增系統功能時加在它的屬性，不另外在 Feature 內建立。
  - 依賴一律由 `init` 傳入，不使用全域註冊，也不引入 ComposableArchitecture 與 swift-dependencies；共用物件的 `appSharedEnvironment()` 只由 `AppLaunchConfigurator` 呼叫。
  - 以上由 `DependencyConventionScanTests` 與 `MigrationOwnershipScanTests` 掃描正式程式碼守門，時間、曆法、時區與語系的規則也套用單元測試。
- **需要現在時間的內容由 `shared/` 的 Store 計算**：共用模組在每次計算時自己讀取時間與時區，回到前景與重大時間變更時經 `SharedAppEnvironmentEvents` 重新計算；畫面需要時間才能排版時 (如開團清單的分組標題) 使用狀態帶出來的值，不自己取得現在時間。

## ios-dev-kit 的適用範圍

- **`/ios-dev-kit` 只用於程式風格、排版與 Swift 語法**：命名、存取控制、optional、錯誤處理、concurrency 與註解見 `references/coding-style.md`，排版、MARK 分區與 import 順序見 `references/formatting.md`；新檔的檔頭與分區骨架從 `assets/templates/` 複製，測試的寫法也依 kit。
  - 改到的檔整檔對齊，不因只改一行延後；未改到的檔不順手重排。
- **正式程式碼的 `static` 條件比 kit 嚴格**：建立實例的工廠寫成 `init`，沒有狀態的 helper 寫成 instance 成員或輸入型別的 extension，不因為是純函式就用 `static`。只有下列情況才用 `static`：
  - 語言或框架要求的成員，例如 `VersionedSchema` 與 `FormatStyle` 的點語法；樣式用不到點語法時不加存取子。
  - 多個型別共用的具名常數，以及以字面值強制解包的常數 (如 `AppLanguage` 的隱私權網址)。
  - 現成的實例 (`previewValue`、`sample`、`makeSample(…)`)：改成 `init` 時，會和逐一成員的 `init` 分不出來。kit 的 `previewValue` 樣板要把 `RuntimeEnvironment.allowsPreviewStub` 改成 `RuntimeEnvironment().allowsPreviewStub`，它在這裡是 instance 成員。
- **架構、導覽、依賴注入與專案結構不依 kit，也不以 kit 判定違規**：kit 以純 Swift 的 App 為前提，由 Swift 的 ViewModel 與 Service 持有邏輯與資料；本專案的這些部分在 `shared/`，以本檔、`.claude/rules/` 與 `shared/CLAUDE.md` 為準。
  - 樣板內和這些規則不同的部分 (如 ViewModel、從環境取得 Service) 不使用。

## 專案結構

### Feature 目錄

- **Feature 分 `Presentation/`、`Domain/`、`Data/`，沒有內容的層不建資料夾**：根畫面放 `Presentation/Root/`。
  - 檔案多的畫面資料夾再依用途分 `Views/`、`Queries/`、`Models/` 等子資料夾，`<Feature>ViewState`、`<Feature>StoreFactory` 與輸出型別留在畫面資料夾最上層 (如 `Orders/Presentation/OrderEdit/`)。
  - `Data/` 只平放 Service 主檔、只給 Service 內部用的型別 (如傳輸型別)、轉接 `shared/` 介面的型別，以及遷移比對使用的 `Legacy…Reader`、`Shared…Reader` 與 `<Feature>ReadComparison`；有多個 Service 也不分子資料夾。

### 既有架構 (新程式碼沿用現行寫法)

- **`MoreCoordinator` 是 App 殼層的分頁宿主**，沒有自己的領域資料，目錄放在 `Features/More/`。分頁的 Coordinator 只有它可以在 `Route` 引用其他 Feature 的型別。
- **使用者的設定只由 `shared/` 的 Store 寫入** (設定頁，以及同意頁使用的 `AppSessionStore`)：`AppSessionStore` 觀察同一份偏好，介面語言與收集紀錄的選擇在寫入後立刻套用；其他地方不直接寫 `UserDefaults`，值的格式與寫入失敗的處理只在共用的偏好儲存。

### 過渡例外

局部改動沿用各項的現行位置與寫法，不順手遷移，避免混用架構。

- **待另開 change 處理**：
  - Service 直接呼叫系統 framework (例如 EventKit、PhotosUI、LocalAuthentication、UIApplication)。
- **暫不遷移**：跨檔 extension 自己型別的既有檔 (`LedgerOrder+OrderMutation`) 維持現狀；新程式不再新增這類檔。

## 已裁定的產品決策

- **App 沒有資料匯出或備份出口，store 維持系統預設檔案保護等級 (裝置首次解鎖後可讀)**：store 含客戶姓名、備註與照片，此取捨由使用者裁定並接受，不是疏漏。
  - 未記錄的省略不得僅因無人反對就視為已接受，本條即是該項記錄。
  - store 開不起來時的救援是在 `PersistenceFailureView` 確認後，由 `PersistenceRecoveryService` 把檔案搬到隔離備份目錄，不依賴匯出功能。
