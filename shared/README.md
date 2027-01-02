# 共用模組

iOS 與 Android 共用的 Kotlin Multiplatform 程式碼，是一個獨立的 Gradle build。iOS App 每次由 Xcode 建置時都會編譯它，並以 Swift Export 產生 Swift 模組。

## 前置需求

| 項目 | 版本 | 用途 |
| --- | --- | --- |
| JDK | 25 (例如 [Temurin](https://adoptium.net/temurin/releases/?version=25)) | 執行 Gradle；建置 iOS App 也需要 |
| Xcode | 27 以上 | 編譯 iOS target 與產生 Swift 介面 |
| Android SDK | Platform 37 | 編譯與測試 Android target；只建置 iOS App 時不需要 |

Android SDK 的位置寫在 `shared/local.properties` (不提交)：

```properties
sdk.dir=/Users/<你的帳號>/Library/Android/sdk
```

## 建置與測試

```bash
cd shared
./gradlew check                        # 所有測試、模組分層、KDoc、Kotlin 排版與 Swift 介面檢查
./gradlew testAndroidHostTest          # 只跑 JVM 上的測試，最快
./gradlew iosSimulatorArm64Test        # 在 iOS 模擬器上跑
./gradlew :data:connectedAndroidDeviceTest  # 在連接的 Android 裝置或模擬器上跑 `:data` 的測試，`check` 不包含它
./gradlew checkModuleLayers            # 只檢查模組依賴、函式庫歸屬、帳本的建立與寫入入口、畫面層引用的型別、計算有沒有讀取系統時間
./gradlew checkParityFixtures          # 只檢查每個對照檔都有模組負責，以及案例數
./gradlew checkKDoc                    # 只檢查每個宣告都有完整的 KDoc
./gradlew ktlintCheck                  # 只檢查 Kotlin 排版，範圍是整個版本庫，包含 apps/android
./gradlew ktlintFormat                 # 自動修正排版，範圍和 ktlintCheck 相同
./gradlew :bridge:checkSwiftInterface  # 只檢查 Swift 介面
```

第一次執行會下載 Kotlin/Native 編譯器 (放在 `~/.konan`)，需要幾分鐘。

Xcode 的 Debug 建置會傳入 `-Pbuyledger.debugBridge=true`，把 `bridge/src/iosDebugMain/`、`:interop-probe` 與 `:debug-support` 加進 `:bridge`。上面的指令不編譯 `bridge/src/iosDebugMain/`，改到它，或改到這兩個模組的公開介面時以下列指令確認能編譯：

```bash
./gradlew :bridge:compileKotlinIosSimulatorArm64 -Pbuyledger.debugBridge=true
```

## 結構

```text
shared/
├── settings.gradle.kts             # 模組清單
├── gradle/libs.versions.toml       # 所有版本
├── build-logic/                    # 各模組共用的設定與檢查任務
├── core-model/                     # 領域值型別、十進位運算、日曆與名稱排序
├── domain/                         # 財務公式、統計與主檔規則
├── capabilities/                   # 平台能力介面、偏好設定規則、AI 供應商目錄、憑證與模型選單的使用規則
├── data/                           # 共用帳本資料庫、照片檔案與 repository；資料表在 src/commonMain/sqldelight/
├── migration/                      # 把 SwiftData 的資料匯入共用帳本、清空或移開帳本，以及記錄切換與比對的結果
├── presentation/                   # 畫面的 Store：每個畫面一個套件，含狀態、意圖、輸出與 reducer
├── network/                        # Android 的後端用戶端：匯率、幣別清單、AI 摘要的憑證與模型選單；iOS 用 Swift 的 Service
├── interop-probe/                  # 驗證 Swift Export 行為的型別，只在 Debug 建置使用
├── debug-support/                  # 測試的種子資料、寫入內容與讀回照片的入口、讀寫失敗的替身，只給 iOS 的 Debug 建置與 Android 的 instrumented 測試使用
├── bridge/                         # 依賴組裝與 Swift 入口；api/ 是 Swift 介面摘要，src/iosDebugMain/ 只給 Debug 使用
├── parity-support/                 # 讀取與比對對照資料的測試程式，直接編進各模組的測試
├── backend-contract/               # App 與後端的契約與 JSON 樣本，不是模組，由 `:network` 的測試讀取，見該目錄的 README.md
└── fixtures/                       # 兩個平台的對照資料：parity/ 是公式與寫入結果，dataset/ 是帳本 checksum，platform/ 是平台能力
```

模組只能依賴較低層的模組：

| 層 | 模組 | 平台 | 內容 |
| --- | --- | --- | --- |
| 0 | `:core-model` | iOS、Android | 領域值型別與基礎介面 |
| 1 | `:domain` | iOS、Android | 財務公式、統計與主檔規則，只有純計算 |
| 1 | `:capabilities` | iOS、Android | 平台能力介面與值型別、偏好設定規則、AI 供應商目錄、憑證與模型選單的使用規則 |
| 1 | `:interop-probe` | iOS | 驗證 Swift Export 行為的型別，只有 Debug 建置的 `:bridge` 會依賴它 |
| 2 | `:data` | iOS、Android | 共用帳本資料庫、照片檔案與 repository |
| 3 | `:migration` | iOS | 把 SwiftData 的資料匯入共用帳本、清空或移開帳本，以及記錄切換、比對結果與舊資料退役的時間 |
| 3 | `:presentation` | iOS、Android | 畫面的 Store：狀態、意圖、輸出與 reducer，以及兩個平台共用的導覽目的地 |
| 3 | `:network` | Android | 後端的用戶端與回應的解碼、匯率與幣別清單的能力，以及取得 AI 摘要的憑證與模型選單的能力 |
| 3 | `:debug-support` | iOS、Android | UI 測試的種子資料、讓測試寫入內容與讀回照片的入口，與讓讀取或寫入失敗的替身，只有 iOS Debug 建置的 `:bridge` 與 Android App 的 instrumented 測試會依賴它 |
| 4 | `:bridge` | iOS、Android | 組裝所有模組，提供 Swift 與 Android App 的入口 |

其他模組隨功能搬移陸續加入，完整的表見 `openspec/` 的 `kmp-shared-module` 規格。

## 共用帳本資料庫

`:data` 以 SQLDelight 存取 `BuyLedger-shared.db`，是 iOS 的正式資料。裝置上有之前版本留下的 SwiftData 時，App 第一次以它為主之前從 SwiftData 匯入；之後畫面都讀寫這裡，不再使用 SwiftData。

| 目錄 | 內容 |
| --- | --- |
| `data/` | `DatabaseHandle` (開啟、建立、關閉)、`LedgerWriter` (寫入的唯一入口)、`LedgerQueries` (給畫面訂閱的查詢)、各 repository 與結果型別 |
| `data/records/` | 資料列與領域值型別的轉換，以及主檔的寫入規則 |
| `data/photo/` | 照片檔案的存放、清理與修復 |
| `data/checksum/` | 帳本的序列化與 checksum |

| 資料表 | 內容 |
| --- | --- |
| `LedgerOrder` | 訂單；主檔與開團以名稱參照，不設外鍵 |
| `OrderItem`、`OrderFeeEntry`、`OrderCategory`、`OrderCampaign`、`OrderMergedSource`、`OrderPhoto` | 訂單的清單，隨訂單刪除；`OrderPhoto` 只存雜湊與大小 |
| `Category`、`PaymentMethod`、`ReconciliationStatus`、`FeeItem` | 主檔，名稱不重複 |
| `OrderSource`、`OrderSourceFee`、`OrderSourceAcceptedPaymentMethod`、`OrderSourceAcceptedPaymentMethodFee` | 訂單來源與它的費用、接受的付款方式 |
| `Campaign`、`CampaignReminder` | 開團與行事曆提醒 |
| `CurrencyMetadata` | 幣別清單的快取，可以重新下載，不計入 checksum |
| `MigrationMeta`、`MigrationIssue` | 遷移狀態與遷移時發現的資料問題 |

- **`MigrationMeta` 的鍵**列在 `MigrationMetaKey`，每個鍵都標明清空帳本、移開資料庫之後是否保留。
- **照片**放在呼叫端指定的照片目錄，檔名是內容的 SHA-256，相同的照片只存一份。App 先把新照片寫進暫存目錄，再把路徑交給 repository。
- **checksum** 是整份帳本依固定格式序列化後的 SHA-256，用來判斷兩個資料庫的內容是否相同。
- **寫入**經 `LedgerWriter` 依到達的順序一次提交一筆，提交後變更序號加一，訂閱中的查詢依它重新讀取。

完整規則見 `openspec/` 的 `shared-ledger-database` 與 `ledger-dataset-checksum` 規格。

### 遺失的照片

從不含照片的備份還原之後，訂單的照片只剩資料列，檔案不在裝置上。這些照片仍屬於訂單：

| 操作 | 檔案不在時 |
| --- | --- |
| `OrderRepository.fetchOrderPhotos` | 照樣列出，`path` 是 `null` |
| `OrderRepository.fetchPhotoFiles` | 整組失敗，原因是 `PhotoCorruption` |
| 存檔時沿用照片 (`PhotoInput.Stored`) | 保留資料列，不檢查檔案；沒有任何訂單引用它時才需要檔案 |

### 移開帳本

`:data` 的 `moveLedgerAside` 關閉連線，把整個資料庫目錄改名，再建立空的資料庫，不刪除檔案，也不開啟被移開的資料庫。iOS 由 `LedgerReset` 呼叫，Android 由 App 的 `AndroidLaunchPreparer` 呼叫。中斷後以同一個目標再呼叫一次就會接著做，呼叫的順序寫在它的 KDoc。

### 匯入與清空

`:migration` 的物件由 `:bridge` 的 `SharedEnvironment` 交給 Swift：

| 物件 | 用途 |
| --- | --- |
| `MigrationLedger` | 開啟或建立共用資料庫、讀取遷移狀態、記下沒有舊資料或從空白開始的標記、記錄問題、清理照片 |
| `LegacyImportSession` | 一次匯入：`begin` 清空帳本，`append…` 依序交付資料，`finish` 在一個交易內寫入並比對 checksum |
| `LedgerReset` | iOS 清空帳本或移開整個資料庫目錄的唯一入口 |
| `PrimarySwitchJournal` | 記錄切換前比對的結果，以及切換與舊資料退役的時間 |

- **照片以檔案路徑交付**：Swift 把照片寫進 `photoStagingDirectory`，`appendPhoto` 移進照片目錄。
- **checksum 相同才算完成**；不同時清空帳本，並把不同的地方記進 `MigrationIssue`。
- **中斷後重新開始**：沒有完成標記的帳本不會被使用，下次匯入先清空再重做，已經放好的照片會沿用。

完整規則見 `openspec/` 的 `legacy-store-import` 規格。

### 修改資料表

1. 修改 `.sq`，並在 `data/src/commonMain/sqldelight/migrations/` 新增 `<目前版本>.sqm`。
2. 執行 `./gradlew :data:generateCommonMainLedgerDatabaseSchema` 產生新版本的快照 `databases/<新版本>.db`，一起提交。
3. 執行 `./gradlew :data:check`：它把每個舊版本的快照升級到最新版，再和 `.sq` 比對，少寫遷移或少一個快照都會失敗。

版本較舊的檔案先檢查再升級，毀損的檔案不會升級。升級失敗時 `OpenDatabaseResult.Unreadable` 的 `reason` 是 `NOT_UPGRADED`，檔案維持原本的版本與內容，釋出空間或更新 App 後重試就能開啟；`DAMAGED` 才代表檔案毀損，`NOT_OPENED` 是這次打不開。畫面不要引導使用者移開或刪除升級失敗的帳本。測試以 `fileDriverFactory` 傳入別的 schema，模擬升級成功與失敗。

iOS 目前的啟動流程還沒有區分這幾種：`:migration` 的 `OpenLedgerResult.Unreadable` 只帶診斷代碼，已經切換的裝置在阻擋畫面提供移開帳本，還沒有切換而舊資料有訂單的裝置會自動移開再重新匯入。新增第一個 `.sqm` 之前，先改用 `LaunchLedger` 回報的 `LaunchFailureReason`。

## 對照測試

公式與寫入結果放在 `fixtures/parity/` 與 `fixtures/dataset/`，平台能力的案例放在 `fixtures/platform/`。

`:core-model` 與 `:domain` 的計算要和 Swift 逐位相同，以 [`fixtures/parity/`](fixtures/parity/README.md) 的對照檔驗證：Swift 錄下結果，Kotlin 在 Android host 與 iOS 模擬器各算一次並比對。Swift 版本已移除的主題 (目前是 `campaign-summary`、`customer-rows`、`quote-pricing`、`dashboard-stats`、`fee-entry-resolution`、`insights-stats` 與 `repository-scenarios`) 不再重錄，`checkParityFixtures` 檢查它們的案例數，少了案例會失敗；iOS 端另以 `CustomersStoreParityTests` 與 `InsightsStoreParityTests` 經共用 Store 讀出 `customer-rows` 與 `insights-stats` 的案例。`:data` 驗證每個寫入操作的結果 (`fixtures/parity/repository-scenarios.json`) 與帳本 checksum ([`fixtures/dataset/`](fixtures/dataset/README.md))。

`fixtures/platform/` 是平台能力的案例，檔案形狀和 `parity/` 相同，由 `apps/ios/BuyLedgerTests/Parity/Platform/` 的測試產生與比對，不要手改 (例外是 `navigation-cases.json`，由人工維護，見 [`apps/android/README.md`](../apps/android/README.md#和-ios-共用的案例表))；重錄時同樣設定 `BL_RECORD_PARITY_FIXTURES=1`，`-only-testing` 改成下表的測試型別：

| 檔案 | 內容 | Swift 測試 | Kotlin 端 |
| --- | --- | --- | --- |
| `preferences-cases.json` | 偏好設定的讀取、預設值與寫入格式 | `SettingsServiceCaseTests` | `:capabilities` 驗證 |
| `ai-summary-provider-catalog.json` | AI 摘要的供應商與內建的預設模型 | `AISummaryProviderCatalogTests` | `:capabilities` 驗證 |
| `exchange-rate-cases.json` | 匯率回應的解析與錯誤分類 | `SharedExchangeRateProviderCaseTests` | `:network` 驗證 |
| `currency-catalog-cases.json` | 幣別清單的快取與更新 | `SharedCurrencyCatalogProviderCaseTests` | `:network` 驗證 |
| `backend-client-cases.json` | 呼叫後端時使用的 App Check token、重試與錯誤分類 | `BackendClientCaseTests` | `:network` 驗證 |
| `backend-ai-service-cases.json` | AI 憑證的解封、模型選單的解析與錯誤分類 | `SharedBackendAIProviderCaseTests` | `:network` 驗證 |
| `ai-summary-failure-cases.json` | AI 供應商回應的片段與錯誤分類 | `SharedAISummaryGeneratorCaseTests` | `apps/android` 的 `AISummaryFailureCaseTableTest` 驗證 |
| `formatting-cases.json` | 金額、百分比、數字、日期與名稱的顯示格式 | `FormattingCaseTests` | `apps/android` 的 `FormattingCaseTableTest` 驗證 |
| `navigation-cases.json` | 導覽的規則：每個操作之後的分頁、返回堆疊與呈現項目 | 依規則人工維護，不重錄 | `apps/android` 的 `AppCoordinatorTest` 驗證 |

每份檔案由哪個模組驗證列在 `ParityFixtures`，模組以 `<主題>Parity` 提供實作 (需要建立實例的類別在登記時標 `isSubjectClass`)；由 Android App 驗證的檔案列在 `androidAppFixtures`。

```bash
./gradlew :core-model:allTests :domain:allTests :capabilities:allTests :data:allTests
```

`:data` 的 `commonTest` 也在 Android 裝置上執行，包含寫入操作與 checksum 的對照：電腦上的測試用 JDBC，只有裝置上才會用到 Android 的資料庫驅動與系統內建的 SQLite。先啟動模擬器或接上裝置，指令會在每一台連接的裝置上各跑一次；改到資料表、驅動或照片檔案的操作時，在 API 36 與最新版各跑一次：

```bash
./gradlew :data:connectedAndroidDeviceTest
./gradlew :data:connectedAndroidDeviceTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.leoho.buyledger.shared.data.AndroidDriverFactoryTest  # 只跑一個類別
```

外掛 `buyledger.parity-fixtures` 在建置時把對照檔寫成測試原始碼，並替每個主題產生測試類別，兩個平台因此讀到同一份內容。哪個模組負責哪些主題寫在 `build-logic` 的 `ParityFixtures`。

## Swift 端怎麼使用

```swift
import BuyLedgerShared

let configuration = SharedConfiguration(
    databaseDirectory: databaseDirectory.path,
    photosDirectory: photosDirectory.path,
    clockEpochMillis: nil,                                     // 測試可以固定現在的時間
    allowsCustomAIModels: false                                // 只有 Debug 可以自行輸入 AI 摘要的模型
)
let bindings = IosPlatformBindings(                            // App 實作的平台功能，App 內由 `PlatformBindingsAssembly` 組成
    storeFaultReporter: SharedStoreFaultReporter(),
    network: IosNetworkBindings(…),                            // 匯率、幣別清單，以及後端發放的 AI 憑證與模型選單
    aiSummary: IosAISummaryBindings(…),                        // AI 摘要，以及保存使用者自己的金鑰
    device: IosDeviceBindings(…)                               // 偏好、驗證、曆法與環境事件
)
let result = initKoin(                                         // App 啟動時呼叫一次
    configuration: configuration,
    bindings: bindings
)
let ledger = appSharedEnvironment().migrationLedger()          // 取用 App 的物件
let store = appSharedEnvironment().makeDashboardStore()        // 每次呼叫建立一個畫面的 Store，用完要 `close()`
let environment = makeSharedEnvironment(                       // 測試用的獨立環境
    configuration: configuration,
    bindings: testBindings                                     // 不和其他環境共用
)
```

- Swift 看得到的是 `:bridge` 的公開宣告，以及這些宣告提到的其他模組型別。後者在各自的 Swift 模組，使用時要另外 `import`，而且只能用完整套件路徑，所以每個模組宣告一個別名：

  ```swift
  import BuyLedgerSharedData

  typealias SharedData = ExportedKotlinPackages.com.leoho.buyledger.shared.data
  ```

  Kotlin 標準函式庫的型別 (例如 `clock()` 回傳的 `Clock`) 在 `KotlinStdlib`。
- 公開宣告的清單提交在 [`bridge/api/BuyLedgerShared.swift-api.txt`](bridge/api/BuyLedgerShared.swift-api.txt)。改動公開宣告或升級 Kotlin 之後執行 `./gradlew :bridge:updateSwiftInterface` 更新，審查時看這份檔案的差異就知道 Swift 端會受到什麼影響。自己的模組列出完整宣告，標準函式庫與 coroutines 只列出型別名稱。

## Android 端怎麼使用

`apps/android` 以組合建置依賴 `:bridge`，直接使用各模組的 Kotlin 型別，不經過 Swift 介面：

```kotlin
val configuration = SharedConfiguration(
    databaseDirectory = databaseDirectory.path,
    photosDirectory = photosDirectory.path,
    clockEpochMillis = null,                                   // 測試可以固定現在的時間
    allowsCustomAIModels = false,                              // 只有 Debug 可以自行輸入 AI 摘要的模型
)
val bindings = AndroidPlatformBindings(                        // App 實作的平台功能，App 內由 `makePlatformBindings` 組成
    nameCollator = nameCollator,                               // 名稱的排序
    storeFaultReporter = storeFaultReporter,
    network = makeBackendNetworkBindings(…),                   // 匯率、幣別清單、AI 憑證與模型選單；App 只交出 engine、主機與 App Check token
    aiSummary = AndroidAISummaryBindings(…),                   // AI 摘要，以及保存使用者自己的金鑰
    device = AndroidDeviceBindings(…),                         // 偏好、驗證、曆法與環境事件
)
startSharedKoin(context, configuration, bindings)              // 行程啟動時呼叫一次
val store = appSharedEnvironment().makeCustomersStore()        // 每次呼叫建立一個畫面的 Store，用完要 `close()`
val environment = makeSharedEnvironment(                       // 測試用的獨立環境，以 `copy` 換掉其中幾個平台功能
    context,
    configuration,
    bindings.copy(nameCollator = testCollator),
)
```

測試要讓讀取或存檔失敗時，在建立 Store 之前以 `:debug-support` 的替身包住帳本的讀寫。寫入用 `makeFaultyOrderEdits`、`makeFaultyCampaignEdits` 與 `makeFaultyLookupEdits` 包住，由 `LedgerWriteFault` 依 `LedgerWriteTarget` 決定每次寫入要不要失敗；讀取與開團提醒連結的寫入照常。App 只能以 `androidTestImplementation` 依賴這個模組，呼叫的地方要 opt in `SharedTestingApi`：

```kotlin
val original = environment.ledgerAccess()
environment.replaceLedgerAccess(
    original.copy(queryLoader = makeFaultyLedgerQueryLoader(original.queryLoader, fault)),
)
```

## 畫面與寫入的量測

App 以 `-O` 編譯、Kotlin framework 為 Release，不平行執行；模擬器是 iPhone 17 (iOS 27.2)，實機是 iPhone 12 (iOS 26.7.3)。執行方式見 [`apps/ios/README.md`](../apps/ios/README.md) 的「效能測試」。

| 項目 | 模擬器 | 實機 | 門檻 |
| --- | --- | --- | --- |
| 2,000 列的訂單清單逐字搜尋，送出意圖的 p95 (80 次) | 2.9 毫秒 | 2.8 毫秒 | 8 毫秒／16 毫秒 |
| 同上，每按一鍵主執行緒忙碌的 p95 | 120 毫秒 | 119 毫秒 | 只記錄 |
| 240 列對照，送出意圖／主執行緒忙碌的 p95 | 1.0／72 毫秒 | 1.0／71 毫秒 | 只記錄 |
| 5,000 列邊輸入邊重建，送出意圖的 p95 | 6.5 毫秒 | 7.0 毫秒 | 只記錄 |
| 四個分頁都建立時改變一筆訂單的狀態，處理器時間的中位數比只有訂單分頁時多多少 (2,000 筆訂單) | 沒有增加 | 9 毫秒 | 100 毫秒 |
| 開啟客戶頁到第一份內容的 p95 (500 筆訂單、80 位客戶，20 次) | 92 毫秒 | 71 毫秒 | 100 毫秒 |
| 客戶頁開著時寫入一筆訂單，寫入返回到畫面更新的中位數 | 44 毫秒 | 44 毫秒 | 84 毫秒 (2.8.0 的兩倍) |
| 同上，主執行緒忙碌的中位數／p95 | 14／16 毫秒 | 14／17 毫秒 | 只記錄 |
| 報價頁輸入金額與目標毛利，每按一鍵主執行緒執行時間的中位數／p95 (70 次) | 17／27 毫秒 | 35／38 毫秒 | p95 100 毫秒 |
| AI 摘要連續收到 500 個片段，對映成畫面值的時間總和 | 3.2 毫秒 | 2.2 毫秒 | 只記錄 |

- **金額的換算**：清單每次按鍵都重新篩選時，把全部列的金額重新換成 `Decimal` 要 13.2 毫秒，所以沿用同一個 Kotlin 列已經換算好的 Swift 列 (`apps/ios` 的 `Shared/SharedStore/SharedRowCache.swift`)。只有這種長清單需要，其他畫面在對映時直接換算。
- **訂單清單的基準**：2.8.0 在模擬器以同樣的 2,000 筆訂單逐字搜尋，每按一鍵主執行緒忙碌的 p95 是 151 毫秒。清單的 View 有 `Binding` 欄位時 (以閉包或 `@Bindable` 建立都一樣)，每按一鍵會重算整份清單好幾次，比 2.8.0 還慢。
- **離開畫面的分頁**：總覽、開團與分析不在畫面上時收下新的帳本但不計算，回到分頁才計算一次，所以四個分頁都建立時，改變一筆訂單的處理器時間沒有明顯增加。
- **記憶體**：重建 10 次之後沒有持續增加，對映不需要以 `autoreleasepool` 分批。
- **客戶頁的基準**：2.8.0 以同樣的訂單在模擬器量，加入一筆訂單後主執行緒忙碌的中位數 42 毫秒、p95 44 毫秒，統計與畫面都在主執行緒。改用共用 Store 後統計在背景計算，含讀取資料庫的全程仍和 2.8.0 相近。
- **報價頁的基準**：2.8.0 以同樣的輸入量，每按一鍵的中位數／p95 是模擬器 18／21 毫秒、實機 24／26 毫秒。改用共用 Store 後實機每按一鍵多約 11 毫秒，離看得出延遲的 100 毫秒還遠。
- **照片的檢查在獨占區段之外**：在區段內讀過全部照片時，實機的存檔最久要等 1.50 秒。

## 接到 iOS App 的方式

Xcode 的 App target 在編譯 Swift 之前執行 `apps/ios/scripts/embed-kotlin-shared.sh`，由它呼叫 `./gradlew :bridge:embedSwiftExportForXcode`。Xcode 每次建置都會執行這個步驟，要不要重新編譯由 Gradle 判斷。

- **建置時間**：`shared/` 沒有改動時幾乎不變。iPhone 17 模擬器的 Debug 建置各量三次取中位數，沒有任何改動時由 14.8 秒變成 15.0 秒，改一個 Swift 檔時由 36.3 秒變成 36.4 秒。第一次建置要完整編譯 Kotlin，這一步約 30 秒，另加下載編譯器的時間。
- **SwiftUI Preview**：Xcode 需要重新建置時會執行這個步驟，只重新整理畫面時不會。
- **只有一份 Kotlin runtime**：共用程式碼靜態連結進 App，測試 bundle 使用 App 裡的那一份。測試 bundle 若自己也連結一份，兩邊的全域容器會不同，測試結果不可信，`SharedBridgeTests` 會失敗。要找出原因時以下列指令檢查測試 bundle，結果應為 0：

  ```bash
  nm <建置輸出>/BuyLedger.app/PlugIns/BuyLedgerTests.xctest/BuyLedgerTests | grep -v ' U ' | grep -c 'kfun:'
  ```

## Swift Export 互通實測

官方文件沒有寫明、但介面規則會依賴的行為。測試都在 `apps/ios/BuyLedgerTests/SharedBridge/` 的 `SwiftExport*Tests`，寫「手動實驗」的項目會讓行程終止、無法編譯，或要重複數百次才看得出來，不放進常駐測試。結果來自 Kotlin 2.5.0、iPhone 17 模擬器 (iOS 27.2) 的 Debug 建置，日期是 2026-12-23。最後兩列的 App 體積與啟動時間是整個 App 的比較，量法寫在該列。

| 項目 | 結果 | 證據 |
| --- | --- | --- |
| `suspend` 函式或 `Flow` 拋出例外 | Swift 收到錯誤，`String(describing:)` 是例外的訊息；`Flow` 先送完已送出的值 | `suspendThrow_*`、`flowThrow_*` |
| 非 `suspend` 函式拋出例外 | App 直接終止，Swift 接不到 | 手動實驗：從 Swift 呼叫內容只有 `error("…")` 的函式 |
| Swift 取消 `Task` 或離開迴圈 | Swift 收到 `CancellationError`，Kotlin 的 coroutine 與收集都停止 | `taskCancel_*`、`flowCancel_*` |
| 離開迴圈後重新收集 `Channel` 型 `Flow` | 從還沒收到的值接續 | `flowResume_*` |
| 取消收集的同時 Kotlin 送出值 | 500 次有 389 次遺失一個值，沒有重複 | 手動實驗：取消與送出並行，再重新收集 |
| 取消 `Task` 的同時 `suspend` 函式回傳值 | 函式內切換 dispatcher 時，500 次有 2 次 Kotlin 已產生值但 Swift 只收到取消；沒有切換時 0 次 | 手動實驗：取消與回傳並行，比對兩邊的次數 |
| 執行緒 | `await` 之後回到呼叫端的 actor，由 Swift 保證；Kotlin 函式在哪個執行緒執行由它的 dispatcher 決定 | Swift 語言規則 |
| `StateFlow` | `.value` 可讀，收集時先收到目前的值 | `stateFlow_*` |
| 其他模組的介面與型別 | 可以在 Swift 實作、建立與比較，只能用完整套件路徑 | 整組測試使用 `:interop-probe` 的型別 |
| Swift 實作同步成員 | 在 Kotlin 呼叫它的執行緒執行並直接回傳；從主執行緒進入 Kotlin 時也留在主執行緒 | `crossLanguageSync_*` |
| Swift 實作 `suspend` 成員 | 可行；Swift 的錯誤成為 Kotlin 例外，Kotlin 取消或逾時會取消 Swift 的 `Task` | `crossLanguageSuspend_*` |
| Kotlin 取消之後 | Kotlin 會等 Swift 的實作結束，而且仍收到它回傳的值 | `crossLanguageSuspend_Swift不理會取消_*` |
| Swift 自行拋出 `CancellationError` | Kotlin 收到取消例外，但自己沒有被取消，`ensureActive()` 分辨得出來 | `crossLanguageSuspend_Swift自行拋出取消_*` |
| 在 `NonCancellable` 裡呼叫 | 外層取消時 Swift 的 `Task` 不會收到取消，結果照常交回 | `crossLanguageSuspend_不可取消的範圍_*` |
| Swift 以回呼交回結果 | 可行，取消也能經 Swift 回傳的物件傳達；沒有採用，保留作為 `suspend` 失效時的退路 | `crossLanguageCallback_*` |
| Swift 送一串值給 Kotlin | 經 Kotlin 提供的物件送出，順序不變；Kotlin 停止收集時 Swift 的工作收到取消 | `swiftToKotlinStream_*` |
| 物件釋放 | 兩邊都不再使用，並在 Kotlin 回收之後釋放；Kotlin 2.5.0 需要下一節的修正 | `lifetime_*` |
| 迴圈裡大量讀取物件 | 迴圈沒有 `await` 也沒有 `autoreleasepool` 時，讀過的 200 個狀態在迴圈結束後都還沒釋放；有其中一項時只留目前的一個 | 手動實驗：拿掉 `lifetime_*` 的 `autoreleasepool` |
| `Sendable` | 類別、data class 與列舉都不是；直接捕捉會編譯失敗，經 `KotlinReference` 可行 | `sendable_*`；手動實驗：在 `Task` 直接使用 Kotlin 物件 |
| 型別對應 | `Long`／`Int`／`Boolean` 對應 `Int64`／`Int32`／`Bool`，可為 null 的值是 optional，`List` 是 Swift 陣列 | `typeMapping_*` |
| data class、sealed、列舉 | 可建立並以 `==` 比較；`sealedType()` 與列舉可窮舉 | `dataClass_*`、`sealed_*`、`enumMapping_*` |
| 元素是列舉的清單與集合 | 可以編譯，Swift 讀取時轉型失敗，App 終止；單一的列舉正常。`Flow` 的元素走同一段轉型。改放包住列舉的 data class | 手動實驗：讀取 `List<OrderStatus>` 的屬性；`Flow` 看產生的 `KotlinCoroutineSupport.swift` |
| Kotlin 新增列舉的 case | 沒有 `default` 的 `switch` 編譯失敗，不會漏處理 | 手動實驗：在驗證模組的列舉加一個 case |
| 參數預設值 | 不匯出，Swift 必須傳全部參數 | 介面摘要 |
| 字串 | emoji、組合字元與控制字元來回後位元組相同 | `stringRoundTrip_*` |
| `ByteArray` | 可以讀取並傳回 (要 `import KotlinStdlib`)，每個元素各跨一次語言；Swift 建立它的寫法可以編譯，執行時終止 App | `binaryTransfer_*`；後者看產生的 `KotlinStdlib.swift` |
| `NSData` | 可以當參數，整份內容留在記憶體 | `binaryTransfer_*` |
| 以路徑交接 500 KB 檔案 | 寫檔、讀取與雜湊共約 1 毫秒 | `binaryTransfer_*` |
| 5,000 筆訂單 (每筆 22 個欄位、3 個品項) | Kotlin 傳到 Swift 約 23 毫秒；Swift 建立並傳到 Kotlin 約 125 毫秒 | `collectionCopyCost_*` |
| 短名稱與 App 型別相同 | 同時 `import` 兩者的檔案編譯失敗 (`ambiguous use`)；短名稱來自 `rootPackage`，只有 `:bridge` 設定 | 手動實驗：在 `:bridge` 宣告 `LedgerOrder` |
| 進入點提到 `HIDDEN` 模組的型別 | 可以編譯，呼叫時 App 終止 | 手動實驗：把 `:core-model` 設為 `HIDDEN` |
| Swift package 產生方式 | 可用於 App，但每次改 Kotlin 都要重新匯出，Debug 與 Release 各一份，因此維持由 Xcode 直接整合 | 官方文件 |
| App 體積 | 2.5.0 (422) 到 2.6.0 (423)，App 主程式由 15.3 MB 增為 16.8 MB，整個 App 由 18.3 MB 增為 19.8 MB；差距包含 Kotlin、Swift 的改動與 Xcode 版本 | 比較兩個版本 Release 封存檔 (`.xcarchive`) 內的 App，分別以 Xcode 27.2 與 27.3 打包 |
| App 啟動時間 | 沒有差別：2.5.0 (422) 平均 3.204 秒，2.6.0 (423) 平均 3.202 秒 | `BuyLedgerUITests` 的 `LaunchPerformanceTests`，模擬器的 Debug 建置，各 5 次；不代表實機的 Release 版 |

### Kotlin 2.5.0 的物件釋放修正

Kotlin 2.5.0 交給 Swift 的物件都不會釋放 ([KT-90382](https://youtrack.jetbrains.com/issue/KT-90382))，原因是產生的 `KotlinBase.h` 少了所有權標註。`build-logic` 的 `FixSwiftRuntimeHeader` 在產生 Swift package 之後補上，內容和上游的修正相同；`embed-kotlin-shared.sh` 再檢查 App 實際使用的標頭檔，沒有標註就讓建置失敗。

2.5.10-RC 起包含上游的修正 (2026-12-24 查詢，Maven Central 還沒有)。每次出 build 與 App Store 送審之前各查一次，2.5.10 已發佈就先升級。升級後 `./gradlew check` 會失敗並提醒刪除這個修正。

### 升級 Kotlin

1. 查 Kotlin 的相容表，一起調整 Gradle 與 AGP，另開一個 PR。
2. 執行 `./gradlew check`。介面和摘要不同時，確認差異後執行 `./gradlew :bridge:updateSwiftInterface`。
3. 跑 iOS 的 `SwiftExportCoroutineTests`、`SwiftExportPlatformTests`、`SwiftExportValueTests`、`SwiftExportLifetimeTests`、`SharedBridgeTests` 與 `SharedBridgeInterfaceTests`。
4. 在測試 log 找「以路徑交接」與「5,000 筆」的耗時，和上表比較；測試不檢查時間。
5. 確認清單能不能直接以列舉為元素交給 Swift：可以的話移除 `OrderStatusOption` 與 `build-logic` 對這種清單的檢查。
6. 結果改變時，在同一個 PR 更新上表與受影響的規則；手動實驗的項目在大版本升級時重做。

## 持續整合

`.github/workflows/ci.yml` 的 `shared-tests` job 在 Linux 執行 Android host 測試、模組依賴、對照檔與 KDoc 檢查，以及資料庫的遷移驗證與快照檢查；`shared-ios-tests` job 在 macOS 執行 iOS 模擬器測試、Swift 介面檢查與實機架構的連結。兩者只在改到 `shared/` 或 `.github/` 的 Markdown 以外的檔案時執行 (由 `changes` job 判斷，後端的部署流程 `backend-deploy.yml` 不算)，都不使用 repository secret。`:data` 在 Android 裝置上的測試只在 `shared-tests` job 編譯，執行需要模擬器，在本機跑。改到 `shared/` 時，建置兩個 App 的 `ios-unit-tests` 與 `android` job 也會執行。

`kotlin-format` job 在 Linux 執行 `ktlintCheck`，檢查整個版本庫的 Kotlin 排版，包含 `apps/android`。改到任何 `.kt`、`.kts`、根目錄的 `.editorconfig`、`shared/gradle/` 或 `.github/` (後端的部署流程 `backend-deploy.yml` 不算) 時執行。ktlint 的版本寫在 `gradle/libs.versions.toml`，規則寫在 `.editorconfig`；用 Gradle 執行，本機與 CI 才會是同一個版本。

JDK 的版本只寫在 `gradle/gradle-daemon-jvm.properties`，CI 與 Xcode 的建置步驟都讀這個檔。

## 排錯

| 現象 | 處理 |
| --- | --- |
| Xcode 顯示「找不到 JDK 25」 | 安裝 JDK 25，以 `/usr/libexec/java_home -v 25` 確認找得到 |
| Gradle 顯示 `SDK location not found` | 建立 `shared/local.properties` |
| `checkSwiftInterface` 顯示介面和摘要不同 | 確認改動是預期的，再執行 `updateSwiftInterface` 並提交摘要 |
| CI 的 Gradle 下載顯示 `Received status code 429` | Maven Central 限流，常發生在沒有快取的分支；整個 workflow 結束後重跑失敗的 job |
| 建置失敗並顯示「Kotlin 已經修正 KT-90382」 | 刪除 `build-logic` 的 `FixSwiftRuntimeHeader.kt` 與測試、`bridge/build.gradle.kts` 的使用處，以及 `embed-kotlin-shared.sh` 裡 `KotlinBase.h` 的檢查 |
| Xcode 顯示「發佈的 App 含有只給 Debug 使用的 …」 | 把訊息指出的入口移回 `bridge/src/iosDebugMain/`；已經在那裡時，查 `bridge/build.gradle.kts` 為什麼在 `buyledger.debugBridge` 是 `false` 時仍編譯它 |
| Xcode 顯示「… 找不到 makeSharedEnvironment」 | 產物的位置或格式改變，更新 `embed-kotlin-shared.sh` 檢查只給 Debug 使用的入口時讀取的路徑 |
| Xcode 顯示「KotlinBase.h 沒有 KT-90382 的修正」 | Kotlin 外掛改了任務名稱或輸出位置，以 `./gradlew :bridge:tasks --all` 對照，更新 `bridge/build.gradle.kts` 的 `swiftPackageTask` |
| `checkModuleLayers` 顯示依賴方向的錯誤 | 把共用的型別移到較低層的模組 |
| `checkModuleLayers` 顯示「不可依賴…，只有…可以」 | Koin 只能由 `:bridge`、SQLDelight 與它的 iOS 驅動只能由 `:data`、Tink 只能由 `:network` 依賴；把用到的程式移到負責的模組 |
| `checkModuleLayers` 顯示「直接寫入資料庫」 | 帳本的寫入包在 `LedgerWriter.write` 內，並把檔案登記到 `build-logic` 的 `LedgerWriteCallers` |
| `checkModuleLayers` 顯示 `:presentation`「不可使用」某個型別或「不可用萬用字元匯入」 | 逐一匯入介面與值型別；顯示用的內容以 `LedgerQuerySource` 訂閱，修改改用 `CampaignEdits`、`LookupEdits` 這類介面 |
| `checkModuleLayers` 顯示「不可 opt in @LedgerAssemblyApi」 | 帳本的物件與 `StoreRuntime` 由 `:bridge` 建立，改以參數接收 |
| `checkModuleLayers` 顯示「不可讀取系統的時鐘或時區」 | `:core-model` 與 `:domain` 的計算以參數接收 `Instant` 與 `LedgerCalendar` |
| `ktlintCheck` 失敗 | 執行 `./gradlew ktlintFormat`；訊息標示「cannot be auto-corrected」的，例如超過 120 字元的行，或函式與列舉項目的命名，要手動改寫 |
| `ktlintFormat` 每次執行的結果都不同 | 有一行超過 120 字元，自動換行在兩種寫法間來回；把其中一段抽成變數，讓它不必換行 |
| `checkKDoc` 顯示「缺少…」、「多了…」或「…沒有說明」 | 補上或刪除訊息指出的 KDoc、標籤或標籤後的說明，要寫哪些標籤見 `shared/CLAUDE.md` 的「KDoc」 |
| `checkKDoc` 顯示「無法檢查…」 | 檢查看不懂那一行的寫法：縮排有誤就修正縮排；是新的語法就在 `build-logic` 的 `KotlinDeclarations.kt` 加上讀法與測試 |
| 出現數百個 `could not open '…(libkotlin….a.o)'` 警告 | 可以忽略：Kotlin 標準函式庫預先編好的物件檔沒有 `dsymutil` 讀得到的除錯資訊，不影響執行，也不影響自己程式碼的除錯。只在 Debug 重新連結時出現，Release 沒有 |
