# Android App

以 Kotlin 與 Jetpack Compose 開發的 Android App。資料、計算與畫面狀態都來自共用模組 [`shared/`](../../shared/README.md)，介面使用 LeoKit。

功能和 iOS App 相同，少了 iPad 的雙欄與舊資料的遷移；匯率、幣別清單與 AI 摘要要先設定[後端主機](#後端主機與-firebase)，AI 摘要也可以改用自己的金鑰。

## 技術棧

- **UI**：Jetpack Compose 與 [LeoKit](https://central.sonatype.com/artifact/io.github.leoho0722/leokit)；`LKTheme` 同時設定 Material 3 的顏色與字級
- **畫面狀態與資料**：[`shared/`](../../shared/README.md) 的共用模組，以 Gradle 組合建置一起編譯，不另外發佈
- **導覽**：Navigation 3，每個分頁有自己的返回堆疊，由 Coordinator 決定目的地
- **依賴注入**：共用物件由共用模組建立，App 交出 Android 的平台功能 (`makePlatformBindings`)；App 自己的物件由 `AppDependencies` 以建構子組裝，不使用函式庫
- **後端**：以 Ktor 與 OkHttp 送出請求，附上 [Firebase App Check](https://firebase.google.com/docs/app-check/android/play-integrity-provider) 的 token；Release 以 Play Integrity 驗證，Debug 與 `optimized` 使用 debug token
- **AI 摘要**：以 [LKAIKit](https://central.sonatype.com/artifact/io.github.leoho0722/lkaikit) 直接呼叫供應商並串流顯示，和後端請求共用同一個 OkHttp engine；使用者在設定儲存自己的金鑰時使用它，沒有才用後端發放的短效憑證
- **使用紀錄**：使用者同意之後，Release 以 Firebase Analytics、Crashlytics 與 Performance Monitoring 收集使用情形、當機與執行速度，範圍和 iOS 相同；Debug 與 `optimized` 不收集
- **支援版本**：Android 16 (API 36) 以上

版本寫在兩個版本目錄：Kotlin、AGP、SDK 與 coroutines 在 [`shared/gradle/libs.versions.toml`](../../shared/gradle/libs.versions.toml)，其他在 [`gradle/app.versions.toml`](gradle/app.versions.toml)。

## 開發環境

| 項目 | 版本 | 用途 |
| --- | --- | --- |
| JDK | 25 (例如 [Temurin](https://adoptium.net/temurin/releases/?version=25)) | 執行 Gradle |
| Android SDK | Platform 37.2 與 37.0 | App 以 37.2 編譯，共用模組以 37.0 編譯 |
| Android 模擬器或裝置 | API 36 以上 | 執行 App 與 instrumented 測試 |

Android SDK 的位置寫在 `local.properties` (不提交)，`apps/android/` 與 `shared/` 各要一份；已經設定環境變數 `ANDROID_HOME` 時可以省略：

```properties
sdk.dir=/Users/<你的帳號>/Library/Android/sdk
```

以 Android Studio 開發時，開啟 `apps/android/` 目錄。

### 後端主機與 Firebase

需要後端的功能 (匯率、AI 摘要) 與使用紀錄讀取下列設定，寫在自己電腦的 `~/.gradle/gradle.properties`。沒有設定也能建置，執行時這些功能會顯示失敗，也不收集使用紀錄，記帳功能不受影響；在設定頁儲存自己的 AI 摘要金鑰時，仍可產生摘要。這些值不是機密，但不要提交到 repo：

| 屬性 | 內容 |
| --- | --- |
| `buyledger.backend.testHost` | 測試環境的主機名稱，Debug 使用；只寫主機名稱，不含 `https://` |
| `buyledger.backend.productionHost` | 正式環境的主機名稱，Release 使用 |
| `buyledger.firebase.projectId` | Firebase 專案 ID |
| `buyledger.firebase.projectNumber` | Firebase 專案編號 |
| `buyledger.firebase.appId` | Android App 的 App ID |
| `buyledger.firebase.apiKey` | Firebase 的 API key，只用來識別專案 |

Debug 以 debug token 通過 App Check。每台裝置或模擬器第一次使用這些功能時會顯示驗證失敗，並把自己的 debug token 寫進 log；到 Firebase 主控台的「App Check → 應用程式 → 管理偵錯權杖」登記之後再試一次。清除 App 的資料或重新安裝之後要重新登記：

```bash
adb logcat | grep "App Check debug token:"
```

也可以用 [Firebase CLI](https://firebase.google.com/docs/cli) 登記。debug token 等於通行憑證，也能通過正式環境的驗證，不要提交或貼到公開的地方；下面的指令會留在 shell 的歷史紀錄，登記後刪除那一筆，或改在 Firebase 主控台登記：

```bash
firebase appcheck:debugtokens:create <debug token> --app <Android App 的 App ID> --no-save-local
```

`optimized` (給測試使用的縮減版本) 預設沒有後端的設定。要確認縮減後的 App 能使用後端時，加上屬性再安裝，同樣要登記 debug token：

```bash
./gradlew :app:installOptimized -PoptimizedUsesBackend=true
```

要上傳到 Google Play 的 AAB 用這個指令建置：缺少任何一項設定、正式環境的主機名稱不完整或和測試環境相同、AAB 含有 AI 供應商的金鑰，或沒有關閉語言分割時會失敗。簽章與上傳見「[發佈](#發佈)」。

```bash
./gradlew :app:checkPlayBundle -PrequireBackendSettings=true
```

## 建置與測試

```bash
cd apps/android
./gradlew :app:assembleDebug               # 建置 Debug APK
./gradlew :app:installDebug                # 安裝到已連接的模擬器或裝置
./gradlew :app:testDebugUnitTest           # JVM 單元測試
./gradlew :app:lintDebug                   # Android Lint，包含缺少的翻譯
./gradlew :app:validateDebugScreenshotTest  # 畫面和參考圖比對，不需要模擬器
./gradlew :app:updateDebugScreenshotTest   # 重錄參考圖
./gradlew :app:compileDebugAndroidTestKotlin  # 只編譯 instrumented 測試，不需要模擬器
./gradlew :optimized-test:compileOptimizedKotlin  # 只編譯縮減過的 App 的測試，不需要模擬器
./gradlew :app:connectedDebugAndroidTest   # Instrumented 測試，要先啟動模擬器
./gradlew :optimized-test:connectedOptimizedAndroidTest  # 從外面操作縮減過的 App，要先啟動模擬器
./gradlew :app:assembleRelease             # 縮減過的 Release APK，設定了上傳金鑰時才會簽章
./gradlew :app:bundleRelease               # 縮減過的 Release AAB，設定了上傳金鑰時才會簽章
./gradlew :app:checkPlayBundle             # 建置 Release AAB，並檢查沒有 AI 供應商的金鑰，也沒有依語言分割
./gradlew :app:checkReleaseModules         # 檢查 release 沒有只給測試使用的共用模組，而且 Ktor 只有一個版本；建置 release 時會一起執行
./gradlew :app:checkReleasePrivacy         # 檢查 release 不使用廣告識別碼，而且使用者同意之前不收集紀錄；checkPlayBundle 會一起執行
./gradlew checkBuildVersions               # 檢查 Gradle 與 JDK 的版本和 shared/ 相同
./gradlew :shared:checkModuleLayers        # 檢查共用模組的分層；建置 App 時不會執行
```

### 四層測試

| 層 | 測什麼 | Gradle 任務 | 需要的模擬器 |
| --- | --- | --- | --- |
| JVM 單元測試 (`app/src/test/`) | 不需要系統的程式：顯示格式、導覽規則、備份與啟動的判斷，以及原始碼與字串資源的掃描 | `:app:testDebugUnitTest` | 不需要 |
| 截圖比對 (`app/src/screenshotTest/`) | 每個畫面的 Preview 在淺色與深色下和參考圖相同 | `:app:validateDebugScreenshotTest` | 不需要 |
| 裝置測試 (`app/src/androidTest/`、`optimized-test/`) | 需要系統的行為 (名稱排序、照片解碼、行事曆、生物辨識)、畫面與導覽；`:optimized-test` 從外面操作縮減過的 App | `:app:connectedDebugAndroidTest`、`:optimized-test:connectedOptimizedAndroidTest` | API 36 與最新版各一台 |
| 共用資料層 (`shared/data/`) | 以 Android 的資料庫驅動與系統內建的 SQLite 執行寫入、checksum 與照片檔案的測試 | 在 `shared/` 執行 `:data:connectedAndroidDeviceTest` | API 36 與最新版各一台 |

- 模擬器選手機的尺寸：螢幕最小寬度 600 dp 以上時，系統會忽略 App 要求的方向，旋轉的測試因此失敗。
- 需要模擬器的任務會在每一台連接的裝置上各跑一次。兩個版本都要跑：系統的行為與內建的 SQLite 版本可能不同。
- 其中一台設定螢幕鎖定，另一台不設定：`DeviceBiometricAuthenticatorTest` 的案例各需要其中一種，不符合時會略過。
- 裝置測試執行完會移除 App，連同它的資料；Debug 與正式版的套件名稱相同，所以只在模擬器上跑，不使用有正式帳本的手機。
- 只跑一個類別時加上它的完整名稱：

```bash
./gradlew :app:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.leoho.buyledger.ui.app.RecentsPrivacyTest
```

### 更新截圖

參考圖放在 `app/src/screenshotTestDebug/reference/`，由 [Compose Preview Screenshot Testing](https://developer.android.com/studio/preview/compose-screenshot-testing) 從 Preview 繪製：

- 畫面改變時執行 `:app:updateDebugScreenshotTest`，逐張看過改變的圖再提交。
- 新增畫面時，把 Preview 設為 `internal`，並在 `app/src/screenshotTest/` 對應的檔案加上一個 `@PreviewTest` 函式呼叫它。
- 比對失敗時，`app/build/reports/screenshotTest/preview/debug/index.html` 並列參考圖、目前的畫面與差異；CI 失敗時可以下載同一份報告。
- 對話框、底部面板與系統的畫面不會出現在這些圖裡，中文的粗體也會畫成一般粗細，這兩者以模擬器確認。

### 和 iOS 共用的案例表

[`shared/fixtures/platform/`](../../shared/fixtures/platform/) 有三份案例表只由這裡的單元測試驗證，讓兩個平台的行為相同：

| 檔案 | 內容 | 來源 | 測試 |
| --- | --- | --- | --- |
| `formatting-cases.json` | 金額、百分比、數字、日期與名稱在兩種語言顯示的文字 | 由 iOS 的 `FormattingCaseTests` 錄製，不手改 | `FormattingCaseTableTest` |
| `navigation-cases.json` | 每個操作之後的分頁、返回堆疊與呈現項目 | 人工維護，直接修改 | `AppCoordinatorTest` |
| `ai-summary-failure-cases.json` | AI 供應商回應的片段與錯誤分類 | 由 iOS 的 `SharedAISummaryGeneratorCaseTests` 錄製，不手改 | `AISummaryFailureCaseTableTest` |

- **更新顯示格式**：案例寫在 iOS 測試的 `FormattingCasesParity`，修改後在 repo 根目錄重錄，再跑 Android 的單元測試。只有日期可以和 iOS 不同，而且只限空白與標點，在案例的 `androidDifferences` 寫出 Android 的文字與理由。

  ```bash
  mobilebuildmcp simulator test \
    --project-path apps/ios/BuyLedger.xcodeproj \
    --scheme BuyLedger \
    --simulator-id <iOS 模擬器識別碼> \
    --extra-args -only-testing:BuyLedgerTests/FormattingCaseTests \
    --json '{"testRunnerEnv":{"BL_RECORD_PARITY_FIXTURES":"1"}}'
  ```

- **更新導覽規則**：先改案例再改程式。每條規則是一個 `row`，至少要有一個案例；新增規則時，`AppCoordinatorTest` 的 `NAVIGATION_RULE_COUNT` 一起加 1。

## 結構

架構圖是 repo 根目錄 `.archify/architecture-buyledger-android-*/android.html` (於本機以瀏覽器開啟)，節點與箭頭連到繪製時的程式碼；和現況不同時以程式碼為準。

```text
apps/android/
├── settings.gradle.kts                    # 組合建置與兩個版本目錄
├── build.gradle.kts                       # 外掛版本與建置版本的檢查
├── gradle/app.versions.toml               # 只有 App 使用的函式庫版本
├── optimized-test/                        # 縮減過的 App 的測試，以 UI Automator 從外面操作
└── app/
    ├── build.gradle.kts                   # App 的設定與依賴
    ├── proguard-rules.pro                 # Release 縮減時的保留規則
    └── src/
        ├── main/kotlin/com/leoho/buyledger/
        │   ├── BuyLedgerApplication.kt    # 啟動共用模組
        │   ├── AppDependencies.kt         # 整個行程共用的物件，第一個 Activity 取用時才建立
        │   ├── AppDirectories.kt          # App 自己的檔案所在的位置
        │   ├── MainActivity.kt            # 唯一的 Activity
        │   ├── backup/                    # 系統備份前的帳本檢查
        │   ├── launch/                    # 啟動時開啟或移開資料庫，以及設定恢復成預設值的說明
        │   ├── platform/                  # 共用模組需要的平台能力，由 PlatformBindingsAssembly.kt 組成
        │   │   ├── backend/               # 後端的主機、App Check 的 token 與 HTTP engine
        │   │   ├── biometrics/            # 指紋、臉部或螢幕鎖定的驗證
        │   │   ├── calendar/              # 把開團的提醒寫進裝置的行事曆
        │   │   ├── credentials/           # 自填金鑰，存在 Google 的 Block Store
        │   │   ├── preferences/           # 偏好設定與 App 語言
        │   │   └── telemetry/             # 使用者同意後收集使用情形、當機與執行速度
        │   ├── session/                   # 把行程進入前景與背景的時機通知共用模組
        │   └── ui/                        # 畫面，每個功能一個目錄
        │       ├── app/                   # 根畫面與整個 App 的通知
        │       ├── navigation/            # Coordinator、返回堆疊，以及 Store 的建立與關閉
        │       ├── components/            # 多個功能共用、收領域型別的元件，例如訂單列
        │       ├── designsystem/          # 不認得領域的共用元件，補上 LeoKit 沒有的部分
        │       ├── overlay/               # 記錄有沒有對話框、sheet 或選單正在顯示
        │       └── format/                # 金額、百分比、數字、日期與名稱的顯示格式
        ├── appCheckDebug/                 # Debug 與 optimized 的 App Check，使用 debug token
        ├── release/                       # Release 的 App Check，使用 Play Integrity
        ├── main/res/                      # 字串 (values/ 是正體中文，values-en/ 是英文) 與 App 圖示
        ├── test/                          # JVM 單元測試；guards/ 掃描原始碼，檢查只有特定檔案可以使用的 API
        ├── screenshotTest/                # 截圖比對的 Preview，每個畫面一個函式
        ├── screenshotTestDebug/reference/ # 截圖比對的參考圖
        └── androidTest/                   # Instrumented 測試；testing/ 是測試執行器與共用的測試工具
```

## 資料存放位置

檔案都放在 App 的私有儲存空間，其他 App 讀不到，位置由 `AppDirectories` 決定：

| 位置 | 內容 |
| --- | --- |
| `files/BuyLedger-shared/BuyLedger-shared.db` | 共用帳本資料庫 |
| `files/BuyLedger-shared/OrderPhotos/` | 訂單照片 |
| `files/LedgerMovedAside/` | 資料庫不能使用時由使用者移開的帳本，每一份一個子目錄；App 不會刪除 |
| `files/datastore/user.preferences_pb` | 使用者的偏好設定，和 iOS 使用相同的鍵名；App 語言除外，由系統保存 |
| `files/datastore/settings-reset` | 偏好設定檔毀損而恢復成預設值時建立，使用者看過說明之後刪除 |
| `files/datastore/telemetry-consent` | 是否同意收集使用紀錄；沒有這個檔案時，開啟 App 會詢問 |
| `no_backup/ledger-move.txt` | 還沒做完的移開；下次啟動時接著做 |
| `no_backup/launch-interruptions.txt` | 連續幾次在開啟帳本的途中結束；達到三次就不再自動開啟，回報可不可以使用之後刪除 |
| `no_backup/ledger-opened` | 開啟過帳本之後建立，只看檔案存不存在；之後帳本不見時顯示遺失，不直接建立空的帳本。使用者確認移開或從空白帳本開始時刪除 |

使用者自填的 AI 摘要金鑰不在 App 的檔案裡，由 Google Play services 的 Block Store 保存；後端發放的短效憑證只放在記憶體，App 結束就消失。

啟動行程時讀取使用者的偏好設定，已經同意時也開始收集使用紀錄；資料庫只決定位置，不建立或開啟。

### 備份與轉移

帳本與設定的備份與轉移由系統執行，App 內不提供也不說明備份、還原或匯出。自填的 API 金鑰存在 Google Play 服務，不屬於這裡的備份，畫面會說明換新裝置時能不能還原。

- **雲端備份**：備份資料庫與偏好設定，而且要有端對端加密；照片與移開的帳本不在內，因為上限是 25 MB；當機紀錄、使用紀錄與還沒送出的紀錄也不在內。還原後照片顯示為遺失。
- **裝置直傳**：`files/` 的全部檔案都會傳到新裝置，包含照片與移開的帳本。
- `no_backup/` 的檔案兩種方式都不包含。
- 備份前先檢查資料庫，毀損、沒有內容，或開啟過的帳本不見時中止，不交出任何檔案，也不更改資料庫。上一份備份還在不在由系統的備份服務決定；測試用的本機傳輸會刪除它。

要驗證備份時安裝 Debug 版 (`run-as` 只能讀取可以偵錯的 App)，前後各取出一次帳本來比對。雲端備份使用 Android 官方的 [`test_cloud_backup.sh`](https://developer.android.com/identity/data/testingbackup)；裝置直傳使用下面的指令，模擬器要選有 Google APIs 或 Google Play 的映像。

1. 開啟 App 並建立資料，按 HOME 後以 `adb shell am kill com.leoho.buyledger` 結束它；用 `force-stop` 停止的 App 不會被備份。
2. 取出備份前的帳本。要複製整個目錄：還沒寫回資料庫檔的內容在 `-wal` 檔。

   ```bash
   mkdir -p before after
   adb exec-out run-as com.leoho.buyledger tar -cf - files/BuyLedger-shared | tar -xf - -C before
   ```

3. 備份、移除並重新安裝 App。雲端備份執行 `test_cloud_backup.sh`；裝置直傳執行下列指令，`<資料組>` 填 `bmgr list sets` 列出、名稱是 `D2D` 的那一個：

   ```bash
   adb shell settings put secure backup_enable_d2d_test_mode 1
   adb shell bmgr transport com.google.android.gms/.backup.migrate.service.D2dTransport
   adb shell bmgr init com.google.android.gms/.backup.migrate.service.D2dTransport
   adb shell bmgr backupnow com.leoho.buyledger
   adb uninstall com.leoho.buyledger
   adb shell bmgr autorestore false
   adb install app/build/outputs/apk/debug/app-debug.apk
   adb shell bmgr transport com.google.android.gms/.backup.BackupTransportService
   adb shell bmgr list sets
   adb shell bmgr restore <資料組> com.leoho.buyledger
   adb shell bmgr autorestore true
   adb shell settings put secure backup_enable_d2d_test_mode 0
   ```

   不使用官方的 `test_d2d.sh`：它靠重新安裝時的自動還原，系統這時套用雲端備份的排除規則，照片不會還原，和實際換機不同。
4. 開啟 App 之前，取出還原後的帳本：

   ```bash
   adb exec-out run-as com.leoho.buyledger tar -cf - files/BuyLedger-shared | tar -xf - -C after
   ```

5. 比對資料表的內容，兩行要相同；不同時以 `.dump` 取代 `.sha3sum`，用 `diff` 找出差異：

   ```bash
   sqlite3 before/files/BuyLedger-shared/BuyLedger-shared.db .sha3sum
   sqlite3 after/files/BuyLedger-shared/BuyLedger-shared.db .sha3sum
   ```

6. 比對照片：雲端還原後沒有照片；裝置直傳後檔名和備份前相同，而且每個檔案的 `shasum -a 256` 等於它的檔名。

不比對資料庫檔的 SHA-256：備份前會把 `-wal` 的內容寫回資料庫檔，內容相同時檔案也會不同。

## 發佈

正式版從自己的電腦建置、簽章並上傳到 Google Play 的內部測試軌；CI 不簽章，也不上傳。

### 版號與 tag

- 版號寫在 `app/build.gradle.kts`：`versionName` 是使用者看到的版本，`versionCode` 每次上傳加 1。Google Play 不接受 [上傳過的 `versionCode`](https://developer.android.com/studio/publish/versioning)，所以修正後重新上傳也要再加 1。
- 版號在要發佈的 PR 內修改，合併進 `main` 之後，只從那個提交建置。
- 上傳後在同一個提交標上 `android-v<versionName>-b<versionCode>` 並推送，例如 `android-v3.0.0-b1`。

### 上傳金鑰

使用者安裝的 App 由 Google 以 [Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756) 保管的金鑰簽署，這裡只需要上傳金鑰，讓 Google Play 確認是誰上傳的。上傳金鑰遺失時可以在 Play Console 申請重設。

第一次以 JDK 的 `keytool` 建立。檔案放在 repo 以外的位置，並另外備份：

```bash
mkdir -p ~/keys
keytool -genkeypair -v -keystore ~/keys/buyledger-upload.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

再把下列屬性寫進自己電腦的 `~/.gradle/gradle.properties`。密碼是機密，不提交，也不寫進 log 或訊息：

| 屬性 | 內容 |
| --- | --- |
| `buyledger.upload.storeFile` | 金鑰檔的完整路徑，不能用 `~` |
| `buyledger.upload.storePassword` | 金鑰檔的密碼 |
| `buyledger.upload.keyAlias` | 金鑰的別名，上面的指令是 `upload` |
| `buyledger.upload.keyPassword` | 金鑰的密碼；以上面的指令建立時和金鑰檔的密碼相同 |

四項都有時 Release 才會簽章。缺少任何一項時仍可以建置，但產物沒有簽章，CI 就是這樣執行的。

### 建置與確認

```bash
./gradlew :app:checkPlayBundle :app:uploadCrashlyticsMapping -PrequireBackendSettings=true
jarsigner -verify app/build/outputs/bundle/release/app-release.aab   # 要顯示 jar verified.，沒有簽章時是 jar is unsigned.
./gradlew :app:assembleRelease
adb install app/build/outputs/apk/release/app-release.apk            # 裝到模擬器，確認 App 能開啟
```

還沒有上傳金鑰時，`assembleRelease` 產生的是未簽章的 `app-release-unsigned.apk`；只在模擬器確認時，可以用 SDK 的 `apksigner` 以 `~/.android/debug.keystore` 簽署再安裝，不可以用來發佈。

模擬器上有 Debug 版時要先移除：套件名稱相同而簽章不同，不能直接覆蓋。

第一個指令產生要上傳到 Google Play 的 AAB，並把它的 mapping 上傳到 Crashlytics，當機紀錄才看得到原本的類別與行號。之後修改過程式就要把 `versionCode` 加 1 並重新執行整個指令，不可以只上傳 mapping：Crashlytics 以版號辨識 mapping，內容不同時會還原成錯誤的位置。

開始收集使用紀錄之後，或升級 Firebase 時，另外在模擬器確認 Release 的行為：

1. 執行 `adb shell setprop log.tag.FA VERBOSE`，第一次開啟 App 後停在同意頁，再重新開啟兩次，`adb logcat -s FA FA-SVC FirebaseCrashlytics` 沒有收集或上傳的紀錄，也沒有 `Initializing Firebase Crashlytics`。
2. 選擇同意，兩者都開始有紀錄；重新開啟後以自己的金鑰產生一次 AI 摘要，稍後 Firebase 主控台的 Performance 出現這次的網路請求。執行速度的收集預設不寫 log，只能在主控台確認。
3. 執行 `adb shell am crash com.leoho.buyledger`，重新開啟後，Firebase 主控台的 Crashlytics 出現這次當機。
4. 在設定頁關閉收集，再讓 App 當掉一次；重新開啟後再同意，主控台沒有這次當機。

### 讓正式環境接受 Android App

三項各設定一次，都要在第一次從 Google Play 安裝測試之前完成：第 1 項在建立 Play Console 的 App 之後，第 2 項在設定 Play App Signing、看得到憑證之後 (建立 App 與設定簽章見下一節)。沒有完成時，從 Google Play 安裝的 App 取不到匯率，也沒有後端提供的 AI 摘要，其他功能不受影響：

1. **Google Play Console**：把 App 連結到 Firebase 專案的 Google Cloud 專案，操作的帳號要是該專案的擁有者。
2. **Firebase**：在 App Check 以 Play Integrity 登記 Android App，填 Play App Signing 憑證的 SHA-256，`PLAY_RECOGNIZED` 與 `LICENSED` 都設為必要。登記錯誤時，修正後要重新開啟 App：SDK 驗證失敗後會停止嘗試一天。
3. **GitHub**：在 `backend-production` 新增 secret `FIREBASE_ANDROID_APP_ID`，從 `main` 手動執行後端的部署並核准正式環境，job 摘要列出的平台要有 iOS 與 Android；再依 [`apps/backend/README.md`](../backend/README.md) 確認已安裝的 iOS App 仍能取得匯率。

### 上傳到內部測試軌

步驟以 Play Console 的英文介面說明，詳見官方的 [內部測試](https://support.google.com/googleplay/android-developer/answer/9845334) 與 [建立版本](https://support.google.com/googleplay/android-developer/answer/9859348)：

1. 第一次先以 **Create app** 建立 App，並同意 Play App Signing 的條款。套件名稱是 `com.leoho.buyledger`，上傳後不能更改。
2. 在 **Test and release > Testing > Internal testing** 的 **Testers** 分頁，以 **Create email list** 加入測試者的電子郵件 (最多 100 人)，勾選清單後儲存。
3. 在同一頁按 **Create new release**。第一個版本依畫面設定 Play App Signing，讓 Google 產生簽章金鑰。
4. 上傳 `app-release.aab`，填寫版本名稱與說明，按 **Next** 檢查沒有錯誤後發佈。
5. 在 **Testers** 分頁複製連結給測試者。第一次發佈後，連結可能要幾個小時才能使用。
6. 標上 tag 並推送。

測試者的手機上有自己建置的版本時，要先移除才能安裝 Google Play 的版本，帳本會一起刪除。

### 上架的要求

- 內部測試軌不需要先填完 App 的設定與資料安全性表單，上架到正式版時才需要。
- 上架到正式版之前，在 Android 手機上從 Google Play 安裝同一個 build，確認匯率與後端提供的 AI 摘要可以使用：Play Integrity 在模擬器無法驗證，設定有誤時兩者都取不到憑證。測試時不要填自己的金鑰，否則摘要不經過後端。
- 新的 App 與更新都要符合 Google Play 當時的 [`targetSdk` 下限](https://support.google.com/googleplay/android-developer/answer/11926878)。這裡的 `targetSdk` 和 `shared/gradle/libs.versions.toml` 的 `androidCompileSdk` 相同。
- 隱私權政策的網址填 <https://buyledger.leoho.app/privacy>，頁面放在 [`apps/website`](../website/README.md)。
- 資料安全性表單依下表填寫。每一類都是「會收集、不分享、不是暫時處理、傳輸時加密」；給服務供應商代為處理不算分享。連結的 Firebase 套件、AI 摘要傳出的欄位或供應商改變時，在同一個 PR 更新這張表與隱私權政策，發佈前核對表單：

  | 表單的類別 | 收集的資料 | 用途 | 使用者可以選擇 | 怎麼刪除 |
  | --- | --- | --- | --- | --- |
  | 位置 → 概略位置 | 由 IP 位址推得的國家與城市 | 數據分析 | 是 | 和「應用程式互動」相同 |
  | 應用程式活動 → 應用程式互動 | 看過的畫面與使用時間 | 數據分析 | 是 | 關閉收集時，App 刪除裝置上的紀錄並換掉識別碼；已送出的依 Google Analytics「資料保留」的設定刪除 |
  | 應用程式活動 → 其他的使用者自製內容 | AI 摘要傳出的類別、品名、數量、單價與幣別。Anthropic 預設[在 30 天內刪除](https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data)，被標記為違反使用政策或法律要求時保存更久，所以不是暫時處理 | 應用程式功能 | 是，產生摘要時才傳出 | Anthropic 到期後刪除 |
  | 應用程式資訊和效能 → 當機記錄、診斷、其他的應用程式效能資料 | 當機、沒有回應與記憶體不足時的程式位置，以及網路請求與畫面繪製的時間 | 數據分析、應用程式功能 | 是 | 關閉收集時，App 刪除還沒開始傳送的當機報告；已送出的由 Firebase [到期後刪除](https://firebase.google.com/support/privacy)：當機紀錄 90 天，執行速度最多 60 天 |
  | 裝置 ID 或其他 ID | Firebase 為這次安裝產生的識別碼；不收集廣告識別碼。App Check 確認請求來自正版 App 時，另外傳出裝置型號、系統與 Firebase 的版本、安裝來源、最近使用 App 的日期，以及 Google Play 的授權狀態與裝置的驗證結果 ([Firebase](https://firebase.google.com/docs/android/play-data-disclosure)、[Play Integrity](https://developer.android.com/google/play/integrity/terms) 的說明；Firebase 沒有列出日期，填表前再確認它屬於哪一類) | 數據分析、應用程式功能、詐欺防範與安全性 | 否：取得匯率與 AI 摘要的憑證時一定要驗證，和是否同意收集無關 | App Check 不保存驗證的內容，Play Integrity 由 Google 到期後刪除；Firebase 的識別碼要由開發者刪除，之後最多 180 天清除 |

- 帳本的雲端備份是端對端加密，開發者和 Google 都讀不到，[不用填](https://support.google.com/googleplay/android-developer/answer/10787469)。表單問是否提供刪除資料的方式時選「是」：隱私權政策寫了受理刪除的聯絡信箱，移除信箱時要一起改表單。

- 「廣告 ID」的聲明選擇不使用。Google Analytics 的 Google 信號與 Crashlytics 的記憶體快照 (heap dump) 收集都保持關閉：前者會收集帳號資訊，後者包含帳本的內容與使用者自己的金鑰。Crashlytics 在 Android 17 以上不管開關都會要求系統產生快照，App 啟動它之後立刻取消。
- 2023 年 11 月 13 日之後建立的個人開發者帳號，要先做 [封閉測試](https://support.google.com/googleplay/android-developer/answer/14151465)，至少 12 位測試者連續加入 14 天，才能申請上架到正式版。內部測試不算。

## 持續整合

`.github/workflows/ci.yml` 的 `android` job 在 Linux 執行建置版本的檢查、JVM 單元測試、Lint、截圖比對，以及 Debug 與未簽章的 Release 建置，檢查 AAB 沒有 AI 供應商的金鑰，也沒有依語言分割，並編譯 instrumented 測試與 `:optimized-test`。改到 `apps/android/`、`shared/` 或 `.github/` 的 Markdown 以外的檔案 (後端的部署流程 `backend-deploy.yml` 不算)，或 iOS 的字串目錄 `apps/ios/BuyLedger/Resources/Localizable.xcstrings` (單元測試比對兩個平台的文字) 時才執行 (由 `changes` job 判斷)，手動觸發時一律執行；不使用 repository secret。執行 instrumented 測試需要模擬器，只在本機跑。

Kotlin 的排版由 `kotlin-format` job 檢查，不在 `android` job 裡；本機在 `shared/` 執行 `./gradlew ktlintCheck` 檢查、`./gradlew ktlintFormat` 修正，範圍包含這個目錄。

## 排錯

| 現象 | 處理 |
| --- | --- |
| `SDK location not found` | 在訊息指出的目錄建立 `local.properties`，或設定 `ANDROID_HOME` |
| `checkBuildVersions` 顯示兩邊的版本不同 | 讓 `gradle/wrapper/` 與 `gradle/gradle-daemon-jvm.properties` 和 `shared/` 的同名檔案相同 |
| `checkReleaseModules` 顯示「release 不可以包含…」 | 把訊息指出的模組改成 `debugImplementation` 或 `androidTestImplementation`；是間接依賴時改的是帶進它的那一個 |
| `checkReleasePrivacy` 顯示不可以要求的權限或沒有關閉的設定 | 升級的函式庫改變了合併後的 manifest；在 `AndroidManifest.xml` 移除權限，或把設定寫回 `false` |
| `checkReleaseModules` 顯示「io.ktor 的函式庫要是同一個版本」 | 把 `shared/gradle/libs.versions.toml` 的 `ktor` 改成和 LKAIKit 使用的相同，或升級 LKAIKit |
| 模擬器的文字欄位不顯示螢幕鍵盤 | 裝置測試中途停止時，停用的輸入法沒有還原；再跑一次任何裝置測試，或執行 `adb shell ime reset` |
| `SourceRulesTest` 失敗 | 訊息寫著哪個檔案用了不該用的 API 與理由；只有確定那個檔案應該使用時，才加進 `guards/SourceRules.kt` 的清單。訊息列出掃描不到的檔案時，把程式移到 `src/main/kotlin/com/leoho/buyledger/`，規則才檢查得到 |
| 訊息指出依賴需要更高的 `compileSdk` | 依賴以更新的 SDK 編譯；提高 `gradle/app.versions.toml` 的 `androidCompileSdkMinor`，或改用相容的版本 |
