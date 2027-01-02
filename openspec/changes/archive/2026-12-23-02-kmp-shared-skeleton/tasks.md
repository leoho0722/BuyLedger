KMP 遷移第 2 個 change (Phase 1 第一段)。工作分支 `kmp/phase-1-shared-foundation`；Phase 1 的 `02`、`03`、`04` 依序進行，前一個的 PR 未合併時從它的分支切出，`04` 合併後才出 2.6.0。

**分工**：實作者為主對話；審查者依 `01-kmp-migration-baseline` tasks 開頭的規則挑選 (Herdr 審查終端優先，否則 `opus-xhigh-reviewer` 與 `fable-arch-reviewer` 子代理)，主對話同時審查。

**平行組**：組 A (2.x，只改 `shared/`)、組 B (4.1，只改 `.github/workflows/ci.yml`) 可以平行；3.x 改 `apps/ios/`，3.1 依賴 2.3 的 `:bridge`、3.2 依賴 2.4 的介面摘要；4.2 文件在 3.3 之後 (要寫入量測結果)。守門測試執行時會讀原始碼，跑測試期間不改檔。

**提交與 PR**：開 PR 前由未參與實作的子代理以 `/code-review` 審完整 diff，動到架構時另由 `fable-arch-reviewer` 審查 (`kmp-migration-governance`「Every pull request of a phase branch is reviewed independently before it opens」)；審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；合併 PR 由使用者進行 (「Decisions made on the user's behalf are recorded for later review」)。代選的決定寫進本目錄的 `decisions.md`。

## 1. 開工閘門

- [x] 1.1 核對前提並記錄：`01-kmp-migration-baseline` 已 archive，PR 已開而且 CI 通過，公式捨入與 `upload-testflight.sh` 的分支與 `shared` 檢查都在它的分支上；依 design「下一個 change 不等前一個 PR 合併」與 spec「Migration work flows through one feature branch and per-phase branches」自 `kmp/phase-0-baseline` 切出 `kmp/phase-1-shared-foundation` (合併、刪除分支與 `01` 的 task 6.4 改在 5.4 確認)；以 Context7 查定版本並寫進紀錄：Kotlin 2.5.x 最新修補版、Android Gradle Plugin 與 KMP Android library plugin、Koin、`kotlin-multiplatform-bignum`、kotlinx-coroutines，以及 Swift Export 直接整合的 Run Script 設定、`configure` 的 `HIDDEN` 與 `moduleName` 寫法、JDK 版本需求。另以一個只含空 `:bridge` 的暫時專案 (放 scratchpad，不進 repo) 在終端機執行 `generateReleaseSwiftPackage`，確認它不需要 Xcode 的環境變數、產物裡找得到 Swift 介面檔。驗證：紀錄列出每個版本與查詢來源、`generateReleaseSwiftPackage` 的執行結果與產物路徑；`git branch --show-current` 為 `kmp/phase-1-shared-foundation`。

## 2. 共用 Gradle build

- [x] 2.1 [after: 1.1] (要在 phase branch 上改) 建立 `shared/CLAUDE.md` (新區域動工第一件事)：寫入本系列已定的硬規則 (Kotlin 版本釘死到修補版、時間與識別碼一律注入、Koin 型別不出現在 Swift、對 Swift 公開的只有 `:bridge` 的公開 API 與它提到的宣告且介面規則一體適用、`:domain`／`:network`／第三方套件設為 `HIDDEN`、`BigDecimal` 不跨到 Swift、每個產生的 Swift 模組以 `BuyLedgerShared` 開頭命名、模組分層表與新增模組時同步改 `checkModuleLayers` 與規格、套件根 `com.leoho.buyledger.shared`、介面摘要隨 `:bridge` 與走得到的宣告一起提交)，並指向 `shared/README.md` 的建置指令。驗證：主對話內容審查；root `CLAUDE.md` 的「新平台動工第一件事」條目不需改動 (`shared/` 不是平台，但比照辦理，在紀錄說明)。
- [x] 2.2 [after: 2.1] (`shared/CLAUDE.md` 的規則先定) 依 design「shared 是獨立的 Gradle build」、「模組分層與依賴表」與「套件根與 Swift 模組名」建立 `shared/settings.gradle.kts`、`build.gradle.kts`、`build-logic/` (`buyledger.shared-module` convention plugin、`checkModuleLayers` 與它的單元測試)、wrapper 與 `gradle/libs.versions.toml`，以及 `:core-model` 模組 (target：`iosArm64`、`iosSimulatorArm64`、Android library)。`:core-model` 依 design「正規化十進位字串的 Kotlin 實作」提供 `CanonicalDecimal.format`／`parse`，並依 design「注入的時間與識別碼」宣告 `IdGenerator` 介面。讓 spec「Shared Kotlin code is a standalone Gradle build under shared」與「Shared code reads time and identifiers only through injected abstractions」成立。驗證：`commonTest` 的 `CanonicalDecimalTest` 以 `01` 的範例表與 `1,5` → `null` 斷言；`cd shared && ./gradlew :core-model:check checkModuleLayers` 成功；repo 根目錄 `ls` 沒有 Gradle 檔。
- [x] 2.3 [after: 2.2] (`:bridge` 依賴 `:core-model`) 依 design「Koin 的組裝與 Swift 入口」建立 `:bridge` 模組：`commonMain` 的 `coreModule` (綁定 `Clock.System` 與 `IdGenerator` 正式實作) 與 `startSharedKoin(platformModules:)`；`iosMain` 的 `initKoin()` (第二次呼叫回傳失敗結果)、`sharedClock()`、`makeSharedEnvironment(clockEpochMillis:)` 與 `SharedEnvironment`、`normalizeDecimalString(value:)`；以 `implementation` 依賴 `:core-model` (不設 `HIDDEN`，公開 API 沒有提到它就不會匯出)；Swift Export 同時宣告 `xcodeIntegration()` 與 `swiftPackageIntegration()`，設定 `moduleName = "BuyLedgerShared"`，兩種整合方式都把第三方套件設為 `HIDDEN` (`kotlinx-coroutines` 除外)；`startSharedKoin` 與模組清單為 `internal`。讓 spec「Dependency graphs are verified before they run」在 Kotlin 端成立。驗證：Android host 測試 `CoreModuleVerifyTest` 呼叫 `verify()` 通過，暫時移除 `Clock` 綁定時失敗 (變異驗證後還原並比對檔案雜湊)；`iosSimulatorArm64Test` 的 `SharedEntryPointsTest` 斷言第二次 `initKoin()` 回傳失敗結果、兩個以不同固定時間建立的 `SharedEnvironment` 各自回傳自己的時間；暫時讓 `:core-model` 依賴 `:bridge` 時 `checkModuleLayers` 失敗並指出該依賴，還原後通過；`./gradlew :bridge:check` 成功。
- [x] 2.4 [after: 2.3] (讀 2.3 產生的 Swift 介面) 依 design「只有 :bridge 對 Swift 可見」在 `:bridge` 加入 `checkSwiftInterface`：先執行 `generateReleaseSwiftPackage` (不帶 Debug 專用的 Gradle 屬性)，讀每一個產生的 Swift 模組的介面檔，共用模組出現 `BigDecimal`、`StateFlow` 或泛型佔位型別，或產生了第三方套件的模組時失敗並指出模組，再比對提交的 `shared/bridge/api/BuyLedgerShared.swift-api.txt` (依 Swift 模組分段)；加一個重新產生摘要的任務 (例如 `updateSwiftInterface`)。讓 spec「Only the bridge module is visible to Swift」成立。驗證：在沒有 Xcode 環境變數的終端機產生並提交摘要後 `checkSwiftInterface` 通過；摘要中沒有 `:core-model` 的 `CanonicalDecimal`；暫時在 `:bridge` 加一個回傳 `BigDecimal` 的 public 函式時失敗並指出宣告，暫時在 `:core-model` 加一個帶 `BigDecimal` 屬性的類別並由 `:bridge` 的公開函式回傳時同樣失敗並指出該模組，暫時公開一個回傳 Koin 型別的函式時失敗並指出該套件，都還原後通過；暫時改一個 `:bridge` 函式名稱時因摘要不同而失敗。

## 3. iOS 接入

- [x] 3.1 [after: 2.3] (要有 `:bridge` 才能整合) 依 design「Swift Export 經 Run Script 直接整合」在 `apps/ios/BuyLedger.xcodeproj/project.xcproj` 的 App target 於 compile-sources 之前加入「Run Script: Embed Kotlin Swift Export」(不設 input／output 清單，呼叫 `apps/ios/scripts/embed-kotlin-shared.sh`)，App target 的 `ENABLE_USER_SCRIPT_SANDBOXING` 設為 `NO`；腳本找不到 JDK 25 時印出指向 `shared/README.md` 的訊息並以非 0 結束。讓 spec「Every iOS build embeds the Swift Export output of the shared build」成立。驗證：`mobilebuildmcp simulator build` (iPhone 17、iOS 27.2) 成功且 log 含 `embedSwiftExportForXcode`；連續兩次建置第二次 Gradle 任務為 up-to-date；以 `JAVA_HOME` 指向不存在路徑建置時失敗訊息含 `shared/README.md`；在沒有設定 `ANDROID_HOME` 的 shell 建置一次，確認成功；建置後 `git status --short` 確認 `Package.resolved` 沒有被刪除。
- [x] 3.2 [after: 2.4, 3.1] (2.4：測試依介面摘要逐一呼叫取用函式；3.1：要先能建置) `BuyLedgerApp.init` 在建立 SwiftData 容器之前呼叫 `initKoin()`；新增 `apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift`：共用 setup 只初始化一次全域容器、逐一呼叫介面摘要列出的取用函式、以 `makeSharedEnvironment` 建立兩個不同時間的環境並斷言互不影響、以 `01` 的範例表比對 `normalizeDecimalString(value:)` 與 Swift 端轉換、第二次 `initKoin()` 回傳失敗。讓 spec「Swift reaches the dependency container only through non-generic entry functions」與「The Kotlin decimal normalisation matches the Swift conversion」成立。驗證：`SharedBridgeTests` 0 失敗且執行數大於 0；`grep -rnE '\bKoin|get<' apps/ios --include='*.swift'` 只出現在註解或沒有結果；以 `nm` 檢查測試 bundle 沒有 Kotlin runtime 的符號 (結果寫進 4.2 的 README；檢查不過時依 design「Swift Export 經 Run Script 直接整合」的順序處理，全部不行就停下來回報)；模擬器正式模式啟動到根畫面，`RootNavigationLaunchUITests` 在 iPhone 17 通過。
- [x] 3.3 [after: 3.2] (量的是接好 `initKoin` 的 App) 量測並記錄：`shared/` 沒有改動時 App 的增量建置時間 (加入 Run Script 前後各量三次取中位數)、SwiftUI Preview 是否觸發 Gradle 與耗時。驗證：紀錄列出量測數字並標明是實測；若預覽明顯變慢，依 design 風險條目的做法處理並記錄。

## 4. CI 與文件

- [x] 4.1 [after: 1.1] (要在 phase branch 上改) 依 design「CI 的共用模組 job」修改 `.github/workflows/ci.yml`：新增 `changes` (判斷有沒有改到 `shared/` 或 `.github/`)、`shared-tests` (ubuntu 跑所有模組的 Android host 測試與 `checkModuleLayers`) 與 `shared-ios-tests` (`xcode-27` 跑 iOS 模擬器 Kotlin 測試與 `checkSwiftInterface`，有改到時才執行)，`push` 的觸發分支加上 `features/kmp-3.0.0`，既有兩個 iOS job 加 `actions/setup-java` 釘選 JDK，macOS job 快取 `~/.konan`；全部不讀 secret。讓 spec「Shared module checks run in continuous integration」成立。驗證：在本 change 的 PR 上新的 job 與 `iOS Unit Tests` 都通過，第二次執行時 `~/.konan` 快取命中；檢視 workflow 沒有 `secrets.` 引用；另開一個只改 `apps/ios/` 文件的草稿 PR (或在 PR 說明記錄 job 判斷邏輯) 確認 iOS 模擬器 Kotlin 測試被略過，驗證後關閉草稿 PR。
- [x] 4.2 [after: 3.3] (要寫入量測結果) 撰寫 `shared/README.md` (JDK 與 Android SDK 前置需求、`./gradlew check`、模組分層表、Swift 模組名 `BuyLedgerShared` 與其他產生模組的命名、對 Swift 公開的範圍、介面摘要的更新方式、測試用獨立環境、單一 Kotlin runtime 的檢查結果、增量建置量測結果)，更新 `apps/ios/README.md` 的開發環境設定 (需要 JDK、Run Script 的作用與排錯)、root `README.md` 的專案結構 (`shared/` 有 Gradle build 與 `fixtures/`)，`.gitignore` 加入 `shared/.gradle/`、`.kotlin/`。驗證：主對話內容審查；在乾淨 clone 照 README 執行 `cd shared && ./gradlew check` 與 iOS 建置成功。

## 5. 驗收與合併

- [x] 5.1 [after: 3.2, 4.2] (實作與文件都完成後才驗收) 主對話跑本 change 影響的測試：`SharedBridgeTests`、`TestSuiteIntegrityTests`、`DependencyConventionScanTests` (確認 `BuyLedgerApp` 的改動符合注入規則)，以及 `cd shared && ./gradlew check`。驗證：全部 0 失敗且執行數大於 0。
- [x] 5.2 [after: 5.1] (審查跑過測試的版本) 審查 (分工見本檔開頭)：範圍為本 change 全部 diff，style 閘門涵蓋 Swift 與 Kotlin 檔；Kotlin 檔依官方 Kotlin coding conventions，註解規則同 root `CLAUDE.md`。驗證：審查結果與取捨寫進紀錄，必修項修正後重跑 5.1 受影響部分。
- [x] 5.3 [after: 5.2] (以審查後的 diff 檢查) 依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：紀錄寫明「有影響，已同步」或「確認無文件影響」並逐列說明。
- [x] 5.4 [after: 5.3] (文件同步後才提交) 審查通過後直接提交、archive 本 change、推送並開 PR (`kmp/phase-1-shared-foundation` → `features/kmp-3.0.0`，描述寫明 PR #27 要先合併)，由使用者合併；PR #27 合併後刪除 `kmp/phase-0-baseline`、勾選 `01` archive 中的 task 6.4，並把 feature branch 併進本分支；本 change 不出 build，本 change 的 PR 未合併時 `03` 從本分支切出，Phase 1 的收尾順序由 `04` 執行。驗證：PR 的 CI 全部通過。

## 執行紀錄

代選的決定寫在 `decisions.md`，這裡只記驗證結果。

- **1.1 (2026-12-23)**：`01` 已封存，PR #27 開啟中、CI 通過、可以合併。`kmp/phase-1-shared-foundation` 自 `kmp/phase-0-baseline` 的 `78fa88d3` 切出。版本與來源見 `decisions.md` V1、V2。只含空 `:bridge` 的暫時專案在終端機執行 `generateReleaseSwiftPackage` 成功，不需要 Xcode 的環境變數，產物的 `Sources/` 每個 Swift 模組一個目錄。
- **2.1 (2026-12-23)**：`shared/` 不是平台，但有自己的技術棧與硬規則，所以比照 root `CLAUDE.md`「新平台動工第一件事」先寫 `CLAUDE.md`。
- **2.2、2.3、2.4 (2026-12-23)**：`./gradlew check` 29 個測試通過、0 失敗 (審查前的數量，`build-logic` 13 個，`:core-model` 與 `:bridge` 在 Android host 與 iOS 模擬器各跑一次)；repo 根目錄沒有 Gradle 檔。清空環境變數後介面摘要與提交的相同，裡面沒有 `CanonicalDecimal`。以下變異都如預期失敗，還原後雜湊相同：
  - `:core-model` 依賴 `:bridge` → 「:core-model 不可依賴 :bridge」。
  - 移除 `Clock` 的註冊 → `CoreModuleVerifyTest` 失敗。
  - `:bridge` 公開 `BigDecimal`、`:core-model` 帶 `BigDecimal` 的類別、泛型與 `Any`、`StateFlow`、Koin 型別、函式改名 → `checkSwiftInterface` 失敗並指出模組與宣告。
  - 分層表把 `:migration` 放錯層 → `ModuleLayersTest` 兩個測試失敗。
- **3.1 (2026-12-23)**：iPhone 17 (iOS 27.2) Debug 建置成功，log 有 `embedSwiftExportForXcode`；沒有改動時再建置一次，Gradle 重用設定快取、25 個任務中 19 個 up-to-date，編譯與連結都沒有重做，其餘 6 個是環境檢查與放進 App 的步驟，Gradle 全程不到 1 秒。`JAVA_HOME` 指向不存在的路徑時失敗並顯示錯誤並指向 `shared/README.md` (審查後改為自行尋找 JDK 25，找不到才失敗；以不存在的版本執行腳本，結束碼 1，訊息為「找不到 JDK 99，安裝方式見 shared/README.md」)；沒有 `ANDROID_HOME` 也沒有 `local.properties` 時建置成功；`Package.resolved` 沒有改變。Release 建置 0 個警告，dSYM 含 Kotlin 符號。
- **3.2 (2026-12-23)**：`SharedBridgeTests`、`TestSuiteIntegrityTests`、`DependencyConventionScanTests` 共 14 通過、0 失敗；`RootNavigationLaunchUITests` 2 通過、1 略過 (只適用 iPad 的測試)、0 失敗；正式模式啟動後顯示總覽。測試 bundle 沒有 Kotlin 的函式符號，App 有 4,772 個。Swift 程式碼找不到 `Koin` 開頭的識別字與 `get<`。
- **3.3 (2026-12-23，實測)**：沒有改動時的建置，加入前三次 14.8、14.6、16.0 秒，加入後 15.0、15.0、14.7 秒；改一個 Swift 檔，加入前 38.7、36.3、34.8 秒，加入後 36.4、36.9、36.0 秒。中位數各差約 0.2 秒與 0.1 秒，不需要另外處理。SwiftUI Preview 見 `decisions.md` I3。
- **4.1 (2026-12-23)**：workflow 與 composite action 沒有 `secrets.` 引用；變更判斷在本機以四種基準執行，結果符合預期 (`decisions.md` C2)。`actionlint` 只回報 `xcode-27` 不在它的內建清單，是既有的 runner 名稱。PR #28 第一次執行全部通過：`Detect Shared Changes` 6 秒、`Shared Tests (Android host)` 2 分 8 秒、`Shared Tests (iOS simulator)` 5 分 37 秒、`iOS Unit Tests` 32 分 21 秒；`UI Regression` 只在手動觸發時執行，所以略過。只改 `apps/ios/` 時略過 iOS 模擬器 Kotlin 測試，以判斷邏輯的本機執行結果代替草稿 PR。第二次執行也全部通過，log 顯示命中 `~/.konan` 快取：`Shared Tests (iOS simulator)` 由 5 分 37 秒降為 2 分 16 秒，`iOS Unit Tests` 為 26 分 13 秒。
- **5.4 (2026-12-23)**：四個提交已推送，PR #28 (`kmp/phase-1-shared-foundation` → `features/kmp-3.0.0`) 開啟中，描述寫明 PR #27 要先合併。這個 task 留到 PR #27 合併、刪除 `kmp/phase-0-baseline` 並勾選 `01` 的 6.4 之後才勾選。
- **5.1 (2026-12-23，審查修正後重跑)**：`./gradlew check` 36 個測試、0 失敗 (`build-logic` 16 個，`:core-model` 12 個，`:bridge` 8 個，兩種平台合計)；iPhone 17 (iOS 27.2) 的 `SharedBridgeTests`、`TestSuiteIntegrityTests`、`DependencyConventionScanTests` 共 14 通過、0 失敗，建置時 `JAVA_HOME` 指向不存在的路徑，腳本自己找到 JDK 25。
- **5.2 (2026-12-23)**：未參與實作的兩個子代理審查同一份 diff，審查前後以檔案雜湊確認沒有改動 repo。
  - **`/code-review` (含逐檔風格檢查)：必修 5 項，全部修正。** 每項先寫會失敗的測試或重現步驟，修正後通過。

    | 發現 | 處理 |
    | --- | --- |
    | 獨立環境與全域容器共用同一批 Koin 單例 | 模組改成函式，每個容器建立新的 `Module`；`SharedKoinTest` 防止改回來 |
    | 棄用訊息含網址或不成對括號時，Swift 介面檢查漏掉後面的宣告 | 解析時略過字串，括號或字串沒有結尾時直接失敗；另以審查者提供的函式實際執行，已能擋下 |
    | 發版腳本沒有檢查 `embed-kotlin-shared.sh` 是否提交 | 加入檢查清單，README 同步 |
    | design 與 decisions 的 coroutines 允許清單和程式不同 | 已改成一致 |
    | `BuyLedgerTests/SharedBridge/` 沒有寫進文件 | README 與單元測試規則已補上 |

  - **`/code-review` 建議 8 項**：全部採用。包含兩個測試 job 互不等待、README 的排錯指令改成不需要 Android SDK 的任務、`checkModuleLayers` 讀得到較晚加入的依賴 (以 `afterEvaluate` 與 `--configure-on-demand` 重現後修正)、`CanonicalDecimal` 的小數位數上限與 Swift 相同、摘要標出 subscript 是否可寫。超過 38 位有效數字的運算結果怎麼處理，`04` 的 design 已列為需要使用者決定的情況。
  - **`fable-arch-reviewer`：必修 1 項，已修正。** `kmp-migration-governance` 的新規則和同一份規格的其他句子矛盾，已改寫分支起點、開工前提、進場條件與審查基準，並補兩個情境。
  - **`fable-arch-reviewer` 建議 11 項**：

    | 發現 | 處理 |
    | --- | --- |
    | 單一 Kotlin runtime 沒有自動檢查 | 本 change 完成：由 App 模組先建立容器，再從測試 bundle 呼叫一次 |
    | `:bridge` 可以放什麼沒有寫成規則 | 規則寫進 `shared/CLAUDE.md`；`normalizeDecimalString` 由 `04` 改成對照資料比對後移除 |
    | CI 的 job 切分、快取範圍與快取鍵 | 本 change 完成 (`decisions.md` C3)。`iosArm64` 的編譯已包含在 `checkSwiftInterface`；連結檢查由 `05` 加入資料庫驅動時補上 |
    | JDK 版本寫在三處 | 本 change 完成：只留一處，腳本與 CI 都讀它 |
    | 文字不一致 | 本 change 已改；暫存中的 change 在取回時更新 |
    | 外掛固定宣告兩種 target | `03` 的第一個 task (`decisions.md` R2) |
    | 入口是否都測到靠人工清單、摘要要區分自家與函式庫模組、組合建置要先驗證 | `03` |
    | `:domain` 不可出現在 Swift 介面的自動檢查 | `04` |
    | 全域容器與獨立環境的入口重複，全域時鐘無法固定 | `06` (`decisions.md` R1) |
    | Debug 專用機制的命名、第三方函式庫的分層、環境的 `close()`、UI 測試的啟動順序 | 依序由 `03`、`05`、`06`、`06` 處理 |

- **5.3 (2026-12-23)**：有影響，已同步。
  - 硬規則：root `CLAUDE.md` (不等前一個 PR、審查基準)、`shared/CLAUDE.md` (新增)、`.claude/rules/ios-navigation.md` (啟動函式的例外)、`.claude/rules/ios-unit-tests.md` (`SharedBridge/`)。
  - 技術棧與環境：`shared/README.md` (新增) 與 `apps/ios/README.md` 的 JDK 需求、建置步驟、排錯。
  - 目錄與指令：root `README.md` 與 `apps/ios/README.md` 的專案結構、CI、發版腳本檢查的路徑。
  - 失效的描述：README 中 `shared/` 只有對照資料的說法已改寫。
- **4.2 (2026-12-23)**：把目前的檔案複製到空目錄，清空環境變數後照 `shared/README.md` 執行 `./gradlew check` 成功；iOS 端在另一個乾淨 clone 建置成功。
- 沒有自動化測試的情境：
  - spectra-exclude: kmp-shared-module / Building the shared code from a clean clone | 建置本身就是驗證；4.2 在乾淨的複本執行，CI 每次也在乾淨的環境執行
  - spectra-exclude: kmp-shared-module / Looking for Gradle files at the repository root | 檔案位置，2.2 檢視確認
  - spectra-exclude: kmp-shared-module / Shared code changes between builds | 需要 Xcode 執行建置步驟，測試無法觀察；3.1 以建置 log 確認
  - spectra-exclude: kmp-shared-module / Nothing in shared changed | 同上
  - spectra-exclude: kmp-shared-module / Building without a JDK | 同上；3.1 以錯誤的 `JAVA_HOME` 確認訊息
  - spectra-exclude: kmp-shared-module / App launch | 單元測試的 host 不執行正式啟動流程；重複建立時 `startSharedContainer()` 的斷言會中止 Debug App，`RootNavigationLaunchUITests` 因此會失敗
  - spectra-exclude: kmp-shared-module / Scanning Swift sources for container types | Koin 設為不匯出，Swift 使用它會編譯失敗；3.2 另以搜尋確認
  - spectra-exclude: kmp-shared-module / A domain type is used by a hidden module only | `:domain` 由 `04` 建立，屆時由介面摘要確認
  - spectra-exclude: kmp-shared-module / The bridge API mentions an interface of another module | `:capabilities` 由 `10` 建立；`03` 先以互通驗證模組實測
  - spectra-exclude: kmp-shared-module / A declaration that the bridge API does not mention | `checkSwiftInterface` 比對提交的摘要就會擋下；2.4 確認摘要沒有 `CanonicalDecimal`
  - spectra-exclude: kmp-shared-module / Running the interface check outside Xcode | 檢查本身就在終端機與 CI 執行；2.4 以清空的環境變數確認
  - spectra-exclude: kmp-shared-module / Upgrading Kotlin changes the generated interface | `checkSwiftInterface` 比對提交的摘要就會擋下；2.4 以改名確認不同時會失敗
  - spectra-exclude: ci-guardrails / A pull request changes shared code | CI 設定只能在 GitHub 上觀察；5.4 以本 change 的 PR 確認
  - spectra-exclude: ci-guardrails / A pull request changes only iOS code | 同上；判斷邏輯在本機執行確認 (`decisions.md` C2)
  - spectra-exclude: ci-guardrails / Running on a fork without secrets | 同上；workflow 沒有引用任何 secret
  - spectra-exclude: kmp-migration-governance / A change of a phase is completed | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts | 同上
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts / phase branch names | 同上
  - spectra-exclude: kmp-migration-governance / The previous pull request is still open | 同上；本 change 就是第一個例子
  - spectra-exclude: kmp-migration-governance / The next change of a phase starts while the previous one is open | 同上
  - spectra-exclude: kmp-migration-governance / The next phase has an unmet entry gate | 同上
  - spectra-exclude: kmp-migration-governance / A fix is needed on main during the migration | 同上
- **5.4 補記 (2026-12-23)**：PR #28 經使用者同意由主對話合併。原訂把 feature branch 併進本分支，因為 `03`、`04` 的 PR 緊接著合併、檔案樹相同而沒有做，見 `04` 的 4.5 紀錄。
