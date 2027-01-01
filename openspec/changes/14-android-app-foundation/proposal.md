## Why

KMP 遷移的 Phase 5 第一段：建立 Android App。Android 從空資料開始 (iOS 資料要等 3.0.0 之後的 App 內備份才能匯入)，直接用共用的模型、資料庫、平台能力介面與 Store，畫面用 Compose 與 LeoKit。本 change 在 `13` 合併進 feature branch、使用者確認過含它的 build 之後就能合併，趕在 iOS 3.0.0 送審之前 (使用者決定，2026-12-28，取代 2026-12-22 的「`13` archive 之後」)：iOS 的畫面都已改用共用 Store，共用的平台介面已經含 `13` 的改動；先把組裝、平台綁定、Store 的持有方式、資料庫毀損的處理、備份規則、CI 與發佈管道定下來，`15` 再大量做畫面。

上架順序由使用者決定 (2026-12-22)：iOS 先上架 3.0.0，Android 之後以 3.0.0 作為第一個正式版上架 (正式版的發佈不屬於 `14` 與 `15`)。`14` 與 `15` 一起合併進 `features/kmp-3.0.0`，依內容分成兩個 PR：`kmp/phase-5-shared` 是對共用模組與 iOS App 的改動，合併後重出 iOS 的 430；`kmp/phase-5-android` 是 Android App。feature branch 合併回 `main` 之後，才從 `main` 出 Android 的 build 並在模擬器確認，最後 archive。

資料安全條件：Android 是新安裝，沒有既有資料；資料庫毀損時不自動刪檔，也不讓毀損檔取代雲端的上一份備份。本 change 對共用模組的改動 (遺失照片的讀取與寫入、移開資料庫的共用函式) 隨 iOS 3.0.0 的 430 出貨，再由 431 取代：iOS 只有「有遺失照片的訂單可以存檔與合併並保留那一列、照片檢視加上說明文字」改變，和 `15` 的改動一起列在 `15` 的 `decisions.md`「429 與 430 的差異」，以 iOS 的單元測試、snapshot 與受影響的 UI 測試類別確認，安裝前依 `kmp-migration-governance` 做 Finder 備份。回退方式：Android 從內部測試軌移除該版本並解除安裝；共用模組的改動以 revert 該 PR 回退。

## What Changes

- 新平台目錄 `apps/android/`，第一件事是 `apps/android/CLAUDE.md` (技術棧硬規則與 gotcha)，接著 `README.md`。
- Gradle：`includeBuild("../../shared")` 組合建置；匯入 `shared/gradle/libs.versions.toml` 作為共用版本的唯一來源，App 專屬版本另放一個目錄；兩個 wrapper 的 Gradle 版本由守門任務比對；單一 `:app` 模組，minSdk 36；複查 `05` 定的 SQLite 3.32 語法上限沒有放寬。
- 依賴注入：在 `:bridge` 的 androidMain 實作兩個入口 (啟動、隔離環境) 與 `AndroidSharedEnvironment`，每個共用 Store 都經它建立；平台功能以 `AndroidPlatformBindings` 的具名參數交給 `:bridge`，`:app` 不依賴 Koin；Android 的 `Application` 呼叫 `startSharedKoin`，不另建模組清單；`Application.onCreate` 不開資料庫。
- 儲存位置：資料庫與照片都放在 `files/BuyLedger-shared/`，移開帳本時整個目錄一起改名。
- 平台綁定：每個平台能力都有 Android 綁定。名稱排序、錯誤紀錄、日曆來源與時區改變的通知直接實作，時區只有一個來源，畫面與統計一起更新；其他能力先綁回報不可用的實作 (集中在 `platform/unavailable/`)，`15` 逐一換成真的。少交一個能力就不能編譯。
- Store 與導覽：本 change 引入 Navigation 3，每個導覽元素以 `StoreViewModel` 持有一個 Store，同類型的兩個元素各自獨立，分頁的返回堆疊保留；Route 與 Screen 分開；以測試專用的目的地驗證。
- 離開畫面：還沒取走的輸出先取走再關閉 Store，交給 Coordinator 處理一次；進行中的寫入不取消、不等待；關閉後才失敗的寫入由 App 的根畫面顯示一個通知。
- 啟動：共用的 `AppSessionStore` 整個行程一份，Android 實作 `AppLaunchPreparer`。
- 資料庫毀損：啟動時先做完整性檢查，失敗時不改動檔案並顯示資料庫失敗畫面。確定毀損時說明原因，由使用者確認後把帳本目錄移開；打不開但沒有毀損時先提供重試。都不建議解除安裝，也不提系統備份。資料庫檔沒有內容但照片還在時也算毀損，不建立空的帳本。移開不需要先開啟資料庫，中斷後下次啟動會接著做完。
- 遺失照片：修改 `05` 的需求，讀取照片清單時列出每一列並標記遺失，沿用遺失照片的存檔與合併保留該列；iOS 的照片檢視說明檔案不在或已經毀損。
- LeoKit Compose：從 Maven Central 以釘選版本取得、不需憑證 (使用者決定，2026-12-22)，tokens 已對應到 Material 3 的 `ColorScheme` 與 `Typography` (0.3.0)。`MainActivity` 繼承 `AppCompatActivity`，語言跟著系統的個別 App 語言設定。
- `applicationId` 與 `namespace`：`com.leoho.buyledger` (使用者確認，2026-12-22)。
- `AppCoordinator` 第一版：依啟動階段選擇畫面，資料可以使用後進入客戶清單 (`09` 的 `CustomersStore`)。
- 備份與轉移 (系統的自動備份保留，App 的畫面不提它；使用者決定，2026-12-27)：雲端備份要求端對端加密 (使用者決定)，並排除照片目錄與移開的資料庫目錄，裝置直傳包含全部；明確宣告受限備份模式；自訂 `BackupAgent` 在備份前檢查資料庫，毀損時中止那次備份，正常時做 checkpoint，不留下備份的紀錄。以官方流程在最低支援版本與最新版的模擬器驗證；中止後 Google 雲端的上一份備份是否保留不測 (使用者決定)。
- Android 上的資料層驗證：instrumented 測試在系統 SQLite 上跑共用的資料層情境與 checksum 向量。
- CI：新增 Android job (單元測試、裝置測試只編譯、lint、debug 與不簽章的 release APK 與 AAB、release 不含 Debug 專用模組的檢查、wrapper 版本守門)，在 `apps/android/`、`shared/` 或 `.github/` 有 Markdown 以外的變動時執行 (後端的部署流程不算)，不需 repo secrets。
- 發佈：Google Play 內部測試軌；上傳金鑰不進 repo、CI 不簽章；build 只從 `main` 出，tag `android-v<版本>-b<versionCode>`；在模擬器確認並上傳後才 archive。
- 開工檢查：移開資料庫的共用函式、sheet 的 Store 持有、需要 Activity 的能力、資料層測試的位置、AAB 建置、文字輸入的寫法、幣別主檔的更新時機與 `:debug-support` 的 Android 支援，八項在動工前定案。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Capabilities

### New Capabilities

- `android-app`: Android App 的建置、依賴注入、儲存位置、平台綁定、時區、啟動階段與資料庫毀損或打不開的處理、Store 到 Compose 的持有方式與關閉後寫入失敗的通知
- `android-backup-and-transfer`: Android 的雲端備份與裝置直傳規則、受限模式、資料庫毀損時中止備份、還原後照片遺失時的行為

### Modified Capabilities

- `monorepo-layout`: `apps/android/` 不再是保留目錄
- `ci-guardrails`: 新增 Android 檢查，release 含有 Debug 專用的共用模組時失敗
- `kmp-migration-governance`: Android 測試 build 的來源、tag 與版本規則
- `leokit-adoption`: Android 以釘選版本、免憑證的方式取得 LeoKit，主題對應 Material 3
- `shared-ledger-database`: 照片檔不在時列出並標記遺失、不刪除照片紀錄，沿用遺失照片的寫入可以成功；開啟資料庫的結果分得出毀損、這次打不開與內容遺失
- `order-photo-attachments`: 編輯表單、合併的照片選擇與照片檢視對遺失的照片顯示佔位圖與說明

## Impact

- Affected specs: `android-app` (新)、`android-backup-and-transfer` (新)、`shared-ledger-database`、`order-photo-attachments`、`monorepo-layout`、`ci-guardrails`、`kmp-migration-governance`、`leokit-adoption`
- Affected code:
  - New: `apps/android/` (`CLAUDE.md`、`README.md`、`settings.gradle.kts`、`build.gradle.kts`、`gradle/app.versions.toml`、Gradle wrapper、`app/` 模組：`BuyLedgerApplication`、`MainActivity`、`platform/` (含 `AndroidLaunchPreparer`) 與 `platform/unavailable/` 的綁定、`ui/` 的 `AppCoordinator` 與客戶清單、`backup/LedgerBackupAgent.kt`、`res/xml/data_extraction_rules.xml`、`res/values/strings.xml`、`res/values-en/strings.xml` 與測試)
  - Modified: `shared/data/` (遺失照片、移開資料庫的共用函式、毀損與打不開的原因)、`shared/migration/` (`LedgerReset` 改用共用函式)、`shared/bridge/` (androidMain 的入口與 `AndroidSharedEnvironment`)、`shared/presentation/` (Android 的 `StoreRuntime`、幣別主檔的更新、前幾名客戶的名額)、`shared/debug-support/` (Android target)、`shared/build-logic/` (模組座標的 `group`)、`apps/ios/` (照片檢視的說明文字與 snapshot、客戶名單的名額改由共用模組提供、幣別主檔不再由 `AppSession` 要求更新)、`.github/workflows/ci.yml`、`apps/backend/scripts/` (CI 執行條件的測試)、`README.md`、`CLAUDE.md`、`shared/README.md`、`shared/CLAUDE.md`
  - 外部：Google Play Console 的 App 與內部測試軌 (使用者建立)
