## Context

- KMP 遷移第 14 個 change，Phase 5 第一段。`14` 與 `15` 一起開發，在 iOS 3.0.0 送審之前合併進 `features/kmp-3.0.0` (依 `13` 修改後的 `kmp-migration-governance`)，依內容分成兩個 PR：`kmp/phase-5-shared` 包含對共用模組與 iOS App 的改動和 iOS 的 build 號，先合併並重出 430；`kmp/phase-5-android` 加入 Android App。feature branch 合併回 `main` 之後，Android 的後續工作從 `main` 切出，PR 目標是 `main`。
- 進場條件 (使用者決定，2026-12-28)：`13` 的 PR 已合併進 feature branch，而且使用者在存放正式資料的手機上確認過含它的第一個 build，對應 `kmp-migration-governance`「Each phase starts only after its entry gate is met」的 Phase 5。此時 iOS 的畫面都已是共用 Store，TCA 共存期結束，共用的平台介面不再隨 Phase 4 變動。
- 共用模組現況 (`02` 至 `13` 合併後)：
  - 模組：`:core-model`、`:domain`、`:capabilities` (平台能力介面與值型別，`10` 建立)、`:data`、`:migration` (只有 iOS target)、`:presentation`、`:bridge` (iOS 的 Swift Export 傘模組，同時是兩個平台的組裝根，有 iOS 與 Android target)；`:interop-probe` 只在 Debug。
  - 組裝根：`:bridge` commonMain 的 `sharedModules(configuration)` 回傳基礎、資料庫與畫面三個 Koin 模組；`capabilityModule()` 註冊建在平台能力之上的共用物件 (例如 `PreferencesRepository` 與 `AppEnvironmentEventBus`)，不在 `sharedModules` 裡，由每個平台自己加入。`startSharedKoin(configuration, platformModules)` 建立全域容器，`makeIsolatedKoin(configuration, platformModules)` 建立獨立容器。這些函式都是 `internal`，各平台經自己 source set 的入口呼叫；androidMain 的入口在本 change 實作 (見「組裝根改用 `:bridge` 的 `startSharedKoin`」)。
  - 設定：位置與時間由 `SharedConfiguration(databaseDirectory, photosDirectory, clockEpochMillis)` 傳入，`clockEpochMillis` 只在測試使用。
  - 資料庫：`:data` 有 `AndroidDriverFactory(context)`，以 `LedgerStorageLocation` 的絕對路徑開檔，設定 WAL、外鍵與 `synchronous = FULL`，`onCorruption` 不刪檔，讀取版本的連線也帶不做事的 `DatabaseErrorHandler`；這些只在 Android 執行，電腦上的測試用 JDBC (`05`)。連線由 `DatabaseHandle` 擁有：`openExisting` 不建檔，回報 `Opened`、`Missing`、`NewerSchema`、`Unreadable` 或 `AlreadyOpen`；`create` 與 `moveDirectory` 標註 `@LedgerLifecycleApi`，opt-in 後才可用；`moveDirectory` 關閉連線後把整個資料庫目錄改名，不開啟舊的資料庫，目標已存在或來源不在時不改名，所以可以重做；`quickCheck()` 檢查完整性。本 change 加上 `ContentLost`、`Unreadable` 的原因 (`UnreadableReason`) 與分得出「毀損」和「沒有檢查完」的 `checkIntegrity()`。
  - 帳本寫入：`LedgerWriter` 由 `:bridge` 的 `dataModule` 註冊，兩個平台共用同一個定義，帳本的寫入都經過它；平台只提供 `DriverFactory`。
  - 平台能力 (`:capabilities`)：`ExchangeRateProvider`、`CurrencyCatalogProvider`、`AISummaryGenerator`、`PreferenceStorage`、`BiometricAuthenticator`、`LedgerCalendarSource`、`AppEnvironmentEvents` (`10`)；`CalendarReminderScheduler`、`SystemSettingsOpener` (`11`)；`AppLaunchPreparer` 與共用的 `PhotoNormalizationSpec` (`12`)；`BackendAIService` (`03-ios-backend-credentials`) 與 `SecureCredentialStorage` (`13`；只保存自填的金鑰，後端發放的憑證只放記憶體)；`NameCollator` 在 `:core-model`。要等待的能力是 `suspend` 成員 (`10`)。
  - Store 的執行環境 (`:presentation`)：`StoreRuntime(mainDispatcher, computeDispatcher, isMainThread, faultReporter)` 整個 App 一份，`mainDispatcher` 一定要先排隊再執行；`StoreFaultReporter` 由平台實作，記錄錯誤的種類與不含使用者資料的 `detail`。兩個平台各有自己的建立函式：iOS 的在 iosMain，androidMain 的由本 change 加上。
  - 啟動與 App 鎖：`AppSessionStore` (套件 `presentation.session`) 整個行程一份，處理啟動階段、App 鎖與「畫面關閉後寫入失敗」的通知 (`12`)。平台實作的 `AppLaunchPreparer` 是建立它的參數，不是 Koin 綁定；結果帶平台中立的 `LegacyDataState`，Android 固定回報 `ABSENT`。
  - Store：同步處理意圖，輸出留在 Store 的佇列，由宿主以 `takeOutputs()` 取走 (沒有人取走時保留，各只回傳一次)，壽命等於導覽元素，以畫面為粒度 (`09`)。`close()` 取消 `Effect.Run` 並丟棄還沒取走的輸出；`Effect.Commit` 在 `StoreRuntime` 的範圍執行，不會被取消，關閉後才失敗時 `StoreRuntime.lateFailureCount` 加 1。目的地詞彙是 `:presentation` 的 `Destination` (`12`)，它不可序列化。
  - Store 的建立：19 個 Store 各由 `:bridge` commonMain 的 `internal fun Koin.build<Feature>Store(...)` 建立，不登記在 Koin。`<Feature>Store` 是給 Swift 的具體型別，只在 iosMain，Android 不使用；文件其他地方寫的 `OrderEditStore`、`AppSessionStore` 等名稱，指兩個平台共用的那個 Store。
  - `13` 已移除 SwiftData 的寫回，Android 不註冊任何寫回。
- LeoKit Android：`io.github.leoho0722:leokit:0.3.0` 已在 Maven Central，不需憑證 (2026-12-25 讀 Maven Central 的 `maven-metadata.xml` 確認)；AGP 9.4.1、Kotlin 2.4.20、compileSdk 37、minSdk 31、JVM 17；元件含 `LKAppBar`、`LKListRow`、`LKCard`、`LKAvatar`、`LKEmptyState`、`LKTabBar`、`LKButton`、`LKTheme` 等。`LKTheme` 把 48 個 Material 3 `ColorScheme` 角色與 15 個 `Typography` 角色對應到 LeoKit 的 tokens，交給內層的 `MaterialTheme` (已讀原始碼)。
- Android Auto Backup (Android Developers「Back up user data with Auto Backup」)：Android 12 以上用 `dataExtractionRules`，分 `cloud-backup`、`device-transfer` (以及 Android 16 QPR2 起的 `cross-platform-transfer`)；`cloud-backup` 可設 `disableIfNoEncryptionCapabilities`，只在裝置能端對端加密時做雲端備份；雲端備份超過 25 MB 時呼叫 `onQuotaExceeded()` 並停止上傳；自訂 `BackupAgent` 要設 `android:fullBackupOnly="true"` 才維持 Auto Backup。受限模式：Android 15 以下一律以受限模式啟動 App (只建立基底 `Application`)；Android 16 起沒有宣告 `PROPERTY_USE_RESTRICTED_BACKUP_MODE` 時，target 為 Android 15 以下才預設受限，target 為 Android 16 以上由系統與備份傳輸動態決定 (架構審查對照官方文件)。
- Android 的 SQLite：`SupportSQLiteOpenHelper.Callback.onCorruption` 的預設實作會刪除資料庫檔，SQLDelight 的 `AndroidSqliteDriver.Callback` 只覆寫 `onCreate` 與 `onUpgrade` (架構審查對照官方文件與 SQLDelight 原始碼)。`:data` 的 `AndroidDriverFactory` 已覆寫這個處理。系統 SQLite 的版本：API 31 至 33 為 3.32，API 34 為 3.39 或 3.42，API 35 為 3.44 (架構審查對照官方文件)；`05` 已把 SQL 語法上限定在 3.32，並以 SQLDelight 的 dialect 在建置時擋住較新的語法。
- 雲端備份只保留最新一份，新備份完成後取代前一份 (Android Developers「Back up user data with Auto Backup」)。AOSP 的 `BackupTransport.cancelFullBackup` 寫明傳輸層應捨棄部分資料並盡可能回到上一份；Google Play 服務的傳輸在中止時的實際行為未查證，也不實測 (使用者決定 (2027-01-01))。
- Navigation 3 (Android Developers「Navigation 3」，2026-12-22 以 Context7 查證)：返回堆疊是 App 持有的狀態；`androidx.lifecycle:lifecycle-viewmodel-navigation3` 的 `rememberViewModelStoreNavEntryDecorator()` 搭配 `rememberSaveableStateHolderNavEntryDecorator()`，讓 ViewModel 隨 `NavEntry` 的 key 建立、在 entry 被移出返回堆疊時清除。返回堆疊也可以存在 ViewModel，這時 key 要可序列化，由 App 自己保存與還原。
- `ProcessLifecycleOwner` (Android Developers，2026-12-25 查證)：把全部 Activity 合成一個生命週期，`ON_PAUSE` 與 `ON_STOP` 延遲送出，設定變更造成的 Activity 重建不會送出事件。

## Goals / Non-Goals

**Goals:**

- Android App 可以建置、安裝、啟動，經共用模組讀寫自己的共用資料庫，資料庫毀損時不被自動刪除。
- Store 到 Compose 的持有方式、Navigation 3 的用法、平台綁定的放法、備份規則與 CI、發佈管道定案，`15` 照抄。
- 每個平台能力都有 Android 綁定 (真的或回報不可用)：`:app` 少交一個就不能編譯，`:bridge` 漏註冊時 JVM 測試失敗。
- 共用資料層在 Android 的系統 SQLite 上驗證過；雲端備份與裝置直傳在模擬器上以官方流程驗證過。
- 遺失照片的語意從資料層到兩個平台的畫面一次定案。
- 畫面離開時還沒取走的輸出、進行中的寫入與關閉後才失敗的寫入，各有固定的處理方式，`15` 照用。

**Non-Goals:**

- 不做訂單、開團、主檔、統計、匯率、AI 摘要與設定畫面 (屬 `15`)；回報不可用的綁定由 `15` 逐一換成真的。
- 不從 iOS 匯入資料、不做 App 內備份或雲端同步 (3.0.0 之後)。
- 不設定 `cross-platform-transfer` (Android 16 QPR2 起支援與 iOS 之間的 App 資料轉移，需要 iOS 端的對應設定；與 3.0.0 之後的 App 內備份一起評估)。
- 不申請 Large Backups API (計畫的決定：適用對象是極大量使用者或大量備份的 App)。
- 不做 Android 平板與折疊機的專屬版面 (`15` 依 Compose 的視窗大小類別處理)。
- 不保存表單草稿 (訂單編輯的保存屬 `15`，使用者決定)。

## Decisions

### applicationId

- `applicationId` 與 `namespace` 用 `com.leoho.buyledger` (對應 iOS 的 `com.leoho.BuyLedger`，Android 慣例小寫)。上傳 Play 後不能更改。
- 決策來源：主對話提議，使用者確認 (2026-12-22)。

### LeoKit 的取得方式 (使用者決定)

| 方式 | BuyLedger 需要的設定 | 代價 |
| --- | --- | --- |
| Maven Central (採用) | 只加 `mavenCentral()`，不需憑證 | LeoKit 端要維護 Central Portal 帳號、`io.github.leoho0722` 命名空間與簽章 |
| GitHub Packages | 即使套件公開也要 token 才能安裝：開發機在 `~/.gradle/gradle.properties` 放 classic PAT (`read:packages`)；CI 加一個 repo secret | 違反 `ci-guardrails`「Continuous integration requires no repository secrets」，要先修改該需求；token 需要輪替 |
| git submodule + `includeBuild` | CI checkout 時帶 submodule (公開 repo，不需憑證)，以 submodule 的 commit 釘版本 | LeoKit 的 AGP 與 Kotlin 版本要和 BuyLedger 相容，組合建置時版本衝突的風險最高 |
| JitPack | 加 JitPack repository | 由第三方服務從 tag 建置，LeoKit 的建置環境 (AGP 9.4.1、JDK 17) 要被 JitPack 支援 |

- 使用者決定 (2026-12-22)：經 Maven Central 取得。理由同主對話的建議：iOS 端是「公開 repo、釘 tag、不需憑證」(`09`)，Android 用同樣的性質，CI 規則不用改。
- 開工時採用 0.3.0 或之後的穩定版。LeoKit 的發佈在 LeoKit repo 進行，不屬於本 change；本 change 的開工閘門確認座標能在沒有任何憑證的環境從 Maven Central 解析。
- BuyLedger 端只用 `mavenCentral()`，不加 GitHub Packages repository；版本釘在 `apps/android/gradle/app.versions.toml`，升版另開 PR。
- 決策來源：選項與建議由主對話整理，選定由使用者決定。

### 組裝根改用 `:bridge` 的 `startSharedKoin`

- 組裝根在 `:bridge`，兩個平台共用 (`02`)。本 change 在 androidMain 實作兩個公開入口，都收 `Context`、`SharedConfiguration` 與 `AndroidPlatformBindings`，公開介面不出現 Koin 的型別：
  - `startSharedKoin(context, configuration, bindings)`：App 啟動時建立全域容器。
  - `makeSharedEnvironment(context, configuration, bindings)`：以 `makeIsolatedKoin` 建立隔離環境，instrumented 測試各用自己的資料庫目錄與固定時間，以 `copy` 換掉 bindings 裡的平台能力。
  - 兩者使用同一份模組清單：`sharedModules(configuration)`、`capabilityModule()`，加上 `:bridge` 的 `androidPlatformModule(context, bindings)`。
  - 測試要取出或取代 `:bridge` 自己建立的物件時，用標示 `@SharedTestingApi` 的函式；`:app` 的正式程式由掃描測試確認沒有使用。
  - commonMain 的組合函式維持 `internal`，參數的 Koin 型別不進 Swift 介面；iOS 的組裝方式不變。
- `:app` 經 `AndroidSharedEnvironment` 取用共用物件，不直接碰 Koin 容器：全域的以 `appSharedEnvironment()` 取得，測試的由 `makeSharedEnvironment` 回傳。它提供：
  - `make<Feature>Store(...)`：19 個，參數和 `Koin.build<Feature>Store(...)` 相同 (例外是 `makeSettingsStore` 只收 `appVersion`，舊版資料固定是 `ABSENT`)，直接回傳 `Store<S, I, O>`，不經 iosMain 的 `<Feature>Store` (它只為了不讓泛型進 Swift 介面)。
  - `databaseHandle()`：給啟動準備使用。
  - `waitForCommits()` 與 `close()`：`close()` 先等寫入結束，再取消共用範圍並關閉資料庫連線。兩個平台都呼叫 commonMain 的 `closeSharedObjects()`，呼叫端被取消時也會做完。
- `:bridge` 的 androidMain 以 `api(...)` 依賴 `:core-model`、`:capabilities`、`:data` 與 `:presentation`，`:app` 才看得到這些型別；commonMain 與 iosMain 維持 `implementation`，Swift 介面不變。
- `BuyLedgerApplication.onCreate` 呼叫 `startSharedKoin`，平台功能由 `makePlatformBindings(context, activityBridge, directories, timeZone)` 組成。`:app` 不依賴 Koin。Android 不註冊匯入器 (`:migration` 只有 iOS target)。
- **儲存位置**：資料庫目錄是 `filesDir/BuyLedger-shared/`，照片目錄是其中的 `OrderPhotos/`，和 iOS 的目錄結構相同。
  - `moveLedgerAside` 把整個資料庫目錄改名，照片要在裡面才會一起移開；資料庫目錄用 `databases/` 時，其他函式庫放在那裡的資料庫也會被移走。
  - 路徑集中在 `:app` 的一個型別，`SharedConfiguration`、備份 agent 與移開的流程都從它取得。App 自己的其他檔案由 `AppDirectories` 決定位置，每個檔案一個屬性並註明會不會備份。
- `Application.onCreate` 只啟動 Koin，不建立 `AppSessionStore`、不開啟資料庫、不觸發照片清理；資料庫在 `AppLaunchPreparer` 執行時才開啟 (見「資料庫毀損不自動刪除」)。這也是受限備份模式下 App 程式碼不碰資料庫的保證 (見「備份：受限模式、加密與毀損時中止」)。
- 未採用：
  - 在 `:presentation` 另建一份共用模組清單 (參照不到 `:bridge` 的模組，等於第二套入口，而且表現層不該當資料層的組裝根)。
  - `:app` 直接呼叫 `:presentation` 的 `make<Feature>Store` 並自己取依賴 (每個 Store 的依賴會在 `:app` 重寫一份，`StoreBindingsTest` 也檢查不到)。
  - `:app` 以 Koin 模組交出平台綁定 (少一個能力時照樣能編譯，`:app` 也能覆寫容器裡的任何型別)。
- 決策來源：依架構審查建議，由主對話代選；入口的形狀在 `02` 定案；Android 不註冊匯入器是計畫的決定；`AndroidSharedEnvironment` 的內容與儲存位置由對齊本文件的子代理選定 (2026-12-25)；以 `AndroidPlatformBindings` 交出平台功能與共用的 `closeSharedObjects()` 依架構審查建議，主對話採用 (2026-12-25)。

### 平台綁定：每個能力先綁一個實作，不能提供的回報不可用

- 使用者決定 (2026-12-22)：本 change 為共用模組需要的每個平台介面綁一個實作，能做的直接做，其餘回報不可用，`15` 逐一換成真的。`AndroidPlatformBindings` 因此從本 change 起就收齊每個能力。
- 綁定寫在 `:app` 的 `platform/` (與 iOS 的綁定寫在 App 端一致)，共用模組的 androidMain 不依賴 Android 框架的 UI 與系統服務；暫時的實作集中在 `platform/unavailable/`，`15` 收尾時這個 package 必須是空的。

| 能力 | 本 change 的 Android 綁定 | `15` |
| --- | --- | --- |
| `NameCollator` | `IcuNameCollator` (真) | 不變 |
| `StoreFaultReporter` | 以 `Log` 記錄錯誤的種類與 `detail`，不等待、不寫入使用者資料 (真) | 不變 |
| `LedgerCalendarSource` | 裝置的時區 (`DeviceTimeZone`，和畫面共用) 與一週第一天 (依裝置的系統語言，不受個別 App 語言影響) (真) | 不變 |
| `PreferenceStorage` | 記憶體內的鍵值 (不保存，讀到共用的預設值) | DataStore 預載 |
| `AppEnvironmentEvents` | 時區改變時回報一次環境變化 | 加上回到前景、跨日與校時 |
| `BiometricAuthenticator` | `isAvailable()` 為 false，種類是 `UNAVAILABLE` | `BiometricPrompt` |
| `ExchangeRateProvider`、`CurrencyCatalogProvider` | 回報不可用 (畫面顯示既有的空狀態) | `:network` |
| `AISummaryGenerator` | `isAvailable()` 為 false (入口隱藏) | LKAIKit |
| `BackendAIService` (發放的憑證與模型選單) | 回報不可用的失敗 | `:network` |
| `SecureCredentialStorage` (自填的金鑰) | 讀取回傳沒有，存與刪回報不可用的失敗 | Block Store |
| `CalendarReminderScheduler` | 權限固定是 `RESTRICTED`，建立回報 `Failed`，移除回報失敗 (本 change 沒有開團畫面) | `CalendarContract` |
| `SystemSettingsOpener` | 不做事 | 開啟 App 的系統設定 |

- 不在表內、但組裝需要的四項：
  - `DriverFactory` 由 `:bridge` 的 Android 入口註冊 (見「組裝根改用 `:bridge` 的 `startSharedKoin`」)，`:app` 不提供。
  - `StoreRuntime` 由 `:presentation` androidMain 的 `makeStoreRuntime(faultReporter)` 建立，`:bridge` 以 `createdAtStart` 註冊：`Dispatchers.Main` (不可用 `Main.immediate`)、`Dispatchers.Default`，以 `Looper.getMainLooper().isCurrentThread` 判斷主執行緒。
  - `LedgerWriter` 來自共用的 `dataModule`；Android 不需要為它註冊任何東西。`:app` 不直接寫帳本，畫面的寫入一律經 Store，也就都經過 `LedgerWriter`。
  - `AppLaunchPreparer` 由 `AndroidLaunchPreparer` 實作，當作建立 `AppSessionStore` 的參數傳入 (它需要容器建立之後才有的 `DatabaseHandle`)。
- **檢查綁定**：`AndroidPlatformBindings` 的每個能力都是沒有預設值的參數，少交一個就不能編譯；同一型別的兩個實例各有一個具名參數。`:bridge` 的 Android host 測試以正式的 `androidPlatformModule` 建立環境並把每個 Store 各建立一次，漏註冊時失敗並指出型別，這個測試在 CI 執行。另有一個 instrumented 測試以正式的 `makePlatformBindings` 建立環境，把 19 個 Store 各建立並關閉一次。
  - 不用 Koin 的 `verify()` 檢查平台能力：它只檢查建構子參數，平台能力大多由 `Koin.build<Feature>Store` 在執行時取出。
- **時區**：`DeviceTimeZone` 以 application context 登記 `ACTION_TIMEZONE_CHANGED`，值取自 `EXTRA_TIMEZONE`，提供給日曆來源與畫面。環境變化由同一個值的改變回報，所以共用 Store 收到事件時讀到的已是新的時區，畫面的日期與統計的分日、分月會一起改變；行程被快取時，由系統在離開快取狀態後補送。
- `Dispatchers.Main` 需要 `kotlinx-coroutines-android`，由使用它的 `:presentation` 在 androidMain 宣告；版本和其他 coroutines 函式庫相同。
- `IcuNameCollator`：依目前的 App 語言 (個別 App 語言優先，沒有時用系統語言) 取得 `android.icu.text.Collator` 並轉成 `RuleBasedCollator`，開啟數字排序 (`setNumericCollation(true)`)，強度 `TERTIARY` 並設定小寫在前：大小寫只在其他都相同時才決定先後，和 iOS 的 `localizedStandardCompare` 對英數名稱的順序相同 (`financial-formula-parity`「Two names that differ only in case」)。App 語言改變時換新的 collator。兩個不同的名稱在 collator 下仍相等時，以 `:core-model` 的 `compareCodePoints` 決定先後，讓排序結果固定。
  - 以 `customer-rows`、`campaign-summary` 與 `insights-stats` 三份對照檔出現的名稱，加上 `NaturalAsciiCollatorTest` 的名稱驗證；中文等非 ASCII 名稱依 ICU 的語系規則，與 iOS 不保證相同。
  - `android.icu` 在純 JVM 測試不可用，`IcuNameCollatorTest` 放 instrumented 測試；對照檔由 Gradle 從 `shared/fixtures/parity/` 放進測試的 assets，不在 `apps/android/` 另存一份。
- 決策來源：使用者決定先綁、`15` 再換 (2026-12-22)；綁定表與哪些能力本 change 直接做由主對話代選；`IcuNameCollator` 的語言與相等處理依架構審查建議，只差大小寫時小寫在前依 `04` 的對照規則；`StoreFaultReporter` 的綁定由對齊本文件的子代理選定；`StoreRuntime` 移到共用模組、以編譯檢查平台能力與時區只有一個來源依架構審查建議，做法由實作的子代理選定，主對話採用 (2026-12-25)。

### Store 的持有方式與 Navigation 3

- 導覽：本 change 就引入 Navigation 3 (使用者已選定)，讓返回堆疊、同類型的第二個畫面、帶參數的 Store 與分頁在 `15` 之前就驗到。每個分頁各自以 `rememberDecoratedNavEntries` 依序套用 `rememberSaveableStateHolderNavEntryDecorator()` 與 `rememberViewModelStoreNavEntryDecorator()` (`lifecycle-viewmodel-navigation3`)，再把目前分頁的 entry 交給 `NavDisplay`；每個 `NavEntry` 有自己的 `ViewModelStoreOwner`。
- **呈現項目 (sheet、對話框) 也是返回堆疊的 entry**，和一般畫面一樣持有 Store、保存參數並在移除時關閉。兩者都由 `:app` 的 `OverlaySceneStrategy` 顯示，sheet 用 `LKSheet`；關閉時依編號移除自己那一層，不移除最上層，因為關閉的動畫期間再按一次返回時會收到第二次通知。關閉後寫入失敗的通知以最上層是不是呈現項目判斷要不要等待。
- 目的地：`Destination` 不可序列化，返回堆疊的 key 是 `:app` 自己的可序列化型別，由 `:app` 的一個函式把 `Destination` 逐一對應成 key；`when` 不寫 `else`，新增目的地時編譯器會指出來。
- 持有：每個畫面以 `StoreViewModel` 持有一個 Kotlin Store；ViewModel 隨 `NavEntry` 建立、在 entry 被移出返回堆疊時清除，所以壽命等於導覽元素 (與 `09` 的 iOS 宿主一致)，並撐過旋轉、深淺色切換等設定變更。同類型的兩個 entry (例如兩筆不同訂單的詳情) 各有自己的 ViewModel，不共用。
- 建立：Route 收一個建立 Store 的函式 (正式組裝是 `AndroidSharedEnvironment` 的 `make<Feature>Store`)，由 `StoreViewModel` 的 factory 呼叫，參數從返回堆疊的 key 取得。Store 不登記在 Koin：容器以去掉泛型的類別辨識型別，各畫面的 Store 會互相覆蓋。
- **畫面離開時還沒取走的輸出**：`onCleared()` 依序呼叫 `takeOutputs()`、呼叫一次 `close()`，再把取走的輸出交給 `AppCoordinator`。`close()` 會丟棄還沒取走的輸出，所以先取；先關閉再處理，是為了不讓處理輸出時送出的意圖回到正在離開的 Store。這和 `12` 的 iOS 宿主順序相同。
  - 平常由畫面收到的輸出和這裡取走的輸出走同一個處理函式，不另寫一份。
  - Activity 已經結束時，導覽輸出只改變不再顯示的返回堆疊，沒有作用；和導覽無關的輸出仍要處理。
- **畫面離開時進行中的寫入**：`Effect.Commit` 在行程層級的 `StoreRuntime` 執行，`onCleared()` 不取消也不等待它。成功時帳本的變更通知讓其他畫面重新讀取；失敗時 `lateFailureCount` 加 1，由 `AppCoordinator` 顯示通知 (見「AppCoordinator 第一版：Navigation 3、`AppCompatActivity` 與啟動階段」)。
  - App 進入背景時不等待寫入，也不為它啟動 service：寫入是本機的短交易，行程在中途被終止時，交易不是全部完成就是沒有發生，已放好而沒有列參照的照片檔由 `cleanUpPhotos()` 清除。
  - `waitForCommits()` 只在關閉整個環境時使用：`AndroidSharedEnvironment.close()` 先等它，測試刪除暫存目錄之前呼叫 `close()`。
- 分頁：每個分頁一個返回堆疊，切換分頁時其他分頁的堆疊與它們的 ViewModel 保留 (與 iOS 切分頁不清空「更多」堆疊一致)；分頁與堆疊在設定變更時保留，行程終止後以目的地參數重建。
- Route 與 Screen 分開：`XxxRoute` 取得 `StoreViewModel`、收集狀態與輸出，輸出交給 Coordinator；`XxxScreen` 只吃狀態與送意圖的函式，Preview 與截圖測試只用 Screen。Route 的參數只有這個畫面用到的物件，不收整組 `AppDependencies`；由根畫面的 `BuyLedgerApp.kt` 取出再傳入。
- 收集：`collectAsStateWithLifecycle()` 收 `state`；`LaunchedEffect` 搭配 `repeatOnLifecycle(STARTED)` 收 `outputSequence`，每收到一個值就呼叫 `takeOutputs()`；意圖以 `store.send(intent)` 送出。輸出留在 Store 直到被取走，畫面在背景時送出的輸出在回到前景後依序各送達一次。
- **文字輸入**：輸入欄是 App 的 `BLTextField`、`BLNumberField` 與 `BLSearchField`，欄位自己保存文字、游標與組字，每一次改變都立刻以完整的文字送出意圖，離開畫面時不會少掉最後一次輸入。Store 的文字只有在別處改變，或 Store 調整過輸入時才取代欄位的內容：欄位記得自己送出過的值，晚一步送達的舊狀態不會蓋掉組字。以注音輸入法在模擬器確認組字、刪除與選字後才定案 (task 3.2)。
- 行程終止：Store 從資料庫重建，尚未送出的表單輸入不保存；唯一的例外是訂單編輯，由 `15` 把共用 Store 提供的草稿存進 `SavedStateHandle` 並還原 (使用者決定)。輸入中的金鑰只放在那一層 ViewModel 的記憶體 (`AIKeyInputModel`)，旋轉後還在，行程終止後就消失；不用 `rememberSaveable` 或 `SavedStateHandle`，避免金鑰進入保存的狀態。
- 驗證：androidTest 以測試專用的目的地與測試專用的 reducer (`Store` 的建構式是公開的；同一個 Store 類型、不同參數的兩個 entry，加上第二個分頁與一個可以控制何時完成的 `Effect.Commit`) 驗證上述規則，不為驗證先做 `15` 的畫面。
- 未採用：
  - 以 `rememberSaveable` 保存共用 Store 的草稿 (保不到 Store 裡的狀態)。
  - 進入背景時在主執行緒等 `waitForCommits()` (寫入的結果要回到主執行緒處理，等待會讓兩邊互相卡住)。
  - sheet 放在返回堆疊之外 (關閉時機與輸出沒有依據)。
  - 對話框用 Navigation 3 的 `DialogSceneStrategy` (關閉時只能移除最上層，分不出是哪一層提出的)。
  - 單一 `NavDisplay` 加 `entryDecorators` (切換分頁時，其他分頁的 entry 會被當成移除而清掉 Store)。
  - 輸入欄用 `LKTextField` 顯示 Store 的文字，送出意圖後立刻讀回 `store.state.value` (取得焦點時不能決定游標的位置；欄位外的更新比組字晚送達時，注音會被舊的文字蓋掉)。
  - 文字欄位用 `TextFieldState` 加 `snapshotFlow` (送給 Store 晚一次派送，立刻離開可能掉字；Store 主動改的文字不會反映到欄位；`LKTextField` 0.3.0 不接受 `TextFieldState`)。
- 決策來源：依架構審查建議；Navigation 3 與只保存訂單編輯草稿是使用者的決定 (2026-12-22)；在 Compose 以 `collectAsStateWithLifecycle` 收狀態是計畫的決定；decorator 依官方文件 (Context7，2026-12-22)；持有規則由主對話代選；`onCleared()` 的順序沿用 `12`；進入背景時不等待寫入由對齊本文件的子代理選定 (2026-12-25)；呈現項目依編號關閉依程式碼審查建議，做法由實作的子代理選定，主對話採用 (2026-12-25)。

### AppCoordinator 第一版：Navigation 3、`AppCompatActivity` 與啟動階段

- `MainActivity` 繼承 `AppCompatActivity` (個別 App 語言的 API 要求，官方文件「Per-app language preferences」)，單一 Activity、edge-to-edge。
- **啟動的 Store**：`AppSessionStore` 整個行程一份，由 `BuyLedgerApplication` 的延遲屬性持有，第一個 `MainActivity` 建立時才建立 (建立時就會開始啟動準備，也就會開啟資料庫，所以不能放在 `Application.onCreate`)。Activity 重建時沿用同一個 Store，不重新準備。
  - 前景狀態由 `ProcessLifecycleOwner` 彙整成 `SessionScenePhase` 的 `ACTIVE`、`INACTIVE`、`BACKGROUND`，建立 Store 後先送一次目前的值，之後改變時以 `ScenePhaseChanged` 送出；旋轉造成的 Activity 重建不會被當成進入背景。
- **畫面依 `AppSessionState.phase` 決定**：
  - `Preparing`：`isUpdatingData` 為 false 時不顯示任何內容，為 true 時顯示準備中。
  - `NeedsResolution`：資料庫失敗畫面 (見「資料庫毀損不自動刪除」)。
  - `RelaunchRequired`：Android 的啟動準備不會回報這個階段，對應到「請重新開啟 App」的文字。
  - `DataAvailable`：一般介面。Android 的啟動準備回報這個結果之後就返回，不會再離開這個階段。
  - `showsLockScreen` 為 true 時以鎖定畫面蓋住主內容；鎖定和啟動階段互相獨立。本 change 的生物辨識綁定回報無，鎖定畫面由 `15` 加上。
- **關閉後寫入失敗的通知**由 `AppCoordinator` 顯示，不由離開的畫面處理：`showsLateFailureNotice` 為 true 而且沒有其他 sheet 或對話框時，根畫面顯示一個對話框，文字和 iOS 相同，等 1 秒才顯示 (合併接連的失敗，也等收起的動畫播完)，多次失敗合併成一次，不寫名稱與金額；關閉時送出 `LateFailureNoticeDismissed(shownCount)`，`shownCount` 是顯示當時的 `lateFailureCount`，顯示期間又發生的失敗會再告知一次。
- 名稱與職責和 iOS 相同 (`12`「Presentation 沿用 ios-dev-kit 的 Coordinator，ViewModel 換成 Kotlin Store」，使用者決定 (2026-12-22))：`AppCoordinator` 是 `ui/navigation/` 的 Kotlin 類別，負責目前分頁與各分頁的 `<Feature>Coordinator`，依啟動階段選擇要顯示的畫面；分頁的 Coordinator 持有 Navigation 3 的返回堆疊。Composable 只顯示狀態，不直接改返回堆疊。
  - `AppCoordinator` 由 Activity 範圍的 ViewModel 持有，返回堆疊的 key 存進它的 `SavedStateHandle`。`StoreViewModel` 在 `onCleared()` 要把輸出交給 Coordinator，由 Composable 持有時，旋轉之後拿到的會是上一個 Activity 的物件。
- 一般介面在本 change 只有客戶清單一個分頁 (`09` 的 `CustomersStore`，`LKListRow`、`LKAvatar`、`LKEmptyState`；Android 從空資料開始，先看到 LeoKit 的空狀態)；`CustomersStore` 選定客戶的輸出在本 change 沒有訂單分頁可接，`AppCoordinator` 忽略並只記錄目的地的型別名稱 (`15` 接上)，所以點選客戶還沒有反應。
- 字串：`res/values/` 放正體中文 (與 iOS 的來源語言相同)，`res/values-en/` 放英文；Android Lint 的 `MissingTranslation` 設為錯誤。主題：`LKTheme` 跟著系統深淺色。
- 決策來源：基底類別依架構審查建議；啟動階段的順序由主對話代選；通知的文字與合併方式沿用 `11`、`12`；`AppSessionStore` 與 `AppCoordinator` 的持有位置由對齊本文件的子代理選定 (2026-12-25)；第一次開啟的說明原本在這裡，已移除 (使用者決定，2026-12-27)。

### 資料庫毀損不自動刪除

- 問題：Android 的 SQLite 遇到毀損時預設刪除資料庫檔並建空庫，App 會顯示空帳本而沒有失敗畫面。即使不刪檔，照常備份也會讓毀損檔取代雲端唯一的一份好備份。這與 iOS「隔離是移動不是刪除、需使用者確認」相反。
- **驅動**：`AndroidDriverFactory` 的 `onCorruption` 已不刪檔，讀取版本的連線也帶不做事的 `DatabaseErrorHandler`，失敗由 `DatabaseHandle` 轉成 `OpenDatabaseResult`。這段程式在電腦上只能編譯，本 change 在裝置上以毀損的檔案確認。
- **啟動判斷**：`:app` 的 `AndroidLaunchPreparer` 實作 `AppLaunchPreparer`。`currentReadiness()` 在開始之前是 `Preparing(isUpdatingData = false)`；`prepare` 依序：
  1. 有移開的紀錄時：目標目錄與原位的資料庫檔都在，代表已經做完，刪除紀錄後照一般方式開啟 (刪不掉時寫 log，下次啟動的判斷相同)；否則以紀錄的目標接著做完 (見下面的移開流程)。
  2. `openExisting`：`Missing` 是第一次啟動，或建立帳本的途中中斷，以 `create` 建立；其他沒有開啟的結果回報 `NeedsResolution`。
     - Android 的 `DriverFactory.open` 在建立正式的連線之前，先以唯讀而且不處理語言的連線 (`OPEN_READONLY`、`NO_LOCALIZED_COLLATORS`) 執行 `quick_check`，毀損時回報 `Unreadable(DAMAGED)`：可寫的連線關閉時會把 WAL 併入主檔；語言和檔案記錄的不同時，系統會在開啟可寫的連線時改寫 `android_metadata`，毀損的檔案也會改變。讀取 schema 版本使用同一種連線，較新版本的檔案同樣不會改變。只有 `-journal` 還有內容 (第一次建立時在寫入檔頭的途中中斷) 時改用可寫的連線，讓 SQLite 復原；這時還沒有使用 WAL。
  3. `Opened` 時執行 `checkIntegrity()`，沒有通過或沒有檢查完時回報 `NeedsResolution`；通過後呼叫一次 `cleanUpPhotos()` (開啟時不會自動清理，Android 沒有匯入，不必看完成標記)。
  4. 回報 `DataAvailable(LegacyDataState.ABSENT)` 後返回。
  - 回報 `NeedsResolution` 時不建立也不修改任何檔案；`explanation` 帶原因，以及是否有還沒做完的移開，由失敗畫面解讀；`offersMigrationStatus` 是 false。
- **原因分成毀損與這次開不起來**：磁碟空間不足、讀寫錯誤、檔案被鎖住時檔案可能是好的，建議解除安裝會讓使用者失去完好的帳本。
  - 毀損：SQLite 回報 `SQLITE_CORRUPT` 或 `SQLITE_NOTADB`、`quick_check` 的結果不是 ok，或 `ContentLost`。
  - 這次開不起來：其他例外，包含檢查沒有執行完。
  - 分類由各平台的 `DriverFactory.indicatesDamage` 判斷，`commonMain` 只有 `UnreadableReason` 與 `IntegrityCheckResult`。iOS 也用 `checkIntegrity()`，只有通過才算完整，結果和原本相同。
  - `ContentLost`：檔案裡沒有 schema (版本 0) 但照片還在；或檔案不存在、是 0 位元組，而照片還在或 `-wal` 有內容。schema 與版本在同一個交易寫入，照片在那之後才會有，所以建立途中中斷不會變成這樣。0 位元組的檔案不開啟：SQLite 會把它當成正常的空資料庫，並刪除 `-wal`。iOS 的匯入仍把它當成沒有帳本，毀損的共用資料庫才能重新匯入。
- **失敗畫面的選項依原因決定**，不會改變帳本的在前：
  - 這次開不起來：說明沒有發現檔案毀損，請使用者確認儲存空間，再重試或重新開啟 App；依序提供「重試」與「移開並以空白帳本開始」，不建議解除安裝。一直打不開時仍可以移開。
  - 毀損：說明資料庫毀損或遺失內容、原本的檔案都保留，只提供移開。不提系統備份：App 不知道那一份備份的內容，建議解除安裝可能讓使用者連原本的檔案都失去 (使用者決定 App 不說明系統備份，2026-12-27)。
  - 版本較新：請使用者安裝較新的版本，只提供移開，不建議解除安裝。
  - 建立不出帳本：只提供重試，沒有帳本可以移開。
  - 移開的 `needsConfirmation` 與 `needsUnlock` 都是 true (App 鎖定時要先解鎖才能執行)，確認文字寫明檔案與照片會改名保留、不會刪除，接著可以用空白帳本開始，和 iOS 的文字相同；重試兩者都是 false。
  - 處置沒有做完，或重試後原因相同時，再回報一次 `NeedsResolution`，`hasFailedResolution` 為 true；畫面在標題下方顯示失敗文字，並以窗格的標題通知 TalkBack。重試後原因不同時改為說明新的原因。
- **移開的流程**：使用者選移開時資料庫已經打不開，所以整個流程不開啟、也不讀取舊的資料庫。
  1. 決定目標 `files/LedgerMovedAside/<時間>/`，把目標與目前的原因寫進 `noBackupFilesDir` 的紀錄檔 (原子寫入)；寫不進去時不移開。
  2. 呼叫 `:data` 的 `moveLedgerAside(handle, location, targetDirectory)`：關閉連線，把 `files/BuyLedger-shared/` 整個改名為目標 (上層的 `LedgerMovedAside/` 不存在時一併建立)，在原位建立並開啟空的資料庫。資料庫檔、`-wal`、`-shm` 與照片都在這個目錄裡，一起移開，不刪除任何檔案。
  3. 回傳 `MOVED` 之後才刪除紀錄檔，檢查新的資料庫後回報 `DataAvailable`。`DIRECTORY_NOT_MOVED` 與 `DATABASE_NOT_CREATED` 都保留紀錄檔：前者再說明一次紀錄裡的原因；後者代表舊的帳本已經移開 (包含改名成功但沒有同步到儲存裝置)，失敗畫面只提供重試，不再提供移開。
  - 移開還沒開始而使用者改選重試時，先刪除紀錄再開啟原本的帳本；刪不掉時不開啟，否則下次啟動會移走正在使用的帳本。刪除後同步上層目錄，同步失敗也算沒有刪除：斷電後紀錄可能再出現。
  - 每一步都可以重做：中斷後下次啟動看到紀錄檔，以同一個目標再呼叫一次；目標已存在時不再改名，不會把新的空資料庫移走。
  - `moveLedgerAside` 放在 `:data` 的 commonMain，由 `:migration` 的 `LedgerReset` 與 `AndroidLaunchPreparer` 共用，標註 `@LedgerLifecycleApi`；`LedgerReset` 帶走遷移狀態的部分留在 iOS。照片不在資料庫目錄裡，或目標是資料庫目錄本身或它的內容時，它拒絕執行，不更動檔案。`:app` 只在 `AndroidLaunchPreparer` 一個檔案 opt in：`checkModuleLayers` 只掃描 `shared/`，所以由 `:app` 的 JVM 測試 (`guards/` 的 `SourceRulesTest`) 掃描原始碼，其他檔案出現 `LedgerLifecycleApi` 時失敗。
- **移開的帳本留在裝置上**：`LedgerMovedAside/` 的檔案不刪除，3.0.0 不提供匯出，畫面也不承諾可以取回 (使用者決定，2026-12-27)。之後要提供取回的功能時另外提案。
- **毀損時不交出資料庫**：備份 agent 在交出檔案前檢查資料庫，毀損時中止那次備份 (見「備份：受限模式、加密與毀損時中止」)，避免毀損的檔案取代上一份好的備份。Google Play 服務的傳輸收到中止後是否保留上一份沒有驗證，接受這個風險 (見「Risks / Trade-offs」)。
- 決策來源：不刪檔依架構審查建議；中止備份與選項的順序由主對話代選；移開的目錄比照 `08` 與 `persistence-failure-recovery` 的「移開不刪除」；移開流程的步驟與共用函式的位置由對齊本文件的子代理選定 (2026-12-25)，開工前在 task 1.3 確認。原因的分類、選項的順序與取消移開由修正審查發現的子代理選定 (2026-12-25)。打不開但沒有毀損時先提供重試，由主對話依審查建議決定 (2026-12-25)。

### 需要 Activity 的能力經 `ActivityBridge`

- 問題：綁定是整個行程一份的物件，由共用 Store 的副作用呼叫；生物辨識、執行期權限與檔案挑選器卻要目前的 Activity，而旋轉會重建 Activity。
- 做法：平台綁定以 `ActivityBridge.request(ActivityRequest)` 提出要求。`MainActivity` 在 `onCreate` 登記、在 `onDestroy` 解除；旋轉時等待中的要求接到新的 Activity，不重新要求，結果只接受第一次。Activity 真正結束、系統從頭開啟畫面，或提出要求時沒有 Activity，都回報取消。等待期間行程終止時，提出要求的工作也已經不在；系統留著的結果在下一次提出同一種要求時丟棄，不會當成新的結果。
- 驗證：androidTest 以測試用的驗證能力經共用的 `SettingsStore` 走完整流程。
- 未採用：能力自己保存 Activity (旋轉後會用到已經銷毀的 Activity)；以 `SharedFlow` 通知 Activity (重建期間的結果沒有歸屬)。
- 決策來源：實作的子代理選定，主對話採用 (2026-12-25)。

### 幣別清單由 `AppSessionStore` 要求更新

- 啟動階段變成 `DataAvailable` 時要求一次 (第一個狀態就可以使用時，在 Store 開始時要求)，期限 7 天；失敗時保留快取，主內容不受影響。平台不另外觸發，iOS 的 `AppSession` 不再要求。
- 未採用：由需要幣別的畫面各自要求 (同一次啟動可能要求多次，離線時每個畫面都會再試)。
- 決策來源：`12` 交接的項目；做法由實作的子代理選定，主對話採用 (2026-12-25)。

### 遺失照片的完整切片

- 問題：Android 只從雲端還原時，照片的資料列都在而檔案都不在。
  - 編輯表單仍能開啟：`OrderEdits.fetchCurrentOrder` 只回傳照片的雜湊與大小，不檢查檔案。iOS 的平台載入程式 (`OrderPhotoLoader`) 讀不到檔案或雜湊不符時，縮圖與照片檢視顯示佔位圖示，照片仍可刪除。
  - 改到照片的存檔與合併會整筆失敗：`PhotoFiles.write` 要求沿用的照片 (`PhotoInput.Stored`) 檔案都在，所以有一張遺失時，使用者連加一張新照片都存不了。
  - `OrderRepository.fetchOrderPhotos` 有一張不在就整組失敗。
- `:data`：本 change 以 MODIFIED 修改 `05` 的「Reading a photo whose file is missing fails without partial results」(標題不變)。
  - 讀取一筆訂單的照片 (`fetchOrderPhotos`) 時列出每一列，檔案在的回傳路徑，檔案不在或大小不符的標記遺失，不省略任何一列；要取得檔案內容的呼叫者用 `fetchPhotoFiles`，有一張不在就整組失敗。
  - 寫入沿用照片 (`PhotoInput.Stored`) 時，只要資料庫還有列引用這個雜湊，就沿用該列的雜湊與大小，不要求檔案存在；沒有列引用而檔案不在時，仍然整筆失敗。
  - 清理規則不變，只刪沒有列引用的檔案。
  - 前提是 `13` 已移除寫回：寫回 SwiftData 要讀到照片檔，遺失時寫不回去。
- `:presentation`：不加遺失標記。檔案在不在由各平台的照片載入程式在顯示時判斷；放進 Store 的狀態要在讀取訂單時檢查每個檔案，檔案之後改變時狀態也不會更新。
- iOS：訂單編輯與合併的照片選擇維持目前的佔位圖示；照片檢視的那一頁加上說明文字 (檔案不在這台裝置或已經毀損)。訂單詳情沒有照片，不改。
- Android 的照片畫面在 `15`，沿用同一份需求。
- 決策來源：依架構審查建議，由主對話代選放在本 change；不加遺失標記與沿用照片的條件由對齊本文件的子代理依 `12` 之後的程式選定 (2026-12-25)。

### 備份：受限模式、加密與毀損時中止

- 系統的自動備份保留，App 的畫面不說明它，也不顯示備份的狀態 (使用者決定，2026-12-27)。
- `res/xml/data_extraction_rules.xml`：`<cloud-backup disableIfNoEncryptionCapabilities="true">` 排除 `file` 網域的 `BuyLedger-shared/OrderPhotos/` 與 `LedgerMovedAside/`，其餘照常 (資料庫、DataStore)；不寫 `device-transfer` 區段 (缺少區段時包含全部內容，`no_backup` 與快取目錄除外)，檔內以註解說明。minSdk 36，不需要 `fullBackupContent`。
  - `LedgerMovedAside/` 內有照片與毀損的資料庫，留在雲端備份範圍會讓總量超過 25 MB，之後整份備份都停止。
  - 沒有螢幕鎖的裝置沒有雲端備份 (使用者決定)。
- 受限模式：在 manifest 明確宣告 `PROPERTY_USE_RESTRICTED_BACKUP_MODE` 為 true (寫法依官方文件)。Android 16 起 target 為 16 以上而沒有宣告時由系統動態決定，非受限模式會建立 `BuyLedgerApplication`，行程可能持有 WAL 連線；明確宣告後各版本都只建立基底 `Application`。`apps/android/CLAUDE.md` 加硬規則「`Application.onCreate` 不得開啟資料庫或觸發照片清理」。使用者在備份或還原期間仍可能開啟 App，這時 `MainActivity` 會在使用基底 `Application` 的行程建立，所以沒有 `BuyLedgerApplication` 時立刻結束自己。它不終止行程：那會中斷備份，或留下只還原一部分的檔案；系統在工作結束後會自己終止這個行程。
- `LedgerBackupAgent` (`android:backupAgent`，`android:fullBackupOnly="true"`)，不依賴 Koin 與 `BuyLedgerApplication`。系統每次備份呼叫 `onFullBackup` 兩次：第一次只計算大小，第二次才交出檔案 (AOSP `FullBackupEngine`)。依序：
  1. 資料庫檔不存在時，照片目錄有檔案或 `-wal` 有內容就和毀損相同，中止這次備份；都沒有時直接交出檔案。
  2. 在第一次呼叫，以 Android 的 SQLite API 加上不做事的 `DatabaseErrorHandler` **唯讀**開檔執行 `PRAGMA quick_check` (可寫的連線關閉時會併入 WAL，會改到毀損的檔案)；通過後第二次不再檢查。檔案是 0 位元組 (開啟前就先檢查)、遇到毀損例外、結果不是 ok，或 schema 版本是 0 時，拋出例外，不呼叫 `super.onFullBackup()`，不交出任何檔案，也不修改資料庫檔。丟出例外本身不會中止整個備份：第一次丟出後算出的大小是 0，由傳輸端拒絕大小為 0 的備份才算中止 (`BackupTransport.checkFullBackupSize` 的文件要求拒絕，本機傳輸確實拒絕)；第一次之後仍被呼叫第二次時再丟一次。Google Play 服務的傳輸是否拒絕沒有實測；不論是否拒絕，agent 都不會交出毀損的檔案；沒有拒絕時，空的備份可能取代上一份。
  3. `PRAGMA wal_checkpoint(TRUNCATE)`；失敗但不是毀損 (例如檔案鎖定) 時只寫 log，照常備份 (WAL 與資料庫檔一起備份)。
  4. 交出檔案 (`super.onFullBackup()`)。不記錄開始、完成、中止、超過配額與還原的時間：沒有畫面使用它們。
- 照片遺失的處理見「遺失照片的完整切片」。
- 驗證：
  - 以官方的 `test_cloud_backup.sh` (本機傳輸、加密參數) 做雲端備份與重裝還原，取出前後的帳本以 `sqlite3` 的 `.sha3sum` 比對每張表的內容，確認相同、照片目錄與 `LedgerMovedAside/` 不存在、照片列都在且讀取回傳遺失。
  - 以 Google Play 服務的直傳傳輸 (`D2dTransport`，映像要含 Google Play 服務) 備份，再以 `bmgr restore <資料組>` 指定還原直傳的資料組，確認照片一併轉移。不用官方 `test_d2d.sh` 的「重新安裝時自動還原」：系統在安裝時還原會套用雲端備份的排除規則，照片會被丟掉，和實際換機的結果不同。
  - 中止的實測：先完成一次好的備份，再毀損資料庫並觸發備份，確認備份回報失敗、agent 沒有交出檔案；解除安裝後重裝，記錄還原到的是上一份好的帳本、毀損檔還是沒有資料。以本機傳輸做一次，並另做一次毀損時的直傳，記錄新裝置得到什麼。本機傳輸在中止時會刪除上一份 (`LocalTransport.cancelFullBackup`)，重裝後沒有資料是預期結果，不能代表 Google Play 服務的傳輸。
  - 三項都在最低支援版本與最新版兩個模擬器映像各跑一次 (當時是 API 31 與 37)，都不必登入 Google 帳號；沒有登入而不列出直傳的資料組時 (Android 12 的映像)，改用本機傳輸並標成直傳。
- 決策來源：備份規則與「照片只靠換機直傳」是計畫的決定；加密是使用者決定 (2026-12-22)；受限模式依架構審查建議；毀損時中止備份由主對話代選；保留系統備份而且 App 不提它、移除備份的紀錄與說明是使用者決定 (2026-12-27)；不測 Google Play 服務的傳輸是使用者決定 (2027-01-01)。

### 建置版本的單一來源與 Android 上的資料層驗證

- 依 root `CLAUDE.md`「新平台動工第一件事是建立該平台目錄的 `CLAUDE.md`」，先寫 `apps/android/CLAUDE.md` (技術棧、建置指令、硬規則：畫面只經 Store、導覽只經 Coordinator (名稱與 iOS 相同)、平台能力只經綁定、不在 `:app` 重寫共用公式或規則、字串只放資源檔、`Application.onCreate` 不碰資料庫、三層測試的歸屬)，再建其他檔案。
- `apps/android/settings.gradle.kts` 以 `includeBuild("../../shared")` 組合建置，root 不放 Gradle 設定 (`02` 的決定)；以 `versionCatalogs` 匯入 `shared/gradle/libs.versions.toml` 作為共用版本的唯一來源 (Kotlin、AGP、coroutines、SQLDelight)；App 專屬的版本 (Compose BOM、Navigation 3、Lifecycle、AppCompat、DataStore、LeoKit) 放 `apps/android/gradle/app.versions.toml`。兩個 `gradle-wrapper.properties` 的 Gradle 版本由守門任務比對，不同時失敗；JDK 與 `shared/` 相同，`apps/android` 的 `gradle-daemon-jvm.properties` 也列入比對 (`02` 起 CI 與 iOS 的建置腳本都只讀 `shared/` 那一份)。
- 組合建置的必要設定 (`03-swift-export-interop-spike` 在 repo 外的副本以 Gradle 9.8.1、AGP 9.4.1、Kotlin 2.5.0 實際建置過，Debug 與 Release 都成功)：
  - `:app` 的 AGP 版本和 `shared` 相同，版本讀匯入的版本目錄 (別名 `sharedLibs`)。根專案以 `apply false` 宣告 `com.android.application` 與 `org.jetbrains.kotlin.android`，後者只為了讓 Kotlin 2.5.0 取代 AGP 內建的版本；`:app` 不可套用 `kotlin-android` 外掛，套用會直接失敗。
  - 依賴寫 `implementation("com.leoho.buyledger.shared:bridge")`，條件是本 change 在 `shared` 的 convention plugin 加上 `group = "com.leoho.buyledger.shared"`；不加時座標是 `buyledger-shared:bridge`，會跟著 `shared` 的 `rootProject.name` 改變。
  - `:app` 要直接使用其他共用模組的型別時，在 `:bridge` 的 `androidMain` 以 `api(...)` 依賴那個模組 (清單見「組裝根改用 `:bridge` 的 `startSharedKoin`」)；這不會改變 Swift 介面。
  - `apps/android` 要有自己的 `gradle.properties` 與 `gradle-daemon-jvm.properties`，`shared/` 的那一份不適用。
  - `:app` 的建置不會執行 `checkModuleLayers`，CI 與本機的檢查指令要另外呼叫 `:shared:checkModuleLayers`。
- 單一 `:app` 模組，以 package 分 `platform/`、`backup/`、`ui/<feature>/`，畫面在 `15` 增加後若建置時間成為問題再拆；minSdk 36 (使用者決定，2027-01-01；LeoKit 的下限是 31)；compileSdk 與 targetSdk 用 apply 時最新的穩定版；新增的版本在 apply 時以 Context7 查官方文件決定。
- SQL 語法上限 (SQLite 3.32) 由 `05` 定案並以 dialect 在建置時擋住，本 change 的開工閘門只複查 `05` 之後新增的 `.sq`、`.sqm` 與 dialect 設定沒有放寬。
- 三層測試：JVM 單元測試 (不碰 Android 框架)、instrumented 測試 (模擬器，`android.icu`、SQLite、`ImageDecoder`、`CalendarContract`)、Compose UI 測試 (模擬器)。`:data` 另有 Android device test，在 API 36 與最新版的模擬器直接執行整個 commonTest (含 `repository-scenarios`、checksum 黃金向量與照片檔案操作)，再讀回正式驅動的 `journal_mode`、`synchronous` 與 `foreign_keys`；指令是 `shared/` 的 `./gradlew :data:connectedAndroidDeviceTest`。不放在 `:app`，是因為它引用不到 `:data` 的測試，也不必另外複製情境程式。
- 決策來源：依架構審查建議；目錄與組合建置是 `02` 與 root `CLAUDE.md` 的規則；版本目錄的切法由主對話代選。

### LeoKit 的主題對應 Material 3

- `LKTheme` 0.3.0 把 LeoKit 的顏色與字級對應到 Material 3 的 `ColorScheme` 與 `Typography`，畫面直接用到 LeoKit 沒有的 Material 元件時，深淺色都使用 LeoKit 的 tokens。本 change 以 UI 測試確認深色模式下 Material 元件使用 LeoKit 的深色 tokens；`15` 的掃描另限制 `ui/` 直接使用 `androidx.compose.material3` 元件。
- 改用其他 LeoKit 版本時，先確認這份對應還在，再改釘選的版本。
- 決策來源：依架構審查建議。

### CI 加不簽章的 release 建置

- `.github/workflows/ci.yml` 新增 `android` job (ubuntu)：先以 `checkBuildVersions` 比對 wrapper 與 JDK 的版本，再執行 `cd apps/android && ./gradlew :app:testDebugUnitTest :app:compileDebugAndroidTestKotlin :app:lintDebug :app:checkReleaseModules :app:assembleDebug :app:assembleRelease :app:checkPlayBundle`；release 不簽章 (Gradle 設定在沒有簽章屬性時產生未簽章的產物)，讓縮減過的變體在 CI 就建得出來，不等到發佈才第一次建置。上傳 Google Play 的是 AAB，所以 APK 與 AAB 都建置，`checkPlayBundle` 會先建出 AAB 再檢查內容。
  - `:app:checkReleaseModules` 檢查 release 的依賴圖，含有只給 Debug 與測試使用的共用模組 (`:debug-support`、`:interop-probe`) 時失敗並指出模組；它也接進 `preReleaseBuild`，在本機建置 release 時同樣會擋下。
- 執行條件比照現有的測試 job：在 `changes` job 加一個輸出 `report android apps/android shared .github "$backend_only"` (`15` 再加上 iOS 的字串目錄)，`android` job 以 `needs: changes` 與 `if: needs.changes.outputs.android == 'true'` 決定要不要跑。
  - `apps/android/`、`shared/` 或 `.github/` 有 Markdown 以外的檔案變動時執行，後端的部署流程 `backend-deploy.yml` 不算 (`02-backend-deployment` 的規則)；手動觸發或找不到基準提交時一律執行；其餘情況整個 job 略過 (skipped)。
  - 設 `timeout-minutes`，不需 repo secrets；`ci.yml` 開頭說明各 job 執行條件的註解一起更新。
- 需要模擬器的測試 (instrumented、Compose UI、備份流程) 在 CI 只編譯、不執行，由主對話在本機執行並記錄 (與 iOS 的模擬器回歸只在手動觸發一致)。`:data` 的裝置測試由 `shared-tests` job 以 `:data:compileAndroidDeviceTest` 編譯。
- 決策來源：依架構審查建議，由主對話代選；以依賴圖擋下 Debug 專用模組由實作的子代理選定，主對話採用 (2026-12-25)。

### 發佈與分支銜接

- 上傳時的規則：發佈到 Google Play 內部測試軌，由使用者建立 Play Console 的 App 並啟用 Play App Signing；上傳金鑰存在本機 (`~/.gradle/gradle.properties` 指向 repo 外的 keystore)，不進 repo、CI 不簽章。
- 版本：`versionName` 3.0.0 起 (Android 的第一版)，`versionCode` 每次上傳加 1；版號的修改放在該 change 的 PR 內，tag `android-v<versionName>-b<versionCode>`。
- 收尾順序 (依 `13` 修改後的「Each phase closes in a fixed order」)：
  1. 併入 feature branch 的最新提交後開兩個 PR，目標都是 `features/kmp-3.0.0`：先 `kmp/phase-5-shared`，再 `kmp/phase-5-android` (含 Android 的版號)。各自審查、CI 通過並經使用者同意後合併。
  2. 從 feature branch 建出 release，在模擬器做一次啟動冒煙測試；沒有上傳，所以不標 tag。手機上的安裝與確認略過 (使用者決定 (2027-01-01)，沒有 Android 手機)。
  3. `13` 封存之後，在 feature branch 切出的短命分支 archive，經自己的 PR 合併，不等 feature branch 合併回 `main`；已經合併時改以 `main` 為基準。第 2 步不通過時，先修正並重新確認才 archive。
- 上傳到 Google Play 不屬於 `14` 與 `15` (使用者決定 (2027-01-02))：要上傳的 build 只從 `main` 出，不從 phase branch 或 feature branch 出，步驟在 `apps/android/README.md` 的「發佈」。
- 上架順序由使用者決定 (2026-12-22)：iOS 先上架 3.0.0；Android 的第一個正式版也是 3.0.0，在 iOS 之後上架。正式版的發佈不屬於 `14` 與 `15`。
- 決策來源：Google Play 內部測試是計畫的決定；`14` 在 `13` 之後是使用者的決定；收尾順序依架構審查建議；版本與 tag 規則由主對話代選。

## Implementation Contract

- **建置**：乾淨 clone 中 `cd apps/android && ./gradlew :app:assembleDebug :app:assembleRelease` 成功，且不需要任何憑證；CI 的 `android` job 通過；兩個 wrapper 的 Gradle 版本不同時守門任務失敗。
- **依賴注入**：`:bridge` 的 Android host 測試以正式的 `androidPlatformModule` 把每個 Store 各建立一次，拿掉任一註冊時失敗並指出型別；instrumented 測試以正式綁定建立並關閉 19 個 Store 各一次；`:app` 的掃描測試確認沒有直接使用 Koin；iOS 的 Koin 取用測試照常 0 失敗。
- **名稱排序**：`IcuNameCollatorTest` (instrumented) 對三份對照檔出現的名稱給出和記錄相同的順序；只差大小寫時小寫在前。
- **Store 與導覽**：Compose UI 測試確認旋轉後同一個 Store 實例、entry 移出返回堆疊時 `close()` 一次、同類型兩個 entry 是不同實例、切換分頁後原分頁的 Store 仍在、畫面在背景時送出的輸出回到前景後送達一次；entry 移出時還沒取走的輸出由 Coordinator 收到一次；旋轉不會讓 `AppSessionStore` 重新準備，也不會送出背景階段；連續收到兩次關閉通知時只移除一層。
- **離開畫面時的寫入**：測試用的 `Effect.Commit` 在 entry 移出之後才完成時，成功的寫入照常寫入；失敗的寫入顯示一個通知，關閉後不再顯示，之後再有失敗時再顯示一次；開著 sheet 時等它關閉才顯示。
- **資料庫毀損**：instrumented 測試分別以「覆寫檔頭」、「檔頭正常但毀損其中一頁」、「截斷」與「0 位元組但照片還在」四種檔案啟動，檔案雜湊與照片不變，顯示毀損的失敗畫面，只提供移開；系統打不開檔案時先提供重試、不建議解除安裝，恢復後重試會顯示原本的帳本，仍打不開時說明沒有做完。確認移開後檔案在 `LedgerMovedAside/` 下、App 以空白帳本開始，而且移開的資料庫檔 SHA-256 和移開前相同；在「記下目標之後、改名之前」與「改名之後、建立之前」兩處中斷再啟動，結果和一次完成相同；做完但紀錄還在時照一般方式開啟。這四種檔案與版本 0 的資料庫，備份 agent 都拋出例外且沒有交出檔案。
- **遺失照片**：Kotlin 測試 (Android host 與 iOS 模擬器) 涵蓋 MODIFIED 需求的情境，並以真的資料庫確認有遺失照片的訂單可以加一張新照片後存檔、可以合併；iOS snapshot 涵蓋照片檢視的說明文字；iOS 單元測試全集 0 失敗。
- **Android 上的資料層**：instrumented 測試在 API 36 與最新版模擬器跑 `repository-scenarios`、checksum 黃金向量與照片檔案操作，結果與 JDBC 相同；以 `AndroidDriverFactory` 開啟的資料庫，交易內與交易外的查詢讀回的 `journal_mode` 是 `wal`、`synchronous` 是 `2` (照片在提交後立刻刪除，提交要先寫進儲存裝置；`05` 在電腦上只能編譯)。
- **時區**：instrumented 測試確認裝置的時區改變後，客戶清單的日期以新的時區顯示，共用 Store 收到一次時間改變的事件，而且這時讀到的已是新的時區。
- **語言與主題**：zh-Hant 與 en 兩種語系的字串都存在 (Lint 0 錯誤)；深色模式下 Material 元件使用 LeoKit 的深色 tokens。
- **備份**：雲端備份與還原、裝置直傳的流程如上 (兩個映像，指令輸出與資料表內容的雜湊寫進紀錄)。
- **中止備份的實測**：紀錄寫明毀損時中止備份之後重裝，還原到的是上一份好的帳本、毀損檔還是沒有資料 (本機傳輸與裝置直傳)；Google Play 服務的傳輸沒有測，寫明結果未知。
- **發佈**：release 變體的冒煙測試通過；建出它的提交已在 feature branch。
- **範圍外**：其他畫面、資料匯入、App 內備份、`cross-platform-transfer`。

## Risks / Trade-offs

- [Kotlin 2.4.20 編譯的 LeoKit 被 Kotlin 2.5 的 App 使用] → 新編譯器讀舊版 metadata 是支援的方向；以建置與 UI 測試確認，有問題時升級 LeoKit 另開 PR。
- [LeoKit 的 API 在 1.0 之前可能改變] → 釘選版本，升版另開 PR；`15` 需要的元件或調整在 LeoKit repo 進行。
- [資料庫超過 25 MB 後雲端備份整份停止] → 照片已排除，Android 從空資料開始，短期內不會接近 (估計：數千筆訂單約數 MB，以 `15` 之後的實際檔案大小確認)；超過時 App 不會提示，換機要用直傳；之後做 App 內備份時一起處理。
- [沒有螢幕鎖的裝置沒有雲端備份，App 也不說明] → 使用者決定；換機用裝置直傳。
- [同一台裝置解除安裝再重裝時，雲端備份還原資料庫但照片全部不見] → 照片不進雲端備份是計畫的決定 (使用者決定，只列風險)；照片的位置顯示佔位圖。
- [Google Play 服務的傳輸在備份中止後沒有保留上一份，或接受空的備份而取代它] → 官方文件只寫明傳輸層應盡可能回到上一份，實際結果沒有驗證，接受這個風險：帳本毀損時，上傳毀損的檔案一樣會失去上一份，App 也沒有向使用者保證備份存在。代價是雲端備份裡的偏好設定會一起失去，而且檢查時遇到毀損以外的資料庫錯誤也會中止，那時帳本可能是好的。
- [毀損期間完全沒有新備份] → 刻意的取捨：毀損檔還原後也不能使用，不交出它才有機會留下毀損前的那一份；資料庫失敗畫面已經說明帳本不能使用。
- [ICU 與 iOS 的名稱順序在中文名稱上不同] → 兩平台各自依語系排序是預期行為，對照檔只鎖 ASCII 名稱。
- [受限模式下 agent 開檔做 checkpoint 時 App 也在寫] → 明確宣告受限模式後備份時不會建立 App 的程式碼；若 checkpoint 仍失敗，照常呼叫 `super.onFullBackup()` 並記錄 (`-wal` 和資料庫檔一起備份，AOSP 原始碼確認；還原後 SQLite 仍可重放，以雲端還原後的資料表內容驗證)。
- [受限模式之後的版本可能移除] → `PROPERTY_USE_RESTRICTED_BACKUP_MODE` 的文件不建議沒有必要時設為 true。這裡仍設為 true，因為備份時不能有開啟中的 WAL 連線；升級 `targetSdk` 時重查官方文件。
- [AGP 在組合建置下是否觸發多版本檢查] → `03-swift-export-interop-spike` 以暫時專案先驗證組合建置、座標寫法與 `androidMain` 以 `api` 公開下層模組時 iOS 的匯出範圍，結論寫在它的紀錄，開工前先讀。
- [行程在寫入途中被終止] → 交易不是全部完成就是沒有發生；已放好的照片檔沒有列引用時由 `cleanUpPhotos()` 清除。使用者剛送出的修改可能沒有寫入，而且重新啟動後沒有通知 (`lateFailureCount` 只在行程內)；寫入是本機的短交易，發生的機會很小。
- [`:app` 的 `@LedgerLifecycleApi` 不在 `checkModuleLayers` 的掃描範圍] → `:app` 的 `SourceRulesTest` 限制只有 `AndroidLaunchPreparer` 可以 opt in，也檢查正式程式沒有使用 `@SharedTestingApi`。
- [Robolectric 對 `android.icu` 的支援] → 未查證；直接用 instrumented 測試。

## Migration Plan

- 本 change 的共用改動隨 iOS 3.0.0 的 430 出貨，再由 431 取代，由 `13` 的 5.11 與 5.12 負責出 build 與實機確認。
  - iOS 的行為只有兩處改變：有遺失照片的訂單可以存檔與合併並保留那一列，照片檢視對無法顯示的照片加上說明文字。移開資料庫的共用函式只換位置，行為不變；客戶名單強調區塊的名額改由共用模組提供，顯示不變。
  - 以 iOS 單元測試、snapshot 與受影響的 UI 測試類別 (`PhotoViewerUITests`、`MergeFlowUITests`；開工時以實際改到的畫面確認) 確認；安裝該 iOS build 前依 `kmp-migration-governance` 做 Finder 備份。
- release 在模擬器確認後 archive，不等 feature branch 合併回 `main`；上傳到 Google Play 在準備上架時進行。
- 回退：還沒有上傳任何 build，不需要停用；共用模組的改動以 revert 該 PR 回退。
