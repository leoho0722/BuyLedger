# BuyLedger — Apple 平台 (iOS / iPadOS)

BuyLedger 的 Apple 平台實作。產品介紹與 monorepo 結構見 repo 根目錄的 [`README.md`](../../README.md)；本檔涵蓋開發環境設定、build / test 與架構速覽。

## 技術棧

- **Swift 6 + SwiftUI**：strict concurrency；導覽由 `@Observable` 的 Coordinator 決定，畫面狀態與商業邏輯在共用 Kotlin 模組的 Store，依賴一律由 `init` 傳入
- **SwiftData**：切換到共用資料庫之前的資料庫；切換之後 App 不再寫入，只有使用者選擇從舊資料重新匯入時才再開啟，檔案留在裝置上
- **[LeoKit](https://github.com/leoho0722/LeoKit)**：設計系統的 tokens 與元件，所有畫面都使用；`Shared/DesignSystem/` 只留 LeoKit 沒有提供的元件，以及這些元件自己使用的 token
- **Swift Charts**：Insights 頁的趨勢、類別與成本結構視覺化
- **EventKit**：開團訂購提醒寫入／移除系統行事曆 (`CalendarReminderService`)；因需移除既有事件而請求 full access
- **[LKAIKit](https://github.com/leoho0722/LKAIKit)**：訂單 AI 商品明細總結 (chat streaming，`AISummaryService` 經 LKAIKit 呼叫 Anthropic)
- **Firebase (Analytics／Crashlytics／Performance)**：使用者同意後才收集的使用情形、當機與執行速度的紀錄 (`TelemetryService`)
- **Firebase App Check**：向後端證明請求來自沒有被改過的 App (`FirebaseSetupClient`)；Release 用 App Attest，Debug 用除錯用的提供者
- **[swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing)**：UI 視覺迴歸測試
- **共用 Kotlin 模組 (`shared/`)**：與 Android 共用的畫面狀態、商業邏輯與資料存取，正式資料也存在它管理的共用資料庫 (SQLite)；以 Kotlin 的 Swift Export 產生 `BuyLedgerShared` 模組，說明見 [`shared/README.md`](../../shared/README.md)

Xcode 專案：`apps/ios/BuyLedger.xcodeproj`，scheme：`BuyLedger`。需要 **Xcode 27+** (專案檔 `project.xcproj` 是 Xcode 27 的 JSON 格式，Xcode 26 讀不到)，App 最低支援 **iOS / iPadOS 26.0**。

Xcode project 使用 file system synchronized groups，新增或搬移檔案請優先動實體資料夾，再用 build 驗證 target 仍正確包含來源與資源。

## 專案結構

```text
apps/ios/
├── BuyLedger.xcodeproj/          # Xcode 專案；project.xcproj (JSON 格式) 提交、xcuserdata/ 不提交
├── BuyLedger/                    # App source root
│   ├── App/                      # 進入點與組裝：BuyLedgerApp、AppDelegate、AppLaunchConfigurator、AppPlatform (系統時間、曆法、識別碼與系統功能的唯一來源)、AppCoordinator (每個視窗的根 Coordinator)、AppStoreFactories (共用 Store 的工廠，依分頁分組)、LaunchMode (正式啟動或測試)、LaunchLedger (接好資料遷移的共用資料庫與依它組成的操作)、LedgerBackgroundTime (進入背景時把寫入與遷移做完)、PlatformBindingsAssembly (組裝 shared/ 要的平台能力)
│   │   ├── Migration/            # MigrationAssembly (組裝資料遷移引擎)、MigrationRuntime
│   │   └── Testing/              # UI 測試啟動 harness (#if DEBUG，進入點 BLUITestHarness)
│   │       ├── Configuration/    # 啟動參數解析 (BLUITestConfiguration 與各參數可用的值)
│   │       ├── Seed/             # 種子資料組合 (BLUITestSeedProfile) 與各情境資料
│   │       ├── TestDoubles/      # 後端 (幣別清單、AI 憑證與模型選單)、照片快取等依賴替身，與共用 Store 的讀取失敗、寫入失敗
│   │       └── Overrides/        # UI 測試使用的 AppPlatform，依啟動設定換上替身
│   ├── Core/
│   │   ├── Domain/               # LedgerOrder、Campaign、FXRateSnapshot、CurrencyCode 等領域 model
│   │   ├── Persistence/
│   │   │   ├── Database/         # BuyLedgerDatabase (actor)、PersistenceContainer、BuyLedgerSchema (版本與遷移)、FeeBackfillRecords (費用回填)
│   │   │   ├── Records/          # SwiftData @Model Record
│   │   │   └── Errors/           # 持久化錯誤型別
│   │   ├── Authentication/       # BiometricAuthService (App 鎖定與設定頁共用的本機驗證)
│   │   ├── Currency/             # CurrencyMetadataService (幣別主檔快取)、ExchangeRateService (最新匯率)
│   │   ├── Storage/              # UserDefaultsStore、AppConfigurationStore (讀 Info.plist 設定)、KeychainCredentialStore (自填的金鑰)
│   │   ├── Networking/
│   │   │   ├── Client/           # HTTPClient (送出請求，不跟隨轉址，原樣交回內容與狀態碼) 與 APIError
│   │   │   └── Backend/          # BackendClient (呼叫 BuyLedger 後端的唯一出口)、取得 App Check token 的 AppCheckTokenSource、解開 AI 憑證的 AICredentialKeyPair 與 Responses/ 的回應型別
│   │   ├── Environment/          # RuntimeEnvironment (判斷 Preview／UI 測試／單元測試)
│   │   ├── Diagnostics/          # AppLogger、CrashDiagnosticsClient (啟動診斷的可替換介面)
│   │   ├── Firebase/             # FirebaseSetupClient (初始化 Firebase 與 App Check 的可替換介面)、AppAttestProviderFactory
│   │   ├── Telemetry/            # TelemetryConsent (使用者的選擇)、TelemetryService (依選擇開關 Firebase 的收集、送出資料遷移的摘要)、FirebaseTelemetryClient (唯一呼叫 Firebase 遙測 API 的地方)
│   │   ├── SharedBridge/         # 從 Swift 使用共用 Kotlin 模組：KotlinReference、命名空間別名、金額與時間的交換格式、列舉轉換與讀取紀錄的解碼
│   │   ├── Platform/             # 以 Swift 實作 shared/ 的平台能力介面，不引用 Feature 型別：偏好儲存、本機驗證、曆法、匯率、幣別清單、AI 憑證與模型選單、使用者自己的 AI 摘要金鑰，以及 Store 錯誤回報
│   │   ├── Migration/            # 匯入並切換到共用資料庫，以及資料不能使用時的處理 (見「架構速覽 › 資料遷移」)
│   │   │   ├── Engine/           # MigrationEngine：唯一執行遷移操作的地方，與遷移模式
│   │   │   ├── Launch/           # 啟動時決定匯入、切換、放行或阻擋主內容，並執行使用者在阻擋畫面選的動作
│   │   │   ├── State/            # MigrationStateStore：遷移狀態檔與序號檔
│   │   │   ├── Import/           # LegacyStore (需要匯入時才開啟 SwiftData)、讀取、掃描與匯入
│   │   │   ├── Comparison/       # 比對兩個資料庫，包含同一項讀取的結果比較
│   │   │   ├── Snapshot/         # 讀出兩個資料庫的帳本
│   │   │   ├── Checksum/         # 帳本的序列化與 checksum
│   │   │   ├── Backup/           # 匯入前的冷備份，與過期備份的清理
│   │   │   ├── Ledger/           # 共用資料庫的遷移狀態
│   │   │   └── Service/          # MigrationService (啟動流程與狀態頁使用)
│   │   ├── Formatters/           # 跨 Feature 共用的自訂 FormatStyle (如日期區段標題、頓號串接、幣別名稱)
│   │   └── Extensions/           # 系統型別的通用 extension (一型一檔，含台幣金額與最多一位小數百分比的 FormatStyle 存取子)
│   ├── Features/                 # 依功能切分的畫面，各分 Presentation／Domain／Data
│   │   ├── AISummary/            # 訂單 AI 商品明細總結 (LKAIKit／Anthropic 串流)
│   │   │   ├── Presentation/
│   │   │   │   └── Root/         # AISummaryView、畫面狀態與共用 Store 工廠 (串流過程由 shared/ 的 AI 摘要 Store 控制)
│   │   │   ├── Domain/           # AISummaryProvider (供應商清單) 與 AISummaryCredential (送給供應商的憑證)
│   │   │   └── Data/             # AISummaryService (依供應商與憑證種類建立 LKAIKit client) 與接給 shared/ 的 SharedAISummaryGenerator
│   │   ├── App/                  # App 殼層
│   │   │   ├── Presentation/
│   │   │   │   ├── Root/         # RootWindowView、RootView、RootNavigationLayout (原生根導覽)、寫入失敗通知
│   │   │   │   ├── AppSession/   # 所有視窗共用的啟動階段、App 鎖定與寫入失敗狀態，以及依啟動階段切換的 LaunchPhaseView
│   │   │   │   ├── LaunchBlock/  # 資料無法開啟時取代主內容的畫面，與準備中的畫面
│   │   │   │   ├── AppLock/      # 鎖定畫面 AppLockView
│   │   │   │   └── PersistenceFailure/ # 資料庫無法開啟時的復原畫面
│   │   │   ├── Domain/           # RootTab、AppScenePhase
│   │   │   └── Data/             # PersistenceRecoveryService、SignificantTimeChangeService、AppForegroundSignal，以及把前景與時間變更交給 shared/ 的 SharedAppEnvironmentEvents
│   │   ├── Campaigns/            # 開團管理
│   │   │   ├── Presentation/     # CampaignsCoordinator (詳情與表單)
│   │   │   │   ├── Root/         # CampaignView 與清單的共用 Store 工廠 (資料來自 shared/ 的開團 Store)
│   │   │   │   ├── CampaignList/ # 清單的畫面狀態與輸出
│   │   │   │   │   ├── Views/    # 列表、區段與列
│   │   │   │   │   └── Queries/  # 日期區段與分組
│   │   │   │   ├── CampaignDetail/ # 詳情畫面、畫面狀態與共用 Store 工廠
│   │   │   │   ├── CampaignEdit/ # 編輯表單、CampaignDraft、畫面狀態與共用 Store 工廠
│   │   │   │   ├── CampaignPresentation/ # 確認框與通知
│   │   │   │   ├── Components/   # 跨畫面共用的進度與金額排版元件
│   │   │   │   └── Formatting/   # CampaignSectionTitleFormatStyle 與狀態樣式
│   │   │   ├── Domain/           # 日期脈絡、提醒連結、行事曆權限與錯誤型別
│   │   │   └── Data/             # CalendarReminderService、OpenSettingsService 與接給 shared/ 的轉接，以及比對兩個資料庫使用的 LegacyCampaignReader、SharedCampaignReader、CampaignReadComparison
│   │   ├── Customers/            # 客戶名單
│   │   │   └── Presentation/
│   │   │       ├── Root/         # CustomersView、畫面狀態與共用 Store 工廠 (資料來自 shared/ 的客戶 Store)
│   │   │       └── Formatting/   # CustomerTierTitleFormatStyle
│   │   ├── Dashboard/            # 總覽頁
│   │   │   └── Presentation/         # DashboardCoordinator
│   │   │       ├── Root/         # 畫面狀態與共用 Store 工廠 (資料來自 shared/ 的總覽 Store)
│   │   │       │   └── Views/    # DashboardView 與各區段
│   │   │       └── Formatting/   # GoalProgressFormatStyle
│   │   ├── FX/                   # 匯率工具
│   │   │   └── Presentation/
│   │   │       └── Root/         # FXView、畫面狀態與共用 Store 工廠 (資料來自 shared/ 的匯率 Store)
│   │   ├── Insights/             # 趨勢分析
│   │   │   └── Presentation/         # InsightsCoordinator
│   │   │       └── Root/         # 畫面狀態與共用 Store 工廠 (資料來自 shared/ 的分析 Store)
│   │   │           └── Views/    # InsightsView 與五張分析卡
│   │   ├── Lookups/              # 主檔管理 (訂單來源／商品類別／付款方式／對帳狀態／費用項目)
│   │   │   ├── Presentation/
│   │   │   │   ├── Root/         # 商品類別與對帳狀態共用的畫面狀態與共用 Store 工廠 (資料來自 shared/ 的 Store)
│   │   │   │   │   └── Views/    # 共用管理頁與其呈現宿主
│   │   │   │   ├── OrderSourceManagement/、PaymentMethodManagement/、FeeItemManagement/ # 訂單來源、付款方式與費用項目各自的管理畫面、畫面狀態、共用 Store 工廠與呈現宿主 (資料來自 shared/ 的 Store)
│   │   │   │   ├── OrderSourceEditForm/、FeeItemEditForm/ # 訂單來源與費用項目的整筆編輯表單與它顯示的值
│   │   │   │   ├── Components/   # 管理畫面共用的列表、名稱編輯表單、沒有存成功的原因區段，以及呈現表單、刪除確認與失敗通知的宿主
│   │   │   │   └── LookupAddForm/ # 訂單來源的新增表單顯示的值
│   │   │   ├── Domain/           # LookupCatalog、主檔種類 (LookupCatalogKind／LookupManagedKind)、費用項目與訂單來源被拒絕或不合法的原因
│   │   │   └── Data/             # 比對兩個資料庫使用的 LegacyLookupReader、SharedLookupReader、LookupReadComparison
│   │   ├── More/                 # iOS「更多」分頁
│   │   │   └── Presentation/         # MoreCoordinator
│   │   │       └── Root/         # MoreView
│   │   ├── Orders/               # 訂單
│   │   │   ├── Presentation/     # OrdersCoordinator (詳情、表單、合併與 AI 摘要的呈現)
│   │   │   │   ├── Root/
│   │   │   │   │   └── Views/    # OrdersView (清單與詳情分欄宿主) 與窄版、寬版的欄位
│   │   │   │   ├── OrderList/    # 清單的畫面狀態、輸出與共用 Store 工廠 (資料來自 shared/ 的訂單清單 Store)
│   │   │   │   │   ├── Views/
│   │   │   │   │   └── Queries/  # 日期區段、類別與載入狀態的顯示值
│   │   │   │   ├── OrderDetail/  # 詳情的畫面狀態與共用 Store 工廠 (iPhone 推入與 iPad 詳情欄共用)
│   │   │   │   │   └── Views/
│   │   │   │   ├── OrderEdit/    # 新增與編輯表單的畫面狀態、綁定與共用 Store 工廠
│   │   │   │   │   ├── Views/    # 表單畫面與欄位
│   │   │   │   │   │   ├── Sections/ # 十個表單區段
│   │   │   │   │   │   └── Conflict/ # 存檔時發現訂單已被改過的比較畫面
│   │   │   │   │   └── Models/   # 表單顯示的值
│   │   │   │   ├── OrderEditPhotos/ # 表單的照片匯入、縮圖與檢視
│   │   │   │   ├── OrderFilter/  # iPhone 篩選 sheet
│   │   │   │   │   └── Views/
│   │   │   │   ├── OrderCategoryPicker/ # iPad 類別選擇器
│   │   │   │   ├── OrderMerge/   # 合併候選與照片挑選
│   │   │   │   ├── OrdersPresentation/ # 確認框與通知
│   │   │   │   ├── Components/   # 跨畫面共用的列、選單與類別篩選元件
│   │   │   │   └── Formatting/   # RevenueAndProfitFormatStyle 與狀態樣式
│   │   │   ├── Domain/           # 狀態規則、載入狀態與照片參照等訂單領域型別
│   │   │   └── Data/             # PhotoService、OrderPhotoLoader (讀照片並核對內容)，以及比對兩個資料庫使用的 LegacyOrderReader、SharedOrderReader、OrderReadComparison
│   │   ├── Quote/                # 報價試算
│   │   │   └── Presentation/
│   │   │       └── Root/         # QuoteView、畫面狀態與共用 Store 工廠 (計算與資料來自 shared/ 的報價 Store)
│   │   └── Settings/             # 設定
│   │       ├── Presentation/
│   │       │   ├── Root/         # SettingsView、畫面狀態與共用 Store 工廠 (偏好的讀寫與 App 鎖定的啟用驗證在 shared/ 的設定頁 Store)
│   │       │   ├── AIKeyEditor/  # 輸入 AI 摘要金鑰的 sheet
│   │       │   └── MigrationStatus/ # 資料遷移狀態頁
│   │       ├── Domain/           # SettingsSnapshot
│   │       └── Data/             # SettingsService
│   ├── Shared/
│   │   ├── SharedStore/          # 畫面接 shared/ 的 Store 用的宿主、handle、容器 View、導覽目的地與 SharedFieldReader (讀出金額與代碼，讀不懂時回報)
│   │   ├── Localization/         # AppLanguage、CurrencyDisplayName (幣別查表與選擇器設定)
│   │   └── DesignSystem/
│   │       ├── Foundations/      # 色彩、字級、間距等 token 與 ViewModifiers/
│   │       └── Components/       # 可重用元件，依類型分 Cards、Charts、Forms、Images、Pickers、Progress、States
│   └── Resources/                # Info.plist、PrivacyInfo.xcprivacy、字串目錄、assets 與設定範本 (見「開發環境設定」)
├── BuyLedgerAccessibilityIDs/    # UI 測試 identifier 常數 (BLAccessibilityID+<區域>.swift，同時編入 App 與 UITests)
├── BuyLedgerTests/               # 單元測試，鏡像正式程式碼目錄
│   ├── Features/<Feature>/、Core/、Shared/、App/Testing/ # 對應正式程式碼同名目錄的測試
│   ├── AccessibilityIDs/         # BLAccessibilityID 測試
│   ├── Guards/                   # 原始碼掃描與守門測試；多檔的守門分 AccessibilityIdentifier、DependencyConvention、DesignSystemSourceScan、LayerBoundary、LocalizationCatalog、ServiceOwnership、UITestConvention、VisualTokenScan，共用掃描器在 Scanning/
│   ├── SnapshotTests/            # snapshot 測試；baseline 在 __Snapshots__/<測試檔名>/
│   ├── Parity/                   # 公式與帳本 checksum 對照資料的錄製與比對 (資料在 shared/fixtures/)，各主題的輸入與計算在 Subjects/，匯率、幣別清單、AI 憑證、AI 摘要的失敗分類、偏好與 AI 供應商目錄的案例測試在 Platform/，帳本的序列化在 Dataset/
│   ├── SharedBridge/             # 從 Swift 呼叫共用 Kotlin 模組的測試
│   ├── StoredContent/            # 在 Keychain、UserDefaults 與 App 容器搜尋文字的工具與它的測試，用來確認憑證沒有寫到裝置上
│   ├── Mocks/                    # Database、HTTPClient、偏好與設定來源、資料遷移的操作、共用模組的平台能力、共用 Store 與各畫面 Store 工廠的 Mock、MockURLProtocol 與 MockChatURLProtocol (AI 摘要的請求替身，以憑證分辨請求)
│   ├── Fixtures/                 # 測試用固定資料
│   └── Support/                  # TestEnvironment (固定的時間與曆法)、各依賴未設定時呼叫就失敗的 `.unset` 替身、TestErrors、TestPaths、以主題命名的共用資料 (如 SnapshotTestData)、共用的 <Base>TestSupport，以及持有依賴、會讀寫資料的測試支援 (如 SharedTestLedger)
├── BuyLedgerUITests/             # XCUITest
│   ├── Support/                  # 共用 helper 平放：自有型別一型一檔，系統型別擴充為 <Type>+<Feature>.swift (操作、等待、斷言、版面、開團流程與種子固定值)
│   ├── Screens/                  # Page Object，依區域分 App、Orders、Campaigns、Dashboard、Insights、Customers、More、Tools，跨區共用的放 Shared
│   └── Tests/                    # 流程、冒煙 (Smoke) 與效能 (Performance) 測試，依功能分組 (Orders 再分 Filters、Regular、Edit、Detail；跨功能的導覽連續性與版面檢查放 Navigation，跨功能的輸入欄焦點放 Forms)
├── scripts/                      # upload-testflight.sh (Release 打包並上傳 TestFlight)、upload-testflight-tests.sh (測試前者的檢查)、legacy-store-audit.sh (盤點從備份取出的資料庫)、embed-kotlin-shared.sh (建置時編譯 shared/)
├── BuyLedger.xctestplan          # 單元測試計畫
├── BuyLedgerUITests.xctestplan   # UI 主回歸測試計畫
└── BuyLedgerUITests-Performance.xctestplan  # UI 效能測試計畫 (啟動量測)
```

## 開發環境設定

需要 Xcode 27+ 與 `mobilebuildmcp` CLI (`npm install -g mobilebuildmcp@<版本>`，版本與 `.github/workflows/ci.yml` 的 `MOBILEBUILDMCP_VERSION` 相同)，以及 **JDK 25** (例如 [Temurin](https://adoptium.net/temurin/releases/?version=25))：每次建置都會先以 Gradle 編譯 [`shared/`](../../shared/README.md) 的共用程式碼。只建置 iOS App 不需要 Android SDK。

### 1. 後端的主機名稱 (Config.xcconfig)

App 的設定值透過 `Config.xcconfig` 注入，目前只有一項：

| 變數 | 用途 | 取得位置 |
| --- | --- | --- |
| `BACKEND_HOST` | BuyLedger 後端的主機名稱，匯率、幣別清單、AI 摘要的憑證與模型選單使用；Debug 連測試環境，Release 連正式環境 | [`apps/backend/README.md`](../backend/README.md) 的「查詢 API 的主機名稱」 |

**這裡的值會進入安裝檔或打包的 log，不可以放供應商的 Key**：匯率供應商的 Key 只放在後端，AI 摘要的憑證由後端發放。

1. 複製範本 (`Config.xcconfig` 已列入 `.gitignore`，**請勿提交**)：

   ```bash
   cp apps/ios/BuyLedger/Resources/Config.example.xcconfig apps/ios/BuyLedger/Resources/Config.xcconfig
   ```

2. 編輯 `Config.xcconfig`，填入後端的主機名稱，不含 `https://` 與路徑：xcconfig 把 `//` 當成註解，寫完整網址會被截斷。

   ```text
   BACKEND_HOST[config=Debug] = your-test-host
   BACKEND_HOST[config=Release] = your-production-host
   ```

既有開發者：在本機的 `Config.xcconfig` 加上 `BACKEND_HOST` 的兩行，並移除以前的兩把 Key；沒有移除時，上傳腳本會拒絕打包。

設定在 build 時寫入產物：`Config.xcconfig` 掛在 app target 的 Debug 與 Release config，`Info.plist` 以 `$(BACKEND_HOST)` 引用，執行期由 `AppConfigurationStore` 從 `Bundle.main` 讀回 (空字串或未展開的 `$(KEY)` 視為未設定)。沒有填主機名稱時 App 仍可啟動：匯率工具、報價頁與 AI 總結面板顯示網路連線異常；在設定頁儲存自己的 AI 摘要金鑰時，仍可產生摘要。

後端的請求以 `X-Firebase-AppCheck` 標頭帶 App Check token。AI 摘要的憑證由後端加密發放，只放在記憶體，由 LKAIKit 依種類放在對應的標頭 (Anthropic 的 access token 是 `Authorization: Bearer`，API Key 是 `x-api-key`)。兩者的網址都不含憑證與 token。

持有裝置的人可以取出後端發放的憑證，這是已評估並接受的風險：它最多 1 小時後失效。成立的前提與前提不成立時的做法見 [`.claude/rules/ios-integrations.md`](../../.claude/rules/ios-integrations.md) 的「外部 API」。

#### 內建 Key 的舊版 App

3.0.0 (427) 與更早的版本內建 ExchangeRate-API 與 Anthropic 的 Key，直接連這兩個供應商。這些版本在 TestFlight 已設為過期，平常不再重新打包；唯一的例外是「[換回之前的 build](#換回之前的-build)」需要的 2.7.0：

- **Anthropic 的 Key 已撤銷**：後端不使用這把。
- **ExchangeRate-API 的 Key 沿用**：後端用的是同一把，停用它會讓目前的 App 也無法更新匯率。疑似外洩時依 [`apps/backend/README.md`](../backend/README.md) 的「ExchangeRate-API Key 疑似外洩」處理。

這些版本的打包 log (`apps/ios/build/testflight/`) 與 archive (`~/Library/Developer/Xcode/Archives/`) 含有 Key，不要分享，用不到時刪除。

### 2. Firebase 設定 (GoogleService-Info.plist)

從 Firebase Console 下載 `GoogleService-Info.plist`，放到 `apps/ios/BuyLedger/Resources/` (已列入 `.gitignore`)，並移除其中的 `IS_ANALYTICS_ENABLED` (在 iOS 無效，留著會讓人誤以為能關閉 Analytics)。缺少這個檔時 Crashlytics 的 build phase 會讓 build 失敗，一般啟動也會在 `FirebaseApp.configure()` 崩潰 (單元測試與 UI 測試模式略過 Firebase 初始化)。

同目錄的 `GoogleService-Info.example.plist` 是只給 CI 用的佔位範本，**本機開發請勿拿它覆蓋真實的 `GoogleService-Info.plist`**。產品組合與隱私清單的規則見 [`.claude/rules/ios-firebase-privacy.md`](../../.claude/rules/ios-firebase-privacy.md)。

#### App Check debug token (模擬器連後端)

模擬器不支援 App Attest，Debug 建置改用 debug token 向後端證明身分，沒有在 Firebase 登記過的 token 會被拒絕，匯率工具顯示「無法完成 App 驗證」。每台模擬器預設各自產生一個，清除模擬器後就會換新，所以固定使用同一個，存放在 macOS 鑰匙圈：

1. 在 Firebase Console → Security → App Check → Apps → BuyLedger 的 iOS App → ⋮ → Manage debug tokens 新增一個 token，由主控台產生內容並複製。
2. 存進鑰匙圈，執行後貼上 token (輸入時不會顯示)：

   ```bash
   security add-generic-password -U -a simulator -s com.leoho.BuyLedger.app-check-debug-token -w
   ```

3. 以正式模式啟動已安裝的 App，腳本會把 token 放進環境變數 `AppCheckDebugToken`：

   ```bash
   BL_SIM=<模擬器識別碼> BL_OUT=<暫存資料夾> .claude/skills/verify/scripts/sim-ui.sh launch
   ```

- `build-and-run` 與直接點 App 圖示都不會帶入 token，建置後要再以第 3 步啟動一次。從 Xcode 執行時，在自己複製的 scheme 加上同名的環境變數，並取消勾選 Shared；**不要加在 repo 內共用的 scheme，那會把 token 提交出去**。
- **debug token 等同通行證，也能通過正式環境的驗證**：不寫進檔案、log、對話、issue 或 PR，外流時在同一個主控台畫面刪除並換新。
- 換來的 App Check token 會保留 1 小時，剛成功連線過的模擬器換成錯的 debug token 也不會立刻失敗。

### 3. Build & Run

日常 build / run / test 用 `mobilebuildmcp` CLI；結構化測試結果與需要中斷長時間操作的情境改用它的 MCP server (`mobilebuildmcp mcp`)。UI 自動化走 CLI 的 `ui-automation` 子指令 (MCP server 預設未啟用這個 workflow)。下列指令一律從 repo 根目錄執行：

```bash
# 查詢模擬器識別碼 (名稱會隨 Xcode 版本變動，以識別碼指定)
mobilebuildmcp simulator list

# 在 iPhone 或 iPad 模擬器建置並啟動
mobilebuildmcp simulator build-and-run \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedger \
  --simulator-id <模擬器識別碼>
```

App target 的第一個建置步驟「Run Script: Embed Kotlin Swift Export」執行 `apps/ios/scripts/embed-kotlin-shared.sh`：確認 JDK 版本後，在 `shared/` 執行 Gradle 產生 `BuyLedgerShared` 模組。第一次建置要下載 Kotlin/Native 編譯器並完整編譯，需要幾分鐘；之後沒有改到 `shared/` 時由 Gradle 略過。App target 的 `ENABLE_USER_SCRIPT_SANDBOXING` 因此設為 `NO`：這個步驟要讀寫 `shared/` 與使用者目錄下的 Gradle 快取，沙箱會擋下。

> ⚠️ iOS 與 iPadOS 兩個 simulator build 共用同一份 `DerivedData/.../XCBuildData/build.db`，**不可並行 build**，請序列化 (`cmd1 && cmd2`) 以避免 `database is locked`。
>
> ⚠️ build 失敗時 CLI 預設只回 `BUILD FAILED`；用 `mobilebuildmcp --log-level error <subcommand> ...` 取得實際 diagnostic。

### 4. 執行測試

三份測試計畫的語言／地區都鎖 zh-Hant／TW (不隨模擬器系統設定變動)，覆蓋率只統計 App target。

單元測試 (`BuyLedger` scheme，`BuyLedger.xctestplan`) 本機預設在 iPhone 17 iOS 27.2 模擬器執行 (含守門與 snapshot 測試)：

```bash
# 查詢模擬器識別碼
mobilebuildmcp simulator list

mobilebuildmcp simulator test \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedger \
  --simulator-id <iPhone 17 iOS 27.2 模擬器識別碼>

# 只跑單一類別，例如 snapshot
mobilebuildmcp simulator test \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedger \
  --simulator-id <iPhone 17 iOS 27.2 模擬器識別碼> \
  --extra-args -only-testing:BuyLedgerTests/SnapshotDashboardTests
```

需要實機時改用 `mobilebuildmcp device test --device-id <裝置識別碼>` (iPhone 12，以 `mobilebuildmcp device list` 查詢)；讀 repo 檔案的測試 (`*ScanTests`、`*GuardsTests`、`LayerBoundaryTests`、`LegacyStoreAuditScriptTests`、`ParityFixtureTests`、`*StoreParityTests`、`*CaseTests`，以及讀 `shared/backend-contract/` 樣本的 `BackendClientTests`、`BackendRateTests`、`ExchangeRateServiceTests`、`CurrencyMetadataServiceTests` 等) 與 snapshot 測試在實機一定失敗，以 `--extra-args -skip-testing:BuyLedgerTests/<類別>` 排除後仍在模擬器跑。

Snapshot baseline 第一次跑會自動 record 並回報 fail (屬正常)，確認視覺正確後 commit baseline；之後變更若與 baseline 不符會 fail。snapshot 跑在模擬器時先把外觀鎖淺色 (`mobilebuildmcp simulator-management set-appearance --simulator-id <模擬器識別碼> --mode light`)，否則自動外觀入夜切深色會讓整批 baseline 失敗。守門測試會讀原始碼，執行期間不可改檔。拍攝規則見 [`.claude/rules/ios-unit-tests.md`](../../.claude/rules/ios-unit-tests.md) 的「Snapshot 測試」。

查 App target 覆蓋率 (不設門檻，僅供盤點盲區)：

```bash
mobilebuildmcp simulator get-coverage-report --xcresult-path <測試輸出的 .xcresult 路徑> --target BuyLedger
```

UI 自動化測試 (XCUITest，`BuyLedgerUITests` scheme，本機預設在 iPhone 17 iOS 27.2 與 iPad Air 11-inch (M4) iPadOS 27.2 模擬器各跑一次，預設跑 `BuyLedgerUITests.xctestplan` 主回歸；啟動效能量測在 `BuyLedgerUITests-Performance.xctestplan`；執行前置與實機改跑方式見 `apps/ios/CLAUDE.md` 的「UI 測試」)：

```bash
mobilebuildmcp simulator test \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedgerUITests \
  --simulator-id <模擬器識別碼> \
  --extra-args -only-testing:BuyLedgerUITests \
  --extra-args -skip-testing:BuyLedgerUITests/LaunchPerformanceTests
```

UI 測試以啟動參數宣告前置條件：測試端用 `LaunchOptions` 組出、App 端由 `BLUITestConfiguration` 解析，常用旗標為 `-BLUITest` (開啟測試模式)、`-BLUITestSeed <profile>` (種子資料)、`-BLUITestNow <ISO8601>` (固定時間)、`-BLUITestLanguage <traditionalChinese|english>`、`-BLUITestLoadFailure <orders|...>` (模擬載入失敗；訂單、開團與主檔的情境只作用於共用 Store 的查詢，不影響匯入與切換)、`-BLUITestReadDelaySeconds <秒數>` (只在 `ordersDelayed`、`ordersFirstReadOnly` 與 `exchangeRatesDelayed` 帶入，失敗前先等待，預設 8 秒)、`-BLUITestMigration <switched|notSwitched|newInstallation>` (資料遷移從哪一種狀況開始；不帶時種子資料直接寫進共用資料庫並標記為已切換，不開啟 SwiftData。`switched` 把種子資料寫進 SwiftData，顯示第一個畫面之前匯入並改以共用資料庫為主，只用在驗證遷移本身的測試；`notSwitched` 改用檔案資料庫並回報沒有可用空間，切換中止而顯示阻擋畫面，用來驗證沒有完成切換時的畫面；`newInstallation` 不寫入種子資料，裝置上沒有任何資料庫與遷移紀錄，用來驗證第一次安裝)、`-BLUITestDamageSharedDatabase` (啟動前讓上一次啟動留下的共用資料庫打不開，用來驗證移開與復原；只能和檔案資料庫及 `-BLUITestMigration switched` 一起使用)。整套 harness 以 `#if DEBUG` 圈住、不進 Release。UI 測試模式會關閉 UIView 動畫，驗證呈現競態的測試以 `-BLUITestKeepViewAnimations` 保留。硬規則 (一律用 identifier 定位、測試前必 seed、找不到元素不得 skip 掩蓋) 見 [`.claude/rules/ios-ui-tests.md`](../../.claude/rules/ios-ui-tests.md)。

測試模式的設定寫進 App 真正的偏好儲存，測試結束後會留著：改用一般模式開啟同一個安裝時，可能看到英文介面或 App 鎖，在設定頁改回或重新安裝即可。

> 💡 CLI 端篩選測試一律用 `-only-testing:`／`-skip-testing:` 旗標，不要用 `-testPlan`：`mobilebuildmcp` 的 `test` 子命令不理會經 `--extra-args` 傳入的 `-testPlan`。

### 5. 持續整合 (CI)

`.github/workflows/ci.yml` 在 push 到 `main` 或 `features/kmp-3.0.0`、每個 PR 與手動觸發時執行，依改動的檔案決定要跑的測試，Markdown 不列入判斷；`backend-deploy.yml` 只影響後端，只改它時不跑 App 與共用模組的測試。改到 `apps/ios/`、`shared/` 或 `.github/` 時執行 `ios-unit-tests` job (macOS runner，先測試上傳 TestFlight 的腳本，再以釘選版本的 `mobilebuildmcp` 執行主 scheme 測試，排除 snapshot 與效能測試)；改到 `shared/` 或 `.github/` 時執行 `shared-tests` job (共用模組的 Android host 測試，以及模組依賴、對照檔、KDoc 與資料庫結構檢查) 與 `shared-ios-tests` job (共用模組的 iOS 模擬器測試、Swift 介面檢查與實機架構的連結)；改到 `apps/android/`、`shared/`、`.github/` 或 `apps/ios/BuyLedger/Resources/Localizable.xcstrings` 時執行 `android` job (Android App 的單元測試、Lint 與建置；單元測試會比對兩個平台的文字)。Kotlin 的排版檢查 (`kotlin-format` job) 見 [`shared/README.md`](../../shared/README.md#持續整合)，後端的檢查 (`backend-tests` job) 見 [`apps/backend/README.md`](../backend/README.md#持續整合)。以上的 job 由 `changes` job 判斷是否執行，手動觸發時一律執行；略過不代表通過，判斷分支狀態時看最近一次有執行的結果。UI 回歸 (`ui-regression` job) 只在手動觸發時執行。會建置 App 或 `shared/` 的 job 都以 `.github/actions/setup-shared-build` 安裝 JDK、還原快取，並讓 Gradle 建置完就結束，把記憶體留給測試。repo 為公開專案，macOS runner 不計費。

`ios-unit-tests` job 把 App 的測試分成三步，讓 PR 的等待時間變短：

1. **建置**：以 `simulator build --build-for-testing` 編譯 App 與測試。
2. **開啟模擬器**：建置完才執行 `.github/scripts/boot-quiet-simulator.sh`，開機前先停用小工具、Siri、桌布等和測試無關的背景服務。App 開始用到清單內的系統服務時，要把它從清單移除。
3. **測試**：以 `simulator test --test-products-path` 執行建置好的測試，不重新編譯。

App 的建置產物、下載的套件與 Kotlin 的建置結果存成一筆快取，key 含 Xcode 的 build 編號，換 Xcode 版本就重新建置。還原後只重新編譯有改動的部分：`.github/scripts/stamp-source-mtimes.sh` 依內容設定原始碼的修改時間，Xcode 才認得出哪些檔案沒變。懷疑是沿用的建置產物造成問題時，刪掉 `ios-build-` 開頭的快取再重跑。PR 只讀取目標分支存的快取，完全沒有可用的快取時才自己存；推送到 `main` 或 `features/kmp-3.0.0` 時不讀快取，從頭建置後再存，所以比 PR 久。

CI 不使用任何 repository secret：建置前把 `Config.example.xcconfig` 與 `GoogleService-Info.example.plist` 兩個入庫範本 (值皆為明顯假字串) 複製成正式檔名，讓 build 不缺設定檔。

### 6. 發佈 TestFlight

先在 `project.xcproj` 改好 `BuyLedger` target 的 `MARKETING_VERSION` 與 `CURRENT_PROJECT_VERSION` (兩個測試 target 同步為相同值) 並提交，再從 repo 根目錄執行 (只能在 `features/kmp-3.0.0` 或 `release/ios-3.0`)：

```bash
# 只檢查本機設定能不能打包，不限分支，也不打包
apps/ios/scripts/upload-testflight.sh --check-config

# Release 打包、上傳 TestFlight 並寫入測試內容 (上傳前會詢問確認，加 --yes 略過)
export ASC_KEY_PATH=~/.appstoreconnect/private_keys/AuthKey_XXXX.p8
export ASC_KEY_ID=XXXX
export ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
apps/ios/scripts/upload-testflight.sh --test-notes=<測試內容的文字檔>

# 已經上傳、只有測試內容沒有寫入或要改寫時，只做這一步
apps/ios/scripts/upload-testflight.sh --notes-only --test-notes=<測試內容的文字檔>

# 只打包並匯出 .ipa 到本機，不上傳
apps/ios/scripts/upload-testflight.sh --export-only
```

- 打包與上傳使用 Xcode Settings › Accounts 已登入的帳號，該帳號要能發佈 team `23JEQ2524P`。
- 測試內容是 TestFlight 的「測試內容」，用正體中文寫這個 build 改了什麼、要試哪些操作，上傳時一定要指定。Xcode 的上傳不能附帶它，腳本在上傳後等 build 出現 (最多 30 分鐘)，再以 App Store Connect API 寫入。
  - API key 只用來寫入測試內容：在 App Store Connect 的「使用者與存取權限 › 整合」建立團隊金鑰，角色選「App 管理」。`.p8` 只能下載一次，不放進 repo。
  - 打包前先確認金鑰可以使用；上傳後才失敗時不必重新上傳，用 `--notes-only` 重做；只有 build 處理失敗時要換 build 號重新上傳。`--notes-only` 寫到目前專案檔的版號與 build 號，要在打包的那個提交執行。
- 腳本不遞增 build 號，上傳時也關閉 Xcode 的自動改號，上傳的版號與 build 號就是提交的值；同一版號的 build 號不可重複上傳。
- `BuyLedger/`、`BuyLedger.xcodeproj/`、`BuyLedgerAccessibilityIDs/`、`scripts/embed-kotlin-shared.sh` 或 repo 根目錄的 `shared/` 有未提交變更，目前不在 `features/kmp-3.0.0` 或 `release/ios-3.0`，或本機的分支和遠端不同時，腳本拒絕打包。
- 腳本確認供應商的 Key 沒有進入 App，不通過就停止；訊息只寫設定的名稱，不寫值：
  - **打包前**：`Config.xcconfig` 只有 `BACKEND_HOST` 這個設定，其他名稱一律拒絕 (打包的 log 會寫出全部設定的值)；Release 的建置設定沒有以前的兩把 Key；Release 的 `BACKEND_HOST` 不是範本的假主機名稱，也和 Debug 的不同。
  - **打包後、上傳前**：App 的 `Info.plist` 沒有這兩個設定，主機名稱和建置設定相同；App 的檔案沒有 Anthropic 憑證開頭的文字；`archive.log` 沒有這兩個設定的名稱，也沒有 Anthropic 憑證開頭的文字。這時不通過，要連同 archive 與 log 一起刪除。
- `Info.plist` 以 `ITSAppUsesNonExemptEncryption` 預先回答出口合規，App Store Connect 就不必再問。值是 `NO`：App 自己只用系統的加密，套件內含的目前查到的都是標準或已公開的演算法，而且不在法國上架，依 [Apple 的說明](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption)不需要上傳文件。
  - 要在法國上架、加入自行設計的加密演算法，或新增、升級內含加密的套件時，先重新確認這個值。
  - 從沒有這個設定的 tag 續期時仍要手動回答：標準加密演算法、不在法國上架。
- 修改腳本後執行 `apps/ios/scripts/upload-testflight-tests.sh`：它在暫存的 repo 以假的 `xcodebuild` 測試分支、設定、產物與 build 號的檢查，並以假的 App Store Connect 測試寫入測試內容，不會打包、上傳或連線。
- 上傳成功後腳本印出 tag 名稱 `ios-v<版號>-b<build>`，在同一個提交標上並推送。
- 回退用的 build 快過期時續期：從它的 tag 切短命分支，只改三個 target 的 `CURRENT_PROJECT_VERSION` 並提交，再執行 `upload-testflight.sh --renew=<原本的 tag> --test-notes=<檔案>` (3.0.0 (431) 與更早的 tag 內是舊的腳本，先執行 `unset ASC_KEY_PATH ASC_KEY_ID ASC_ISSUER_ID`，否則會改用這把金鑰簽章；也不加 `--test-notes`，測試內容到 App Store Connect 手動填)；除了 build 號還有其他差異時腳本會拒絕。只續期「[回退用的 build](#回退用的-build)」列出的版本；表內的版本都不能使用時，才以同樣的步驟重新上傳 3.0.0 (428) 或 2.7.0 (425)。2.6.0 以下不可以再上傳，裝回後新增的資料之後會被共用資料庫的內容取代。
- build 號一律取所有 `ios-v*-b*` tag 中最大的加 1：續期的 build 號只留在 tag，`features/kmp-3.0.0` 的專案檔看不到。上傳時腳本先取得遠端的 tag，build 號沒有大於它們就拒絕；改版號前自己先執行 `git fetch --tags`。
- 遷移期間在 iPhone 的 TestFlight 關閉 BuyLedger 的自動更新：續期的舊程式碼會有較新的 build 號，開著可能自動換成它。
- archive 放在 `~/Library/Developer/Xcode/Archives/` (Xcode Organizer 看得到)；每次執行的 `ExportOptions.plist`、log 與匯出的 .ipa 放在 `apps/ios/build/testflight/<版號>-<build>-<時間>/` (已 gitignore)。
- 打包後 App 原始碼或 `shared/` 出現變更時腳本會列出；`.xcstrings` 被改寫代表 catalog 抽取狀態與程式碼不一致，依 `.claude/rules/ios-accessibility-localization.md` 修正，不整檔還原。

## KMP 遷移期間的裝置備份

3.0.0 遷移期間 (規則見 `openspec/` 的 `kmp-migration-governance` 規格)，安裝會改變資料流程的 build 之前，先留一份可以取出資料庫的裝置備份。

### 何時要做

- **要做**：Phase 2、Phase 3、Phase 6 的第一個 build，以及之後任何改動匯入、切換或寫入方式的 build。備份要是安裝當天做的。
- **不用做**：只改畫面，或只改新資料的計算精度的 build，例如 2.6.0。

TestFlight 安裝的 App 沒有開發簽章 (`get-task-allow`)，Xcode 的 Devices and Simulators 與 `devicectl` 都下載不到它的 container，所以改從 Finder 備份取出。

### 回退用的 build

| 版本 | tag | 上傳日 | TestFlight 到期日 |
| --- | --- | --- | --- |
| 3.0.0 (430) | `ios-v3.0.0-b430` | 2026-12-28 | 2027-03-28 |
| 3.0.0 (431) | `ios-v3.0.0-b431` | 2027-01-02 | 2027-04-02 |

更早的版本都已在 TestFlight 設為過期，也不續期。表內的版本都不能使用，需要把資料寫回 SwiftData 時，才從 tag 重新上傳下列版本：

- **3.0.0 (428)** (`ios-v3.0.0-b428`)：`Config.xcconfig` 和目前相同。
- **2.7.0 (425)** (`ios-v2.7.0-b425`)：直接連匯率供應商。打包前在 `Config.xcconfig` 暫時加回 `EXCHANGE_RATE_API_KEY`，上傳後立刻移除；沒有加回時打包與上傳仍會成功，但 App 沒有匯率與幣別清單。它用的 Anthropic Key 已撤銷，不能產生 AI 摘要。

表內的版本到期前還要用來回退時，依「[發佈 TestFlight](#6-發佈-testflight)」的續期步驟重新上傳，並更新這張表。

### 1. 做一份未加密的備份

iPhone 接上 Mac，在 Finder 側邊欄選取裝置，於「一般」選「將 iPhone 上的所有資料備份至此 Mac」，**不勾選**「加密本機備份」，再按「立即備份」。加密的備份無法直接取檔。

備份完成後按「管理備份」，在這份備份上按右鍵選「封存」。沒有封存時，下一次備份會取代它，而整機還原要用的就是安裝新 build 之前的這一份。

備份預設放在 `~/Library/Application Support/MobileSync/Backup/<裝置識別碼>/`。這個目錄若是指向外接硬碟的符號連結，先確認連結的目標存在。終端機讀不到目錄時，在「系統設定 › 隱私權與安全性 › 完整磁碟取用權限」加入終端機。

封存後確認備份的名稱多了日期。名稱沒有變化代表封存沒有生效，改成在 `Backup` 目錄裡複製整個備份，並在複本的名稱加上日期；複製完成前不要再備份。名稱有日期的備份，步驟 2 的 `BACKUP` 要填實際的目錄名稱。

### 2. 取出資料庫

備份內的檔名是雜湊值，對照表在 `Manifest.db`。它採用 WAL 模式，少了 `-wal` 與 `-shm` 時無法唯讀開啟，所以先複製到暫存目錄再查詢，備份本身不會被改動。把 `BuyLedger.store` 與同名的 `-wal`、`-shm` 複製到 repo 以外的目錄 (備份中可能只有 `BuyLedger.store`，代表內容已經合併，屬於正常情況)：

```bash
BACKUP="$HOME/Library/Application Support/MobileSync/Backup/<裝置識別碼>"
OUTPUT="$HOME/Documents/BuyLedger-device-backup/$(date +%Y-%m-%d-%H%M%S)"
INDEX="$(mktemp -d)"
mkdir -p "$OUTPUT"
cp "$BACKUP/Manifest.db"* "$INDEX/"

sqlite3 -separator ' ' "$INDEX/Manifest.db" "
  SELECT fileID, replace(relativePath, 'Library/Application Support/', '')
  FROM Files
  WHERE domain = 'AppDomain-com.leoho.BuyLedger'
    AND flags = 1
    AND relativePath LIKE 'Library/Application Support/BuyLedger.store%';
" | while read -r file_id name; do
  cp "$BACKUP/${file_id:0:2}/$file_id" "$OUTPUT/$name"
done
rm -rf "$INDEX"
```

主要資料庫切換為共用資料庫 (2.8.0) 之後，`BuyLedger.store` 可能已經落後，要另外取出 `BuyLedger-shared/` (含照片)、狀態檔與序號檔：把查詢的最後一個條件換成下列條件，並在 `cp` 前先執行 `mkdir -p "$(dirname "$OUTPUT/$name")"`。

```sql
AND (relativePath LIKE 'Library/Application Support/BuyLedger.store%'
  OR relativePath LIKE 'Library/Application Support/BuyLedger-shared/%'
  OR relativePath IN (
    'Library/Application Support/BuyLedger-migration-state.json',
    'Library/Application Support/BuyLedger-migration-sequence.json'))
```

### 3. 確認備份可用

```bash
# 以唯讀盤點，只輸出筆數與分布，不輸出訂單內容；取出的檔案不會被改動
apps/ios/scripts/legacy-store-audit.sh "$OUTPUT/BuyLedger.store"
```

腳本以 0 結束，而且「各實體的筆數」中 `OrderRecord` 與 `CampaignRecord` 不是 0，才算成功。

裝置上的 App 早於 2.5.0 時，腳本會說明 store 是舊格式並拒絕盤點。不要為了盤點先更新裝置上的 App；照第 6 步在模擬器以 2.5.0 開啟一份複本，讓 App 升級它，結束 App 後再從模擬器複製出來盤點。

切換之後另外確認共用資料庫的檔案完整、訂單筆數不是 0，而且狀態檔的 `primaryStore` 是 `shared`：

```bash
# 備份裡可能沒有 -wal 與 -shm，這時無法唯讀開啟，所以檢查另外複製的一份；取出的檔案不會被改動
CHECK="$(mktemp -d)"
cp "$OUTPUT/BuyLedger-shared/BuyLedger-shared.db"* "$CHECK/"
sqlite3 "$CHECK/BuyLedger-shared.db" \
  "PRAGMA journal_mode = DELETE; PRAGMA integrity_check; SELECT COUNT(*) FROM LedgerOrder;"
rm -rf "$CHECK"
grep -o '"primaryStore" *: *"[a-zA-Z]*"' "$OUTPUT/BuyLedger-migration-state.json"
```

備份與取出的檔案含客戶姓名與照片，只放在自己的 Mac：**不進 repo、不上傳、不貼進 issue 或 PR**。3.0.0 正式版上架並觀察兩週之後再刪除。

### 4. 還原

在 Finder 按「回復備份」還原整機，選安裝新 build 之前封存的那一份，所有 App 的資料都會回到備份當天。只有手動複製的備份時，能不能直接選來還原還沒有驗證，先不要對放正式資料的手機執行。未加密的備份不含儲存的密碼、Wi-Fi 設定、網站瀏覽紀錄、健康資料與通話紀錄，這些不會還原。取出的檔案無法直接放回 TestFlight 安裝的 App。

> [!WARNING]
> 只還原 BuyLedger 的步驟還沒有在實機驗證過，所以沒有寫在這裡，不要自行對放正式資料的手機執行。`devicectl` 的 `--remove-existing-content` 會清空**整個 App 的資料**，不只指定的目錄；只覆蓋 `BuyLedger.store` 又會留下和它不一致的 `-wal`、共用資料庫與狀態檔。

### 5. App 自己留下的冷備份

App 第一次把資料匯入共用資料庫之前，會先把整個 SwiftData 資料庫複製到 `Library/Application Support/MigrationBackups/original-<UTC 時間>/`，並以 `PRAGMA integrity_check` 驗證。這一份一直保留，也包含在 Finder 與 iCloud 備份裡。

冷備份和裝置上的資料在同一支手機，不能取代上面的 Finder 備份；用途是資料庫檔案在更新後出問題時，有一份更新之前的複本：

1. 照「2. 取出資料庫」的方式取檔，把查詢條件改成 `relativePath LIKE 'Library/Application Support/MigrationBackups/%'`，並先執行 `mkdir -p "$(dirname "$OUTPUT/$name")"`。
2. 以 `legacy-store-audit.sh` 盤點取出的 `BuyLedger.store`。
3. 把 `OUTPUT` 改成取出的 `MigrationBackups/original-<UTC 時間>` 目錄，照「6. 在模擬器上以副本試跑」在模擬器上開啟並查看內容。

冷備份無法放回手機。要讓手機回到更新之前，依「4. 還原」使用更新前封存的那份備份。

### 6. 在模擬器上以副本試跑

還原演練，以及匯入與切換的試跑，都用取出資料的複本在模擬器上進行，原本取出的檔案不動。先安裝並啟動 App 一次，讓它建立自己的資料庫；還原演練要用備份當時的版本 (從該版本的 tag 以 `git worktree add` 取出並建置，`Config.xcconfig` 與 `GoogleService-Info.plist` 要自行複製過去)。資料目錄的位置隨安裝改變，每次重新查詢：

```bash
# 找出 App 剛建立的資料目錄，應該只列出一個
SIMULATOR="$HOME/Library/Developer/CoreSimulator/Devices/<模擬器識別碼>"
DIRECTORY="$(find "$SIMULATOR/data/Containers/Data/Application" \
  -path '*/Library/Application Support/BuyLedger*' -prune -exec dirname {} \; | sort -u)"
echo "$DIRECTORY"

# 先結束 App，清空資料目錄再換上複本；上面沒有列出、或列出不只一個時不執行
mobilebuildmcp simulator stop --simulator-id <模擬器識別碼> --bundle-id com.leoho.BuyLedger
[ -d "$DIRECTORY" ] && [ -s "${OUTPUT:?}/BuyLedger.store" ] \
  && rm -rf "$DIRECTORY" \
  && mkdir "$DIRECTORY" \
  && cp -R "$OUTPUT/BuyLedger"* "$DIRECTORY/"
mobilebuildmcp simulator launch-app --simulator-id <模擬器識別碼> --bundle-id com.leoho.BuyLedger
```

資料目錄要整個清空，不能只換 `BuyLedger.store`：App 第一次啟動時已經建立空的共用資料庫並以它為主，留著狀態檔就不會匯入換上的複本。

切換之後取出的複本要連同 `BuyLedger-shared/`、狀態檔與序號檔一起放回，上面的 `cp` 會全部複製；只放回 `BuyLedger.store` 時，App 會匯入不再更新的 SwiftData，看不到之後的變更。啟動後再對模擬器上的 `BuyLedger-shared.db` 執行一次「3. 確認備份可用」的查詢，訂單筆數要和取出的檔案相同。

App 沒有出現資料庫無法開啟的畫面，而且訂單清單有資料，才算演練成功。畫面出現「改用空白資料庫繼續」代表資料庫打不開，不要按下。

結束後在模擬器主畫面長按 App 圖示，選「移除 App」再選「刪除 App」，資料庫會一併刪除；重跑上面的 `find`，沒有輸出才算清乾淨。

### 7. 目前的盤點結論

2026-12-23 取自 iPhone 15 Plus 的 Finder 備份，這是正式資料。這台只做備份，不裝開發中的 build；開發與實測用 iPhone 12。

| 項目 | 結果 |
| --- | --- |
| 筆數 | 訂單 239、開團 31、提醒連結 10、類別 30、付款方式 6、訂單來源 2、對帳狀態 3、費用項目 4、幣別 166 |
| 重複或空白的編號與名稱 | 0，含只差大小寫與只差 Unicode 形式的名稱 |
| 日期相同的訂單或開團 | 0 組 |
| 對不到現行選項的狀態與費用設定 | 0 |
| 指向不存在主檔或開團的訂單與提醒 | 0 |
| 金額欄位 | 全部是 SQLite 整數，沒有小數；有效數字超過 15 位的 0 筆，負數與空值 0 筆 |
| 費率的小數位數 | 最多 3 位 |
| 商品 | 376 項，數量都在 1 到 26 |
| 照片 | 480 張 (內容不同的 402 張)，共 65.3 MB；單張最大 223 KB，單筆訂單最多 5 張 |
| 資料庫大小 | 66.7 MB |

對後續 change 的影響：

- `06` (匯入)：沒有會讓匯入中止的資料，不必先修正。冷備份一份約 67 MB，匯入前要求的可用空間以資料庫大小的兩倍計算。
- `07` (雙寫)：沒有 15 位以上的費率與金額，公式對照不會因為精度而不同。複製照片的時間以 480 張、65 MB 為準。
- `08` (切換)：效能驗收以正式資料筆數的兩倍量測，而且不少於 1,000 筆合成資料。
- 這份資料沒有異常，所以 `06` 至 `08` 的異常處理一律以合成資料驗證。

## 架構速覽

架構圖在 repo 根目錄的 `.archify/` (HTML，於本機以瀏覽器開啟)：整體的一張包含兩個平台，各 Feature 的圖範圍是 iOS App 與它使用的 `shared/`，Android App 另有一張；圖上的節點與箭頭連到繪製時的程式碼，和現況不同時以程式碼為準。

### App 進入點與平台導覽

畫面分成三層：SwiftUI 的 View 只顯示畫面值並送出意圖；Coordinator 決定推入、sheet、確認框與分頁；狀態與商業邏輯在 `shared/` 的 Store，由各 Feature 的 `<Feature>StoreFactory` 建立，經 `SharedStoreHost` 對映成 `<Feature>ViewState`。Store 由 Coordinator 持有與關閉，View 離開畫面不會關閉它。

`BuyLedgerApp` 在 `init` 組好整個 App 使用的物件，單元測試 host 不建立它們，也不建立根畫面：

- `AppPlatform`：系統時間、曆法、語系、識別碼與系統功能，正式 App、UI 測試與 Preview 各有一組，之後一律由 `init` 往下傳。
- `LegacyStore`：SwiftData 的檔案位置與開啟方式，建立時不開啟，需要匯入時才開啟一次；SwiftData container 不經 SwiftUI environment，統一由 `BuyLedgerDatabase` 持有。
- `LaunchLedger`：接好資料遷移之後的共用資料庫，以及依它組成的操作。
- `AppSession`：所有視窗共用的啟動階段、App 鎖定、介面語言與寫入失敗通知；建立時就讀出保存的語言，首幀就是正確的語言。

每個視窗的 `RootWindowView` 建立並持有一個 `AppCoordinator`，`RootView` 依它顯示內容；`AppCoordinator` 持有目前分頁與五個分頁的 Coordinator。`LaunchPhaseView` 在持久層失敗或資料遷移不能繼續時以阻擋畫面取代主內容，鎖定時由 `AppLockView` 取代；資料可以使用時 `AppCoordinator` 才建立總覽、訂單、開團與分析的 Store，不能使用時全部關閉。跨分頁的導覽一律由 `AppCoordinator.navigate(to:)` 解讀 `AppDestination`。`AppCoordinator.selectedTab` 驅動原生分頁：

| 呈現 | 元件 | 說明 |
| --- | --- | --- |
| 原生自適應分頁 | `RootNavigationLayout` | `TabView` + `.sidebarAdaptable`，五個同層目的地；iPad 初始為頂部分頁列、叫出後為側邊欄，iPhone 與 iPad 窄視窗為底部分頁列 |

版面不以全 App 的尺寸分類政策判定，各功能依自身可用區域與環境調整，捲動內容以 `blReadableScrollContent`、一般內容以 `blReadableContent` 限制閱讀寬度。

- **訂單**：`OrdersView` 以 `NavigationSplitView` 呈現清單欄與詳情欄，目前詳情只存在 `OrdersCoordinator` 的 `path`；寬度不足時由系統收合為堆疊並提供原生返回。清單欄依自身環境選呈現：水平 compact 用窄版清單，水平 regular 用寬版清單欄，垂直 compact 時寬版清單欄改用精簡篩選。編輯、合併與 AI 摘要 sheet 綁定 `OrdersCoordinator` 的單一 `sheet`，掛在 `OrdersView` 外層；前一張的關閉動畫結束後才呈現下一張。清單、詳情與每張 sheet 各持有一個 `shared/` 的 Store。
- **開團**：`CampaignView` 以 `NavigationSplitView` 呈現開團清單與目前詳情，詳情只存在 `CampaignsCoordinator` 的 `path`；清單選取由該路徑算出，未選取時詳情欄顯示提示。清單、詳情與編輯表單各持有一個 `shared/` 的 Store：清單的 Store 在資料可以使用時建立，切分頁時保留，表單與詳情要求的行事曆提醒也由它告知結果；詳情與表單的 Store 在開啟時建立，離開堆疊或關閉表單時關閉。
- **總覽與分析**：所有寬度都依同一順序垂直排列 (總覽為日期、本月摘要、含成本的四項 KPI、進行中開團、近期訂單；分析為期間、走勢、類別、成本、有資料才出現的開團毛利、熱力圖)，KPI 標準字級兩欄、輔助字級單欄；捲動內容以閱讀寬度限寬置中。兩頁各持有一個 `shared/` 的 Store，統計、月目標與日期都由它提供；資料可以使用時建立並立刻開始讀取，切分頁時保留，資料不能使用時關閉。
- **更多**：`MoreView` 以 `NavigationSplitView` 呈現入口清單與目前工具 (匯率工具、客戶名單、報價試算、五種主檔管理與設定)，目前工具是 `MoreCoordinator` 的 `path`；重選同一工具保留狀態，改選其他工具才替換。切分頁時保留，回到「更多」時仍在原目的地。每個工具各持有一個 `shared/` 的 Store，改選工具或返回時關閉。設定頁另有自己的 `NavigationStack`，資料遷移狀態頁由 `MoreCoordinator` 推入，離開設定頁時收起。

### 資料層

- **讀寫**：畫面不直接讀寫資料庫，查詢與寫入都由 `shared/` 的 Store 經 Kotlin repository 執行。帳本變更後，用到它的 Store 自行重新查詢。
- **SwiftData**：只在匯入到共用資料庫時讀取，由各 Feature 的 `Legacy…Reader` 與匯入程式使用，App 不寫入帳本。SwiftData 經 `BuyLedgerDatabase` 操作，每次讀寫使用一次性 context。正式 App 唯一的 `ModelContainer` 在需要匯入時由 `LegacyStore` 建立並保管；裝置上沒有 SwiftData 或已經切換時不建立。
- **系統能力**：匯率、幣別清單、行事曆、照片、本機驗證等由 Swift 的 Service 實作，放在各 Feature 的 `Data/`，跨 Feature 共用的放 `Core/` (依能力分資料夾)；Kotlin 需要的由 `PlatformBindingsAssembly` 轉接後交給 `shared/`。
- **照片檔遺失或毀損時**：開啟訂單的照片時一律核對內容，縮圖顯示佔位圖示、檢視器說明原因；訂單的其他內容照常編輯與存檔，照片的紀錄會保留。
- **主檔** (訂單來源／商品類別／付款方式／對帳狀態／費用項目)：改名與整筆編輯在同一筆交易內改主檔與引用訂單。訂單表單的選項 (主檔、開團與幣別) 由表單的 Store 讀取，畫面不自行查詢。
- **啟動之後**：主內容可以出現時，`AppSession` 要求一次收尾 (清理暫時檔案、過期的冷備份與沒有訂單使用的照片)；更新幣別清單由 `shared/` 的 `AppSessionStore` 要求，自動停止收單由 `shared/` 的開團清單 Store 負責。
- **範例資料**：正式資料只在本機、**不自動 seed**，首次啟動是真正的空狀態；`BuyLedgerDatabase.previewValue` 是 seed 過 `SampleLedger()` 的 `orders` 與 `currencyCodes` 的記憶體資料庫，只能在 Preview 與測試使用。`SampleLedger().orders` 與 `FXRateSnapshot.sample` 正式執行時不讀取。
- **Schema 版本化**：`BuyLedgerSchema.swift` 以 `VersionedSchema` (floor `BuyLedgerSchemaV16` → target `BuyLedgerSchemaV19`) 與 `BuyLedgerMigrationPlan` 管理遷移，新增欄位／表走 lightweight；要搬移既有值 (改 `@Model` 類別名、改欄位的表示方式) 時，新舊形式先在一個版本並存，值留在資料庫內補齊後再移除舊形式；移除欄位而遷移時要讀舊欄位、或需由既有資料列回填衍生資料時走 custom；硬規則見 [`.claude/rules/ios-data-layer.md`](../../.claude/rules/ios-data-layer.md) 的「Schema 與遷移」。行事曆事件識別碼是裝置本機資料，存在獨立的 `CampaignReminderRecord`，不進 `Campaign` 領域型別。

### 資料遷移

正式資料在 Kotlin 與 Android 共用的資料庫，畫面也只讀寫它。裝置上有之前版本留下的 SwiftData 而還沒切換時，App 在主內容出現之前匯入資料、確認兩邊相同，才改以共用資料庫為主，並在同一次寫入記下 SwiftData 已經退役。之後不再寫入 SwiftData，也不再開啟它，除非使用者在阻擋畫面選擇從舊資料重新匯入；檔案留在裝置上，不刪除。第一次安裝的裝置沒有 SwiftData，直接從空的共用資料庫開始。

以哪一個資料庫為主只看狀態檔記下的內容。App 內沒有開關，也沒有遠端設定。

檔案都在 `Library/Application Support/`：

| 檔案或目錄 | 內容 |
| --- | --- |
| `BuyLedger.store` | 切換之前的 SwiftData 資料庫，畫面上稱為「舊資料」；沒有用過之前版本的裝置沒有這個檔案 |
| `BuyLedger-shared/` | 共用資料庫 `BuyLedger-shared.db` 與照片目錄 `OrderPhotos/` |
| `BuyLedger-migration-state.json` | 哪一個資料庫是正式資料、SwiftData 退役的時間與它的資料截止的時間，以及還沒做完的移開 |
| `BuyLedger-migration-state-unreadable-<時間>.json` | 使用者選擇以這台裝置上的資料繼續時，原本讀不到內容的狀態檔 |
| `BuyLedger-migration-sequence.json` | 開啟共用資料庫時連續終止的次數、重建前是否要先保留共用資料庫，以及換回之前的 build 時它需要的兩個寫入序號 |
| `BuyLedger-shared-retired-<時間>/` | 移開保留的共用資料庫與它的照片：切換前打不開或已經毀損 (最多自動移開三份)、使用者選擇移開，或它可能是唯一有訂單的一份而需要重建 |
| `MigrationBackups/` | SwiftData 的冷備份：`original-<時間>` 在第一次匯入前，一直保留；`landing-<時間>` 在再匯入一次已經退役的 SwiftData 之前，裝回 2.7.0 時它也會寫；`alignment-<時間>` 只有之前的版本會寫。後兩種在切換並停止更新 SwiftData 滿 30 天後刪除 |

- **`MigrationEngine`** 依序執行匯入、切換、使用者選的動作與重新檢查，同一時間只做一件；畫面與啟動流程只送請求給它。
- **匯入前先檢查**：SwiftData 正常、可用空間足夠、冷備份已驗證。不成立時不會建立共用資料庫。
- **匯入以一次讀出的快照為準**：SwiftData 的紀錄與照片全部讀出之後才清空共用資料庫並寫入，兩邊的 checksum 相同才算完成。發現編號重複、未知狀態等資料時中止並記錄，不自行修改。
- **切換之後不自動清空、移開或重建共用資料庫**：它是唯一最新的一份，不能使用時由使用者在阻擋畫面決定。
- **SwiftData 退役之後不自動匯入**：它只到停止寫回時為止 (狀態檔的 `legacyDataThrough`)，自動匯入會讓舊資料看起來像目前的帳本。共用資料庫不在時，由使用者選擇從空白開始或再匯入一次。狀態檔與共用資料庫同時不見時是例外：App 看不出 SwiftData 已經退役，會當成從之前的版本升級而匯入它。
- **遠端只收到摘要**：使用者已經同意分享使用紀錄時，匯入與切換結束時各送一次；剛升級的裝置在詢問之前就匯入完，那一次不會送出。內容是結果、筆數、耗時與問題代碼的數量；都不含名稱、編號與金額。

#### 切換到共用資料庫

在「正在更新資料」畫面依序執行，任何一步失敗或中斷都維持以 SwiftData 為主，並顯示「資料遷移沒有完成」而不是帳本，按「重試」或下次啟動時再試：

1. 已經有共用資料庫時先檢查檔案是否完整。毀損時移開保留，再當成還沒匯入過處理；已經保留三份時不再自動移開，由使用者按「重試」才再移開一份並切換。SwiftData 沒有訂單，而共用資料庫打不開，或毀損但裡面還有訂單時，也不自動移開，由使用者確認。
2. 還沒匯入過時先匯入；匯入過時沿用 2.7.0 已經寫好的共用資料庫。
3. 讀過每張照片的內容，比對兩邊。資料不同時從 SwiftData 重新匯入一次再比對；仍然不同就不切換。SwiftData 的內容和上次中止時相同，就不再重新匯入，由使用者按「重試」才再匯入一次。
4. 複製幣別清單的快取，離線時才有幣別可選。
5. 狀態檔改以共用資料庫為主，並在同一次寫入記下 SwiftData 退役的時間與資料截止的時間。寫完這一步才算切換。
6. 把切換與退役的時間抄一份到共用資料庫，狀態檔遺失時用來判斷哪一份是正式資料；這一步沒有做完時，下次啟動再補。

匯入連續失敗三次，或連續五次沒有做完就中斷，就不再自動執行，由使用者在「資料遷移沒有完成」畫面按「重試」再做一次。

#### 狀態頁

「更多 → 設定 → 資料遷移」只顯示引擎交出的內容，按鈕只送出請求。第一次安裝的裝置沒有這個入口：

| 區段 | 內容 | 按鈕 |
| --- | --- | --- |
| 狀態 | 目前的階段，以及資料能不能正常使用；需要處理時是原因，和阻擋畫面相同 | 需要處理時才有「重新檢查」 |
| 遷移紀錄 | 匯入完成的時間；切換後多了切換時間、舊資料停用時間與舊資料截止日期 | 無 |
| 筆數 | 匯入當時每一種紀錄在兩個資料庫的筆數，切換後的變更不算在內；匯入沒有完成而需要處理時，只列出 SwiftData 目前的筆數。讀不到或沒有記下時顯示「—」，從空白開始的帳本沒有這個區段 | 無 |
| 保留的舊帳本 | 保留了幾份與各自從什麼時候開始保留；沒有移開過就沒有這個區段 | 無 |
| 問題 | 說明、紀錄種類與編號，以及不同的欄位或操作名稱；不含姓名、備註、金額與名稱 | 無 |

#### 啟動時的阻擋畫面

不能確定哪一份資料是最新的，或最新的資料不能使用時，不顯示主內容。選擇之前，資料不會因為顯示這個畫面而改變；啟用 App 鎖定時，重試以外的動作都要先解鎖；只有 SwiftData 打不開的失敗畫面例外，那時沒有讀得到的內容，復原它不必解鎖。

| 標題 | 發生的情況 | 可以選的動作 |
| --- | --- | --- |
| 需要較新版本的 App | 狀態檔由較新的版本寫入 | 無，要安裝較新的版本 |
| 需要較新版本的 App | 共用資料庫為主，但由較新的版本寫入 | 重試、改用新的帳本 |
| 資料無法開啟 | 狀態檔讀不到，因此不能確定哪一份較新 | 重試、以這台裝置上的資料繼續 |
| 資料無法開啟 | 狀態檔或退役的紀錄寫不進去，或共用資料庫建立不出來 | 重試 |
| 這次沒能開啟帳本 | 共用資料庫為主，但讀不到，或完整性檢查做不完 | 重試、改用新的帳本 |
| 帳本需要你處理 | 共用資料庫為主，但檔案毀損 | 重試、改用新的帳本 |
| 資料無法開啟 | 共用資料庫為主，但檔案不見、內容不完整，或開啟時連續中斷三次 | 重試、改用新的帳本 |
| 資料無法開啟 (資料庫的復原畫面) | 還沒切換，而 SwiftData 打不開 | 改用空白資料庫繼續 |
| 選擇怎麼開始 | SwiftData 已經退役，而共用資料庫已經移開；啟用 App 鎖定時要先解鎖才看得到 | 以空白帳本開始、從舊資料重新匯入 (寫出資料截止的日期；SwiftData 的檔案不在時沒有這一項) |
| 儲存空間不足 | 使用者選的動作需要匯入，但空間不夠寫冷備份與匯入 | 重試，回到原本的選擇 |
| 這台裝置上沒有訂單 | 還沒切換，SwiftData 沒有訂單或不在，共用資料庫卻有訂單，而且檔案沒有毀損 | 用另一份資料還原 (共用資料庫有完成標記才有：匯入完成、新安裝，或選擇以空白帳本開始)、不還原並繼續 (就是改用新的帳本) |
| 資料遷移沒有完成 | 還沒切換，而這次的匯入、比對、切換或移開沒有做完，或開啟共用資料庫時連續中斷三次；畫面說明原因 | 重試、查看資料遷移狀態；依原因另有改用新的帳本，或改用空白資料庫繼續 |

每個動作的後果 (重試與還原以外都要再確認一次)：

- **以這台裝置上的資料繼續**：把讀不到的狀態檔改名保留，再重新判斷。共用資料庫的紀錄能確定它是正式資料時繼續使用它；不能確定而裝置上有 SwiftData 時，移開共用資料庫再匯入 SwiftData；但共用資料庫有訂單，而 SwiftData 沒有訂單或讀不到時不移開：沒有訂單時改由使用者選擇要不要還原，讀不到時顯示 SwiftData 打不開或資料遷移沒有完成的畫面。
- **改用新的帳本**：把共用資料庫的整個目錄連同照片改名保留在 `BuyLedger-shared-retired-<時間>/`，再重新判斷：SwiftData 已經退役時顯示「選擇怎麼開始」，還沒切換時匯入 SwiftData，沒有 SwiftData 時從空的帳本開始。
- **以空白帳本開始**：建立空的共用資料庫並以它為主。SwiftData 與移開的檔案都保留。
- **從舊資料重新匯入**：先寫一份冷備份，再匯入 SwiftData 並切換。畫面顯示的資料日期之後的變更不在裡面。
- **用另一份資料還原**：改以共用資料庫為主，SwiftData 記為退役，內容不變。
- **不還原並繼續**：和「改用新的帳本」相同，訂單與照片都保留在改名後的目錄；接著匯入沒有訂單的 SwiftData，裝置上沒有 SwiftData 時從空的帳本開始。App 內沒有把移開的帳本放回來的入口。
- **改用空白資料庫繼續**：把 SwiftData 的檔案搬到 `Recovered-<編號>`。重新啟動後，共用資料庫沒有訂單時從空的帳本開始，有訂單時再由使用者選擇怎麼開始。

#### 換回之前的 build

SwiftData 只到停止寫回時為止 (狀態檔的 `legacyDataThrough`)，之後的資料只在共用資料庫。App Store 的安裝不能降版，換回只適用 TestFlight；build 上傳 90 天後過期，過期就不能安裝，需要能換回的期間快過期時要先續期，做法見「[6. 發佈 TestFlight](#6-發佈-testflight)」。

換回「[回退用的 build](#回退用的-build)」表內的版本時直接覆蓋安裝，它們使用同一個共用資料庫。表內的版本也不能使用時，才從 tag 重新上傳下列版本，依序換回：

1. 先裝回最後一個仍會更新 SwiftData 的 3.0.0 build：它同樣以共用資料庫為主，第一次開啟時會自動把 SwiftData 更新成相同的內容。主畫面會在更新完成之前出現，所以先到資料遷移狀態頁，等狀態從「比對中」變成「已完成」再關掉 App；有補上資料時，這一頁也會出現「最近一次更新原本的資料庫」。重新開啟後按「立即比對」，確認兩邊相同；第一次開啟時還沒有這個按鈕，因為停止更新時已經清掉比對的統計。
2. 仍然不能使用時才裝回 2.7.0：它在主內容出現之前檢查共用資料庫、備份 SwiftData 到 `landing-<時間>`，把共用資料庫的資料寫回 SwiftData 並確認相同，再改以 SwiftData 為主。這個步驟在程式裡稱為「落地」。
3. 再升級時安裝新版本，它會重新執行「切換到共用資料庫」，在 2.7.0 期間的變更都會保留。從第 1 步的 build 直接升級時不會重新切換，只重新記下停止更新與退役的時間。

- 不能裝回比 2.7.0 更早的版本：它們不知道資料庫已經切換，會繼續使用 SwiftData，在那裡新增的資料之後會被共用資料庫覆寫。
- 帳本從空白開始的裝置 (第一次安裝就是不再更新 SwiftData 的版本，或選了「以空白帳本開始」) 不能換回 3.0.0 (428) 與 2.7.0：它們只認得匯入完成的標記，會顯示資料無法開啟；在那裡選擇以舊資料繼續，會移開共用資料庫。

每次出 build 之前，都要以之前的 build 在模擬器演練換回與再升級：它們不會再改，但要讀得懂之後的版本寫出的檔案，只有實際安裝才驗得到。3.0.0 (428) 與 2.7.0 沒有可以安裝的 build 時，只做第 4 步，重新上傳它們之前再補做其他步驟。只做第 4 步時：

- **起點**：從 SwiftData 切換過，而且狀態檔已有退役時間的資料，例如上次演練留下的複本。全新安裝後建立的資料沒有退役時間，也沒有舊資料可以重新匯入，不能當起點；沒有合適的複本時，從第 1 步做起。
- **建置**：最近的一個 build 依第 1 步的方式從它的 tag 取出並建置，啟動時同樣不帶 `-BLUITest`。

1. 以 `git worktree add` 取出 2.7.0 最後一個 build 的 tag，複製 `Config.xcconfig` 與 `GoogleService-Info.plist`，先刪除模擬器上的 App，再建置並安裝。啟動時不帶 `-BLUITest`。
2. 建立含照片、多幣別、合併訂單與各種主檔的資料，等匯入完成並比對一次。
3. 以同樣的方式建置最後一個仍會更新 SwiftData 的 3.0.0 build 並覆蓋安裝，等切換完成後再存幾筆訂單。
4. 換到新的 build，依序：
   - 已經出過不再更新 SwiftData 的 build 時，先覆蓋安裝最近的一個並新增一筆訂單；沒有就略過。
   - 覆蓋安裝新的 build。確認狀態檔有 SwiftData 退役的時間 (前一個 build 已經記下時不會改變)，再新增帶照片的訂單、改狀態、換照片、刪除一筆訂單與一個主檔，最後一筆存檔後立刻強制結束 App。
   - 做過第一項時，換回那個 build，確認內容相同再改幾筆，然後升級回新的 build。
5. 覆蓋安裝回第 3 步的 build，依「換回之前的 build」第 1 步等更新完成後重新開啟，再按「立即比對」，確認兩邊相同。結束 App 後複製一份 App 的資料 (狀態檔、兩個資料庫與它們的 `-wal`、照片)，第 8 步會用到。
6. 覆蓋安裝回 2.7.0。確認訂單、照片與主檔和第 4 步最後的內容相同，狀態檔的 `primaryStore` 是 `swiftData`，而且有 `landing-` 冷備份。
7. 在 2.7.0 新增一筆訂單並強制結束，再覆蓋安裝新的 build。確認重新切換並重新記下退役的時間，兩段期間的變更都在。
8. 還原第 5 步複製的資料，直接覆蓋安裝新的 build。確認內容相同，而且沒有重新切換，只重新記下停止更新與退役的時間。

改到切換、狀態檔或阻擋畫面時，另外演練移開與復原：讓共用資料庫打不開，走完「改用新的帳本」再選「從舊資料重新匯入」，確認移開的檔案還在，而且重新啟動後不再詢問。

#### 效能測試

下列類別不在預設的測試計畫與 CI 內：

- `AISummaryStorePerformanceTests`：AI 摘要連續收到 500 個片段，記錄宿主把共用狀態對映成畫面值的時間總和，不設門檻。
- `QuoteTypingPerformanceTests`：在報價頁每 100 毫秒改一次商品定價或目標毛利，量測每按一鍵主執行緒執行的時間。
- `ResidentTabsPerformanceTests`：在 2,000 筆訂單的訂單分頁改變一筆訂單，比較總覽、開團與分析是否也重算時的處理器時間，以及緊接著輸入搜尋字時主執行緒執行的時間。
- `SharedLedgerPerformanceTests`：以 1,000 筆訂單與 960 張照片量測第一次啟動的匯入、比對與切換。
- `SharedStoreHostPerformanceTests`：在 2,000 筆訂單的訂單清單每 100 毫秒輸入一個搜尋字，量測共用 Store 的宿主送出意圖的時間與對映次數，並在 5,000 筆訂單反覆改變訂單時量測記憶體；另外量測開啟客戶頁到第一份內容，以及寫入訂單後更新的時間。結果與門檻見 [`shared/README.md`](../../shared/README.md) 的「畫面與寫入的量測」。

門檻只適用最佳化的建置；Release 不能執行單元測試，所以在 Debug 開啟最佳化：

1. 暫時從 `BuyLedger.xctestplan` 的 `skippedTests` 移除要執行的類別；`-only-testing` 不會略過這份清單。
2. 執行測試，產物放在另一個目錄，不影響平常的 Debug 建置：

   ```bash
   mobilebuildmcp simulator test \
     --derived-data-path <暫存目錄> \
     --extra-args 'SWIFT_OPTIMIZATION_LEVEL=$(OPTIMIZATION_$(TARGET_NAME):default=-Onone)' \
     --extra-args OPTIMIZATION_BuyLedger=-O \
     --extra-args KOTLIN_FRAMEWORK_BUILD_TYPE=Release \
     --extra-args -only-testing:BuyLedgerTests/<類別>
   ```

   只最佳化 `BuyLedger` target：全部套件都開啟時，Swift 編譯器會在 `swift-issue-reporting` 當掉。

3. 在 log 以 `[Performance]` 找出時間與記憶體 (`QuoteTypingPerformanceTests`、`ResidentTabsPerformanceTests`、`SharedStoreHostPerformanceTests` 與 `AISummaryStorePerformanceTests` 每個測試印出一行 JSON，時間的單位是毫秒)，再還原測試計畫並刪除暫存目錄。

完整規則見 `openspec/` 的 `primary-store-switch`、`legacy-store-import` 與 `migration-diagnostics` 規格。

### 隱私與遙測

使用情形、當機與執行速度的紀錄在使用者同意之後才收集。還沒選擇時，`TelemetryConsentView` 在主內容之前詢問一次 (啟用 App 鎖定時先解鎖)，全新安裝與升級的使用者都會看到；之後在「更多 → 設定」的「隱私權」更改，立即生效。不同意不影響任何功能，裝置上還沒傳出的紀錄會刪除；正在傳送的攔不回來。

- 選擇保存在偏好 `settings.telemetryConsent`：同意頁經 `shared/` 的 `AppSessionStore` 寫入，設定頁經設定的共用 Store 寫入。`AppSessionStore` 收到偏好改變後，才經 `SharedTelemetryCollector` 交給 `TelemetryService` 套用。
- `AppLaunchConfigurator` 在每次啟動初始化 Firebase 前後依保存的選擇重新套用。沒有同意時，`BuyLedgerApp.init` 一開始就刪除 Crashlytics 自己保存的開關與 Firebase 的傳送佇列，2.x 留下的當機與執行速度紀錄才不會在使用者回答之前傳出。
- Analytics 的紀錄不在這個佇列，存在它自己的資料庫；初始化之後套用「不收集」時，才以 `resetAnalyticsData()` 刪除。
- `Info.plist` 的三個收集開關都是關閉，使用者同意之前 SDK 不收集。
- 「不收集」指不傳出紀錄。App Check 不受這個選擇影響；不論是否同意，Analytics 都會在第一次啟動時向 Firebase 登記這次安裝的識別碼，之後啟動時憑證過期 (預設一週) 再更新一次，都不附帶紀錄；隱私權政策有寫明。SDK 本身的其他連線 (例如取得設定) 也可能發生。
- UI 測試預設記為不同意，直接進入主內容；`-BLUITestOnboarding` 才顯示同意頁。`-BLUITestShowOpenedAddress` 讓連結改成在提示框顯示網址，不開啟瀏覽器。
- 裝回同意頁之前的 build 時，它會重新開啟收集；再升級後依保存的選擇套用。

產物內的 `PrivacyInfo.xcprivacy` 宣告使用者預設值、磁碟空間與檔案時間的具名理由，以及下表的資料類型；細節見 [`.claude/rules/ios-firebase-privacy.md`](../../.claude/rules/ios-firebase-privacy.md)。

隱私權政策在 <https://buyledger.leoho.app/privacy>，App 的同意頁與設定頁都連到它，頁面放在 [`apps/website`](../website/README.md)。App Store Connect 的「App 隱私權」與隱私權政策網址也填這個位址。

App Store Connect 的「App 隱私權」依下表填寫，每一類都選「不會連結到使用者」與「不用於追蹤」。連結的 Firebase 產品、AI 總結傳出的欄位或供應商改變時，在同一個 PR 更新這張表、`PrivacyInfo.xcprivacy` 與隱私權政策，送審前核對表單：

| 表單的類別 | 收集的資料 | 用途 |
| --- | --- | --- |
| 位置 → 粗略位置 | 由 IP 位址推得的國家與城市 | 分析 |
| 使用者內容 → 其他使用者內容 | AI 總結傳出的類別、品名、數量、單價與幣別。Anthropic 預設[在 30 天內刪除](https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data)，違反使用政策或法律要求時保存更久，超過處理請求所需的時間，依 Apple 的[定義](https://developer.apple.com/app-store/app-privacy-details/)算收集 | App 功能 |
| 識別碼 → 裝置 ID | Firebase 為這次安裝產生的識別碼、App Attest 的證明；不收集廣告識別碼與供應商識別碼 (IDFV) | 分析、App 功能 |
| 使用資料 → 產品互動 | 看過的畫面與使用時間 | 分析 |
| 診斷 → 當機資料、效能資料、其他診斷資料 | 當機時的程式位置與裝置資訊、網路請求與畫面繪製的時間 | App 功能 |

填寫 App Store Connect 的「App 隱私權」問卷時，App Check 送出的資料對應到下列類別，用途都是 App 功能，不連結身分，也不用於追蹤。Firebase 的文件沒有指定類別，這是依資料內容判斷的。安裝識別碼的登記也會送出前兩項：

| App Check 送出的資料 | 問卷的類別 |
| --- | --- |
| Firebase user agent | 其他診斷資料 |
| 最近使用 App 的日期，和 user agent 一起送出 | 還沒決定：Firebase 的文件沒有列出這一項，填寫前再確認一次 |
| App Attest 的 attestation 與 assertion | 裝置 ID |

AI 摘要的商品明細由 App 直接送到 Anthropic，不經過後端。

### 帳本保護

「更多 → 設定」的「帳本保護」單一開關同時啟用「App 進入背景即上鎖」與「回到前景或冷啟動需通過驗證才顯示內容」，關閉時完全回到現況。開啟前需先通過一次系統本機驗證 (`BiometricAuthService`，涵蓋生物辨識與裝置密碼後備)，成功才寫入偏好；失敗、取消或裝置沒有設定密碼時開關回到關閉並以對話框說明原因。上鎖只保證回到前景需要驗證，不保證多工切換器縮圖排除內容 (已知取捨)；觸發訊號與接線規則見 [`.claude/rules/ios-navigation.md`](../../.claude/rules/ios-navigation.md) 的「App 鎖定」。

- `AppSession`：持有 `shared/` 的啟動與鎖定 Store，所有視窗共用；`BuyLedgerApp` 把 `\.scenePhase` 轉成 `AppScenePhase` 交給它，由 Store 決定上鎖與解鎖。
- `AppLockView`：鎖定時取代整個介面的阻斷畫面，只提供「重新驗證」(不提供跳過)。
- 設定頁的 `shared/` Store：負責啟用前的驗證與失敗說明，成功才寫回偏好；介面語言由啟動與鎖定的 Store 觀察同一份偏好，改變後所有視窗一起更新。
- UI 測試以 `-BLUITestAppLockEnabled` 直接抵達鎖定狀態、`-BLUITestBiometricScenario` 選擇驗證情境，全程不觸發系統生物辨識提示。

### 外部 API

- **BuyLedger 後端**：匯率 (`GET /v1/exchange-rates/TWD`)、幣別清單 (`GET /v1/currencies`)、AI 摘要的模型選單 (`GET /v1/ai-models`) 與憑證 (`POST /v1/ai-credentials`)，契約見 [`shared/backend-contract/`](../../shared/backend-contract/README.md)，請求一律經 `BackendClient`。`shared/` 的匯率與報價 Store 經 `SharedExchangeRateProvider` 呼叫 `ExchangeRateService.fetchLatest`，以新台幣為基準取最新匯率；主內容可以出現時，`shared/` 的 `AppSessionStore` 經 `SharedCurrencyCatalogProvider` 呼叫 `CurrencyMetadataService.refreshIfStale` 載入幣別主檔，在共用資料庫快取 7 天。
- **Anthropic (經 LKAIKit)**：`AISummaryService` 依 `AISummaryProvider` 建立 LKAIKit 的 chat client (Anthropic 為 `LKAnthropicClient`)，串流 `POST https://api.anthropic.com/v1/messages`，從「訂單」分頁清單的工具列開啟，依目前篩選結果串流產生 Markdown 商品明細總結 (可選擇的模型與預設模型由後端提供，在「更多」分頁的「設定」選擇，從未收到選單時使用 `claude-sonnet-5-6`；只有 Debug 可以自行輸入模型)；使用者在「更多 → 設定」儲存自己的金鑰時使用它，而且不向後端取得憑證，沒有才用後端發放的。憑證的取得與換新、30 秒的時間上限與失敗的呈現由 `shared/` 的 AI 摘要 Store 負責：取不到憑證或服務錯誤時進入失敗狀態並提供重試，後端不再提供時沒有重試，自己的金鑰被拒絕時說明到哪裡更換，面板關閉時取消串流。

**Fallback 原則**：遵循 root [README.md › 產品政策](../../README.md#產品政策)，匯率與分析 UI 顯示「—」、「尚無可用匯率資料」、「尚未有足夠可用於分析的資料」等空狀態，避免使用者誤信過期或內建匯率。

## Troubleshooting

### 建置停在 Embed Kotlin Swift Export

訊息寫「找不到 JDK 25」時，安裝 JDK 25。其他訊息來自 Gradle，在終端機執行 `cd shared && ./gradlew :bridge:checkSwiftInterface` 可以看到完整的錯誤 (不需要 Android SDK)，對照 [`shared/README.md`](../../shared/README.md#排錯) 處理。

### Snapshot baseline 漂移

設計大改時請刪掉對應 baseline (`BuyLedgerTests/SnapshotTests/__Snapshots__/<測試檔名>/*.png`) 讓下一次跑測試自動重建。Baseline 失準若不是來自設計變動，先確認 snapshot 跑在 iPhone 17 iOS 27.2 模擬器且外觀是淺色，以及拍攝用的畫面值是否都是固定的日期與金額，沒有讀現在時間。

### 重開模擬器

模擬器長時間連續跑後可能進入異常狀態 (例如轉向測試失敗且 App 視窗維持直向)，先重開模擬器再重跑，重開後仍失敗才是真問題。`mobilebuildmcp` 沒有關機指令，做法是先開啟 Device Hub 再結束它 (結束時會把模擬器全部關機)，再開機 (Device Hub 的 App 名稱是 `DeviceHub`)：

```bash
# 開啟 Device Hub
mobilebuildmcp simulator-management open

# 結束 Device Hub，模擬器會全部關機
osascript -e 'tell application "DeviceHub" to quit'

# 開機
mobilebuildmcp simulator-management boot
```

### 模擬器硬體鍵盤狀態

模擬器處於硬體鍵盤狀態時軟體鍵盤不出現：數字欄的 `Keyboard` 只剩全寬、高約 64 的工具列，同樣會被判成浮動面板；文字欄與搜尋欄的 `Keyboard` 高度為 0。UI 測試的失敗訊息為「數字鍵盤未呈現，無法收起」、「數字鍵盤或 Popover 未能收起 (呈現方式：浮動數字面板)」或「點欄位左側後，未取得鍵盤焦點或鍵盤與數字 Popover 框線未穩定」。這屬於環境狀態，不用改測試 helper 或 App，依下列順序處理：

1. 先在該台模擬器的 Safari 聚焦網址列：同樣沒有軟體鍵盤就確定是環境狀態。
2. 先以 CLI 切換，不必先手動操作 Device Hub：`mobilebuildmcp simulator-management toggle-connect-hardware-keyboard --simulator-id <模擬器識別碼>`。這個指令需要輔助使用權限，而且只送出快捷鍵，回報成功也不一定生效：Device Hub 選單的勾選和執行前相同，就是沒有生效。
3. 沒有生效再到 Device Hub 的 Device 選單處理：Simulate Hardware Keyboard 有勾就取消，沒勾也先勾上再取消 (顯示未勾不代表已生效)；仍沒有鍵盤再切換軟體鍵盤 (`toggle-software-keyboard`)。
4. 重開模擬器不會清除這個狀態；以 Safari 出現軟體鍵盤，且重跑 `OrderEditKeyboardDismissUITests` 通過判定已恢復。
