KMP 遷移第 14 個 change (Phase 5 第一段)。和 `15` 一起在 iOS 3.0.0 送審之前合併進 `features/kmp-3.0.0`，分成 `kmp/phase-5-shared` (共用模組與 iOS App) 與 `kmp/phase-5-android` (Android App) 兩個 PR；feature branch 合併回 `main` 之後才出 Android 的 build。

**分工**：實作者為主對話；審查者規則同 `01` tasks 開頭，另加 `fable-arch-reviewer` (或 Herdr 架構審查終端) 審 Store 的持有方式、離開畫面時的輸出與寫入、平台綁定、資料庫毀損的處理與備份 agent。

**task 數超過 15 的理由**：開工檢查、`:bridge` 的 Android 入口與中止備份的實測各有自己的證據；發佈要等 feature branch 合併回 `main` 與使用者建立 Play Console 的 App，不能和 archive 合併。

**平行組**：
- 組 A：2.1 (`shared/data/`、`shared/migration/` 的 `LedgerReset.kt`) → 2.2 (`apps/ios/`)、3.3 (`shared/data/` 的裝置測試)；2.3 只改 `shared/bridge/`、`shared/build-logic/` 與 `shared/presentation/` 的 androidMain，可與 2.1、2.2 平行。
- 組 B：`apps/android/` 的 3.1 → 3.2 → 4.1 → 4.2 依序，因為 `app/build.gradle.kts` 與 `AndroidManifest.xml` 是熱點檔。
- 2.2 與 3.1 改的檔案不重疊，可以平行；4.3 只改 `.github/workflows/ci.yml` 與 `apps/backend/scripts/` 的測試，3.1 完成後可與 3.2 至 4.2 平行。

**提交與 PR**：開 PR 前由未參與實作的子代理以 `/code-review` 審完整 diff，動到架構時另由 `fable-arch-reviewer` 審查 (`kmp-migration-governance`「Every pull request of a phase branch is reviewed independently before it opens」)；審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；合併 PR 依 root `CLAUDE.md` 的條件由主對話進行，凍結期間要先取得使用者同意，併入 `main` 的 PR 由使用者合併 (「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

## 1. 開工閘門與決定

- [x] 1.1 核對 Phase 5 進場條件 (`kmp-migration-governance`)：`13` 的 PR 已合併進 `features/kmp-3.0.0`，使用者在實機確認過含它的第一個 build；`kmp/phase-5-android` 已併入 feature branch 目前的提交，並以 `git merge-base` 確認；確認 `:bridge` 有 Android target，commonMain 的 `sharedModules`、`capabilityModule`、`startSharedKoin`、`makeIsolatedKoin` 與每個 Store 的 `Koin.build<Feature>Store` 都存在，並列出 Store 的數量 (design 寫的是 19 個，不同時以實際清單更新 design 與 task)；確認寫回已移除 (`shared/` 找不到 `WriteBackPolicy`)。依 design「建置版本的單一來源與 Android 上的資料層驗證」複查 `05` 之後新增的 `.sq` 與 `.sqm` 只用 SQLite 3.32 的語法，SQLDelight 的 dialect 仍是 `05` 定的版本。`spectra validate 14-android-app-foundation` 通過，「目標需求找不到」的警告只剩還沒封存的 change (`13`) 新增的需求。驗證：紀錄列出 commit、分支來源、Store 清單、SQL 與 dialect 的複查結果、`validate` 輸出。
- [x] 1.2 [after: 1.1] (依賴理由：閘門依序) 依 design「LeoKit 的取得方式 (使用者決定)」與「LeoKit 的主題對應 Material 3」確認要釘選的 LeoKit 版本 (0.3.0 或之後的穩定版)：以 `GRADLE_USER_HOME` 指向空目錄 (沒有任何套件庫憑證) 用 Gradle 解析 `io.github.leoho0722:leokit` 的該版本成功；讀該版本的 `LKTheme.kt`，確認 `MaterialTheme` 帶入 LeoKit 對應的 `ColorScheme` 與 `Typography`。`applicationId` 用使用者在 2026-12-22 確認的 `com.leoho.buyledger`。驗證：紀錄寫明座標、版本、`LKTheme.kt` 的對應段落與解析輸出。
  - spectra-exclude: leokit-adoption / Building from a clean environment | 建置的行為，測試程式觀察不到；以空的 `GRADLE_USER_HOME` 建置並把輸出寫進紀錄
- [x] 1.3 [after: 1.1] (閘門通過才開工) 開工前先處理的審查項目：八項都定案並以 `/spectra-ingest` 改 design、spec 與 tasks 後，才進 2.1 與 2.3。驗證：每一項的完成條件成立，`spectra validate` 通過，紀錄逐項寫明採用的方案與未採用的理由。
  - **移開資料庫的共用函式** (design「資料庫毀損不自動刪除」)。問題：「關閉連線 → 把資料庫目錄改名 → 建立空的資料庫」在 iOS 由 `LedgerReset` 組合，它在只有 iOS target 的 `:migration`；Android 在 `:app` 另寫一份時，兩邊對中斷的處理可能不同。限制：使用者選移開時資料庫已經打不開，流程不可以要求先開啟、也不讀取舊的資料庫。建議：依 design 的移開流程，把改名與建立放進 `:data` 的 commonMain，由 `LedgerReset` 與 `AndroidLaunchPreparer` 共用。完成條件：共用函式的簽章與兩邊的呼叫者寫進 design；測試的清單涵蓋「記下目標後、改名前」與「改名後、建立前」兩處中斷後重新啟動，而且資料庫檔的檔頭毀損時也能移開。3.0.0 不提供匯出移開的帳本 (使用者決定，2026-12-27)。
  - **呈現項目 (sheet、dialog) 的 Store 由誰持有** (design「Store 的持有方式與 Navigation 3」)。問題：design 只定義返回堆疊 entry 的 `StoreViewModel`。訂單編輯、合併、AI 摘要與篩選在 iOS 都是呈現項目；Android 若把 sheet 放在返回堆疊之外，就沒有自己的 `ViewModelStoreOwner` 與 `SavedStateHandle`，關閉時取走輸出再 `close()` 一次、返回手勢與 `15` 的草稿還原都沒有依據。另外，單一 `NavDisplay` 加 `entryDecorators` 時，切換分頁可能讓其他分頁的 entry 被當成移除而清掉 ViewModel (官方的多堆疊範例是每個分頁各自呼叫 `rememberDecoratedNavEntries`)。建議：呈現項目一律是返回堆疊的 entry，以 scene strategy 顯示成 sheet 或 dialog，關閉後寫入失敗的通知也以「最上層是不是呈現項目」判斷要不要等待；每個分頁各自裝飾自己的 entry；測試目的地加一個 sheet。完成條件：design 定案，`android-app` 的「A screen holds its shared store across configuration changes」補上 sheet 的情境，3.2 的 UI 測試涵蓋 sheet 的旋轉、返回手勢關閉時的輸出，以及切換分頁後 Store 仍在。
  - **需要 Activity 的能力沒有橋接** (design「平台綁定：每個能力先綁一個實作，不能提供的回報不可用」)。問題：綁定是 App 範圍的 Koin 物件，由共用 Store 的副作用呼叫；`BiometricPrompt` 需要 `FragmentActivity`，執行期權限需要 Activity 的 launcher。旋轉時 Activity 重建，等待中的請求要接到新的 Activity。這兩個能力在本 change 都綁成不可用，放法沒有驗到，`15` 才會撞上。建議：定義 `:app` 的 Activity 橋接 (`MainActivity` 註冊與解除，綁定經它取得目前的 Activity 與 launcher，等待中的請求跨重建保留)。完成條件：design 寫明介面與生命週期，並以一個測試用能力驗證旋轉中的請求只回報一次、Activity 真正結束時回報取消。
  - **3.3 的測試拿不到共用的情境程式** (design「建置版本的單一來源與 Android 上的資料層驗證」)。問題：`repository-scenarios` 與 checksum 向量的執行程式在 `:data` 的 commonTest (讀取對照檔的程式在 `shared/parity-support/`)，`:app` 的 androidTest 引用不到。建議：把 3.3 放在 `:data` 的 Android device test，或抽成測試支援模組 (要同步 `02` 的模組分層表與 `checkModuleLayers`)。完成條件：選定一種並改寫 3.3 的位置與指令，不複製情境程式。
  - **CI 只建 APK，上傳的是 AAB** (design「CI 加不簽章的 release 建置」)。問題：Google Play 上傳的產物由 `bundleRelease` 產生，第一次建置會落在發佈當天。建議：CI 的 `android` job 加 `:app:checkPlayBundle` (先建出不簽章的 AAB 再檢查內容)，發佈時的簽章建置用同一個任務。完成條件：design、`ci-guardrails` 的 delta 與 4.3 寫明 CI 建置 AAB，並確認增加的時間可接受。
  - **文字輸入欄位的寫法沒有驗到** (design「Store 的持有方式與 Navigation 3」)。問題：試點的客戶清單沒有輸入。Android 官方文件 (「Migrate to state-based text fields」) 指出以 `StateFlow` 驅動 `value` 與 `onValueChange` 的文字欄會有不同步的問題，`collectAsStateWithLifecycle()` 又多一次派送，注音的組字過程最容易受影響；`15` 有大量表單。建議：androidTest 加一個有文字輸入的測試目的地，比較「`TextFieldState` 加 `snapshotFlow` 送意圖」與「ViewModel 在 `send` 之後同步讀回狀態」兩種寫法。完成條件：以注音輸入法逐字輸入、刪除與選字都不掉字、不跳游標，選定的寫法寫進 design 與 `apps/android/CLAUDE.md`，`15` 照用。
  - **幣別主檔的更新時機** (`12` 交接)。問題：每週更新一次的觸發寫在 iOS 的 `AppSession`，Android 要另外寫一份，兩邊的時機會不同。建議：移到 `AppSessionStore`，在主內容可以使用之後要求。完成條件：`AppSessionLaunchTest` 涵蓋主內容可以使用後要求一次、更新失敗不影響主內容；iOS 的 `AppSession` 不再要求。
  - **`:debug-support` 只支援 iOS** (`12` 交接)。問題：UI 測試的種子放在這個模組，Android 的 `androidTestImplementation` 需要 Android target。完成條件：模組加上 Android target，`checkModuleLayers` 與 `kmp-shared-module` 的模組表一致，release 變體的相依清單沒有它。

## 2. 共用模組

- [x] 2.1 [after: 1.3] (依賴理由：共用函式的簽章要先定案) 依 design「遺失照片的完整切片」與「資料庫毀損不自動刪除」修改 `:data`：
  - `OrderRepository.fetchOrderPhotos` 列出每一列並標記遺失，讀取遺失照片的檔案回報失敗；`PhotoFiles.write` 對有列引用的沿用照片不要求檔案存在；`cleanUpPhotos()` 的規則不變。
  - 把「改名與建立空的資料庫」做成 commonMain 的共用函式，標註 `@LedgerLifecycleApi`，`:migration` 的 `LedgerReset` 改用它，行為不變。
  - `openExisting` 分出「毀損」、「這次打不開」與「內容遺失」，另加分得出「毀損」和「沒有檢查完」的 `checkIntegrity()`；iOS 使用的 `quickCheck()` 行為不變。
  - 讓 spec「Reading a photo whose file is missing fails without partial results」(MODIFIED) 與「One handle owns the database connection and can be closed and reopened」(MODIFIED) 成立。
  - 驗證：Kotlin 測試涵蓋前一條的五個情境與後一條的十個情境 (Android host 與 iOS 模擬器兩個 target)；共用函式的測試涵蓋檔頭毀損的資料庫與兩處中斷後重做；`LedgerReset` 既有的測試、`repository-scenarios` 與 `checkModuleLayers` 照常通過。
- [x] 2.2 [after: 2.1] (依賴理由：存檔保留遺失的照片由 2.1 提供) 依 design「遺失照片的完整切片」在 iOS 的照片檢視加上說明文字 (檔案不在這台裝置或已經毀損)，訂單編輯與合併照片選擇的佔位圖示不變。讓 spec「A photo whose file is missing is shown as a placeholder」成立。驗證：iOS snapshot 涵蓋照片檢視的說明文字 (淺色、深色)；iOS 單元測試以隔離環境建立一筆有兩張照片的訂單、刪除第二張的檔案，經共用的訂單編輯 Store 加一張照片後存檔成功且第二張仍在清單，刪除第二張後存檔成功，剩下的一張沒有遺失；iOS 單元測試全集除了已決定不處理的 issue #19 之外 0 失敗。
- [x] 2.3 [after: 1.3] (依賴理由：開工檢查先完成；只改 `shared/bridge/`、`shared/build-logic/` 與 `shared/presentation/` 的 androidMain，不等 2.1) 依 design「組裝根改用 `:bridge` 的 `startSharedKoin`」：
  - 在 `:bridge` 的 androidMain 實作兩個入口 `startSharedKoin(context, configuration, bindings)` 與 `makeSharedEnvironment(context, configuration, bindings)`，平台功能以 `AndroidPlatformBindings` 的具名參數傳入；兩者都加入 `capabilityModule()` 與 `internal` 的 `androidPlatformModule(context, bindings)`，後者註冊 `AndroidDriverFactory`、每個平台能力與 `StoreRuntime` (`createdAtStart`，由 `:presentation` androidMain 的 `makeStoreRuntime` 建立)。
  - 實作 `AndroidSharedEnvironment` (每個 Store 的 `make<Feature>Store`、`databaseHandle()`、`waitForCommits()`、`close()`) 與 `appSharedEnvironment()`；兩個平台的 `close()` 都呼叫 commonMain 的 `closeSharedObjects()`。
  - androidMain 以 `api(...)` 依賴 `:app` 要用的共用模組；`buyledger.shared-module` 外掛加上 `group`。
  - 讓 spec「Both platforms start the shared modules from one module list」的共用部分與「Dependency graphs are verified before they run」(MODIFIED) 成立。
  - 驗證：`:bridge` 的 Android host 測試以 `makeIsolatedKoin` 建立兩個不同資料庫目錄的環境並確認互不影響，`close()` 等到進行中的寫入結束才返回，呼叫端被取消時也會關閉；以正式的 `androidPlatformModule` 呼叫每個 `make<Feature>Store` 各一次，拿掉一個註冊時失敗並指出型別；`./gradlew :bridge:checkSwiftInterface` 通過，本 change 的部分只多出客戶名單的 `topCustomerLimit` 與 `topCustomers` (其他差異屬於 `15` 的 2.1)，commonMain 的組合函式仍是 `internal`；iOS 的 `SharedBridgeTests` 0 失敗。

## 3. Android 專案

- [x] 3.1 [after: 1.2, 2.1, 2.3] (依賴理由：需要 LeoKit 座標、2.1 的共用函式與 2.3 的入口) 依 design「建置版本的單一來源與 Android 上的資料層驗證」、「組裝根改用 `:bridge` 的 `startSharedKoin`」與「平台綁定：每個能力先綁一個實作，不能提供的回報不可用」：
  - spectra-exclude: android-app / A capability that is not provided yet | 只在還有能力沒有實作時成立；`15` 換成正式的實作，並以自己的規格取代這個情境
  - spectra-exclude: android-app / A platform capability is not supplied | 編譯期的保證：四組平台綁定的欄位都沒有預設值，少交一個能力時 `:app` 不能編譯
  - 先寫 `apps/android/CLAUDE.md`，再建 Gradle 專案 (組合建置、匯入共用版本目錄、`gradle/app.versions.toml`、wrapper 與版本守門任務)。新增的函式庫版本以 Context7 查官方文件決定。
  - `BuyLedgerApplication.onCreate` 只呼叫 `startSharedKoin`；資料庫與照片的路徑集中在一個型別，App 自己的其他檔案集中在 `AppDirectories`。
  - `makePlatformBindings(context, activityBridge, directories, timeZone)` 組成綁定表的全部能力：`IcuNameCollator`、`StoreFaultReporter`、`LedgerCalendarSource` 與時區改變的 `AppEnvironmentEvents` 直接實作，其餘放 `platform/unavailable/` (`15` 換成正式的實作後刪除)。時區只由 `DeviceTimeZone` 讀取，`:app` 不依賴 Koin。
  - 讓 spec「Both platforms start the shared modules from one module list」、「Android keeps the ledger in app-private storage」的位置部分、「Names are ordered with locale-aware numeric collation on Android」與「Android consumes LeoKit as a pinned artifact without credentials」的建置部分成立。
  - 驗證：乾淨環境 `./gradlew :app:assembleDebug :app:assembleRelease` 成功；`AndroidPlatformBindings` 的參數都沒有預設值，紀錄少交一個能力時編譯失敗；`:app` 的 `SourceRulesTest` 確認正式程式沒有直接使用 Koin 與 `@SharedTestingApi`；回報不可用的匯率綁定的 JVM 測試 (`15` 換成正式的實作後刪除；沒有設定主機時的行為由 `BackendClientTest` 涵蓋)；instrumented 測試以正式的綁定把每個 Store 各建立並關閉一次；`IcuNameCollatorTest` (instrumented) 對三份對照檔出現的名稱與只差大小寫的情境通過；兩個 wrapper 版本不同時守門任務失敗。
- [x] 3.2 [after: 3.1] (依賴理由：同一個 `:app` 模組與熱點檔) 依 design「Store 的持有方式與 Navigation 3」、「AppCoordinator 第一版：Navigation 3、`AppCompatActivity` 與啟動階段」與「資料庫毀損不自動刪除」：
  - Navigation 3 的 `NavDisplay` (兩個 entry decorator)、可序列化的返回堆疊 key 與 `Destination` 的對應、`StoreViewModel` (`onCleared()` 依序取走輸出、關閉、處理輸出)、`AppCoordinator` 與分頁的返回堆疊、`MainActivity` (`AppCompatActivity`)。
  - `AndroidLaunchPreparer` (開啟、完整性檢查、清理照片、可重做的移開流程) 與行程層級的 `AppSessionStore`，以 `ProcessLifecycleOwner` 回報前景狀態。
  - 啟動階段的畫面 (準備中、資料庫失敗的說明與依原因決定的選項、移開的確認)、關閉後寫入失敗的通知、客戶清單 (LeoKit 元件、空狀態)，以及 androidTest 專用的測試目的地與測試 reducer。
  - 讓 spec「A screen holds its shared store across configuration changes」、「One session store of the process decides what the app shows」、「A write that fails after its screen was closed is reported once」、「A corrupted ledger database is never deleted automatically」與「The Android app uses one time zone for dates and for shared calculations」成立，並讓 LeoKit 深色模式的兩個情境成立。
  - 驗證：Compose UI 測試 (模擬器) 涵蓋上述 spec 的每個情境，資料庫毀損以覆寫檔頭、毀損一頁、截斷與 0 位元組但照片還在四種檔案各測一次，系統打不開檔案時重試成功與再次失敗各測一次，移開的兩處中斷各測一次；`SourceRulesTest` 確認只有 `AndroidLaunchPreparer` 使用 `LedgerLifecycleApi`；Lint 0 錯誤；UI automation 截圖 (淺色、深色、資料庫失敗畫面、寫入失敗的通知) 寫進紀錄。
- [x] 3.3 [after: 2.1] (依賴理由：同樣改到 `:data`) 依 design「建置版本的單一來源與 Android 上的資料層驗證」在 `:data` 新增 Android device test (`./gradlew :data:connectedAndroidDeviceTest`)：在系統 SQLite 上跑 `repository-scenarios`、checksum 黃金向量與照片檔案操作。驗證：API 31 與最新版的模擬器各跑一次全部通過，結果與 JDBC 的 host 測試相同，並讀回 `journal_mode` 與 `synchronous` 的設定 (輸出寫進紀錄)。

## 4. 備份、CI 與發佈

- [x] 4.1 [after: 3.2] (依賴理由：`AndroidManifest.xml` 熱點檔，且需要 3.2 的啟動流程) 依 design「備份：受限模式、加密與毀損時中止」新增 `data_extraction_rules.xml` (雲端備份要求加密並排除 `BuyLedger-shared/OrderPhotos/` 與 `LedgerMovedAside/`)、受限模式的 manifest 屬性、`LedgerBackupAgent` (`fullBackupOnly`、不帶預設毀損處理的 `quick_check` 與 checkpoint、毀損時拋出例外中止備份，不留下紀錄)，並在 `apps/android/CLAUDE.md` 加「`Application.onCreate` 不得開啟資料庫或觸發照片清理」。讓 spec「Cloud backup excludes order photos and device transfer includes them」與「The database file in a backup is complete」成立。驗證：agent 的 instrumented 測試以覆寫檔頭、毀損一頁、截斷、0 位元組與版本 0 五種檔案確認拋出例外、沒有交出檔案且資料庫檔的 SHA-256 不變，以沒有資料庫檔的安裝確認不中止；備份期間開啟 App 時 `MainActivity` 結束自己而且沒有閃退；API 31 與最新版的模擬器各以官方雲端備份流程 (加密參數) 備份與重裝還原、以直傳傳輸備份並指定資料組還原來模擬直傳，資料表內容、照片目錄、照片的遺失標記與 SHA-256 符合 spec (指令輸出寫進紀錄)。
  - spectra-exclude: android-backup-and-transfer / Backing up after a database was moved aside | 由系統的備份服務執行，自動測試觸發不了；以官方的 `test_cloud_backup.sh` 在兩個版本的模擬器確認，前後的 SHA-256 寫進紀錄
  - spectra-exclude: android-backup-and-transfer / Restoring from the cloud backup | 還原在重新安裝時由系統執行；以官方的 `test_cloud_backup.sh` 在兩個版本的模擬器確認
  - spectra-exclude: android-backup-and-transfer / Device-to-device transfer | 直傳由系統執行；以直傳傳輸備份、指定資料組還原，在兩個版本的模擬器比對全部檔案
- [x] 4.2 [after: 4.1] (依賴理由：量測的是 4.1 完成的 agent) 依 design「備份：受限模式、加密與毀損時中止」實測毀損時中止備份的結果：先完成一次好的雲端備份，再毀損資料庫並觸發備份，解除安裝後重裝，記錄還原到的是上一份好的帳本、毀損檔還是沒有資料；以本機傳輸做一次，並另做一次毀損時的裝置直傳，記錄新裝置得到什麼。Google Play 服務的傳輸不測 (使用者決定 (2027-01-01)，見 `decisions.md`「Google 雲端的中止備份不測」)。驗證：API 31 與最新版模擬器的指令輸出與還原後資料表內容的雜湊寫進紀錄；直傳後新裝置沒有任何檔案時，在 `decisions.md` 記錄並告知使用者。
- [x] 4.3 [after: 3.1] (依賴理由：需要 Gradle 專案與版本守門任務) 依 design「CI 加不簽章的 release 建置」在 `ci.yml` 的 `changes` job 加上 `report android apps/android shared .github "$backend_only"` (`15` 再加上 iOS 的字串目錄) 與對應的輸出，並在 `TestChangedFilesDecideWhichTestsRun` 補上 Android 的預期結果，同時讓它檢查 `changes` job 的 `outputs` 對應 (漏掉時 job 永遠被略過)，並讓測試執行 git 時清掉 `GIT_DIR`、`GIT_WORK_TREE` 與 `GIT_INDEX_FILE`，並新增依它判斷的 `android` job (指令見 design，含裝置測試的編譯、release 模組檢查與不簽章的 AAB)；`shared-tests` job 加上 `:data:compileAndroidDeviceTest`。讓 spec「Android checks run when the Android app or the shared modules change」成立。驗證：本 change 的 PR 上 job 執行並通過；以目標是本分支的暫時 PR 確認只改 `apps/ios/` 的 Swift 檔與只改 `apps/android/README.md` 時 job 都是 skipped，改一個 wrapper 版本時 job 失敗並列出兩個版本；三次執行的連結寫進紀錄，暫時的 PR 關閉、分支刪除。
  - spectra-exclude: ci-guardrails / Different Gradle wrapper versions | 由建置工作 `checkBuildVersions` 檢查並在 CI 執行；以暫時改版本的方式確認會失敗，不留在測試裡
  - spectra-exclude: ci-guardrails / A debug-only module reaches the release build | 由建置工作 `checkReleaseModules` 檢查，release 建置一定會先執行它；以暫時加入依賴的方式確認會失敗，不留在測試裡
- [x] 4.4 [after: 4.2, 4.3] (依賴理由：文件要描述最終的結構與流程) 更新文件：`apps/android/README.md` (技術棧、開發環境、四層測試、建置與測試指令、備份測試流程、發佈流程)、root `README.md` (專案結構含 `apps/android/`、遷移進度)、root `CLAUDE.md` (若有跨平台規則變動)、`shared/README.md` 與 `shared/CLAUDE.md` (Android 的組裝與入口、遺失照片、`@LedgerLifecycleApi` 的使用者與移開的共用函式)。讓 spec「Deployable units are rooted under apps/」與「Reserved future directories are documented, not stubbed」(MODIFIED) 成立。依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：主對話內容審查；`ls apps` 只有 `android`、`backend`、`ios` 與 `website`。
  - spectra-exclude: monorepo-layout / Reading the layout contract | 文件的內容，由審查確認
  - spectra-exclude: monorepo-layout / No placeholder directories on disk | 目錄的規定，以 `ls apps shared` 與審查確認
  - spectra-exclude: monorepo-layout / Locating the Apple project after restructure | 目錄的規定，本 change 沒有改變；iOS 的 CI 以這個路徑建置
  - spectra-exclude: monorepo-layout / iOS and iPadOS both build after relocation | 建置的結果，本 change 沒有改變；由 iOS 的 CI 確認
  - spectra-exclude: monorepo-layout / Locating the backend service | 目錄的規定，本 change 沒有改變；後端的 CI 以這個路徑建置與測試
  - spectra-exclude: monorepo-layout / Locating the website | 目錄的規定，以 `ls apps` 與審查確認
- [x] 4.5 [after: 4.4] (依賴理由：回歸跑在全部改動之後) 主對話依序跑 `cd shared && ./gradlew check`、`cd apps/android && ./gradlew :app:testDebugUnitTest :app:lintDebug :app:assembleRelease`、instrumented 與 Compose UI 測試 (模擬器)、iOS 單元測試與 snapshot (程式和已經通過的提交相同，或之後只有排版與改名時，採用那次的結果)，以及受影響的 iOS UI 測試類別 (`PhotoViewerUITests`、`MergeFlowUITests`，加上這次改到的其他畫面的類別；不跑全集)。裝置測試全部執行過一次之後，每次修改只重跑受影響的類別 (`decisions.md`「任務的勾選」)。驗證：除了已決定不處理的 issue #19 之外 0 失敗，而且執行數大於 0；紀錄列出執行的 UI 測試類別與選擇的理由。
- [x] 4.6 [after: 4.5] (依賴理由：審查最終 diff) 審查本 change 的整體 diff (分工見本檔開頭，含架構審查)。驗證：審查結果與取捨寫進紀錄。
- [ ] 4.7 [after: 4.6] (依賴理由：審查後才能發佈) 依 design「發佈與分支銜接」：審查通過後直接提交、推送並開兩個 PR，目標都是 `features/kmp-3.0.0`：先 `kmp/phase-5-shared` (共用模組與 iOS App 的改動、iOS 的 build 號)，再 `kmp/phase-5-android` (Android App)；開之前先併入 feature branch 的最新提交，CI 通過並經使用者同意後合併，這一步不 archive；feature branch 合併回 `main` 之後，使用者建立 Play Console 的 App 與內部測試軌、啟用 Play App Signing；主對話從 `main` 以本機上傳金鑰建出 release (`versionName` 3.0.0、`versionCode` 1，版號在 `kmp/phase-5-android` 的 PR 內設定)，先在模擬器做一次啟動冒煙測試，使用者確認後上傳並標 `android-v3.0.0-b1`。讓 spec「Android test builds come only from the integration branch」成立。驗證：冒煙測試截圖；Play Console 的內部測試軌列出這個版本 (使用者回報)；手機上的安裝略過，見 `decisions.md`「略過 Android 實機驗證」；`git tag --points-at` 列出 tag；`git ls-files | grep -i "\.jks\|\.keystore"` 沒有結果。上傳或冒煙測試不通過時，在 `kmp/phase-5-fix-<m>` 修正、`versionCode` 加 1 後重做本 task。
  - spectra-exclude: kmp-migration-governance / Uploading the first Android build | 發佈流程的規定，由 tag 所在的提交與版號確認
  - spectra-exclude: kmp-migration-governance / Looking for signing material in the repository | 儲存庫內容的規定，以 `git ls-files` 確認沒有金鑰庫，密碼只在使用者自己的 Gradle 設定
- [ ] 4.8 [after: 4.7] (依賴理由：依固定收尾順序，build 確認後才 archive) 4.7 的 build 在模擬器確認並上傳之後 (略過手機上的確認，見 `decisions.md`「略過 Android 實機驗證」)，在 `main` 切出的短命分支 archive 本 change 並開 PR，由使用者合併，並更新 root `README.md` 的遷移進度。`13` 要先封存，delta 才找得到目標需求。驗證：PR 的 CI 通過並合併；`spectra validate --all` 沒有新的警告。
