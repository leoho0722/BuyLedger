# 代選決定紀錄：02-kmp-shared-skeleton

主對話在實作期間代使用者做的決定，做決定的當下就寫入。規劃階段的決定寫在 `design.md` 各節的「決策來源」，不在這裡重複。

每項的欄位：**決定**、**理由**、**替代／更佳做法**、**證據**。

## 流程

### P1 不等 PR #27 合併就開始，分支從 `kmp/phase-0-baseline` 接著切

- 決定：`kmp/phase-1-shared-foundation` 從前一個 PR 的分支切出。不等合併是使用者的要求 (2026-12-23)；分支怎麼切、PR 開向哪裡由主對話代選，並寫進 `kmp-migration-governance` 規格與 root `CLAUDE.md`，之後的 change 都照做。
- 理由：等合併沒有必要，兩個 change 的內容前後相接，repo 又以合併提交合併，接著切的分支不需要 rebase。
- 替代／更佳做法：PR 以前一個分支為目標，差異比較乾淨，但前一個 PR 沒有先合併時會合進錯的分支。代價是 PR #27 合併前，本 change 的 PR 會同時顯示 `01` 的差異。
- 證據：`gh pr view 27` 為 CLEAN、CI 通過；`git log --merges` 顯示先前的 PR 都是合併提交。

## 版本

### V1 Kotlin 2.5.0、Gradle 9.8.1、AGP 9.4.1、JDK 25

- 決定：Kotlin 取最新穩定版 2.5.0；Gradle 與 AGP 取 Kotlin 相容表 (2.5.0 對應 Gradle 8.14 至 9.8.1、AGP 8.8.2 至 9.4.1、Xcode 27.0) 的上限；Koin 4.2.2、bignum 0.3.10；JDK 25 (LTS)，`jvmTarget` 17。
- 理由：相容表範圍內取最新；JDK 25 是這台機器已安裝的版本，AGP 與 Gradle 都支援。
- 替代／更佳做法：bignum 有 0.4.0，但 0.x 的次版號可能改變行為，金額計算的底層不急著追新，`04` 對照全部公式後再評估。本機 Xcode 是 27.3，比相容表列出的 27.0 新，建置與測試都正常。
- 證據：Maven 的 metadata、Context7 查 Kotlin 官方相容表；Gradle 發行檔與 wrapper 的 SHA-256 都和官方公布的相同。

### V2 Gradle daemon 的 JDK 也釘在 25

- 決定：加入 `gradle/gradle-daemon-jvm.properties`，並在 Run Script 讀 JDK 的 `release` 檔核對版本。
- 理由：`JAVA_HOME` 指向其他版本時，Gradle 仍會用 25 執行，本機、Xcode 與 CI 一致。`java_home -v 25` 找不到時會回傳別的版本而且不報錯，不能只靠它。版本只寫在這個檔，Run Script 與 CI 都讀它；`JAVA_HOME` 是其他版本時 Run Script 改找 25，和 Gradle 的行為一致。
- 替代／更佳做法：加 Foojay 外掛可以自動下載 JDK，但建置期間會多連一個外部服務。
- 證據：把版本改成沒安裝的 26 時，Gradle 直接失敗；`java_home -v 99` 回傳 25 而且結束碼是 0。

## 建置與檢查

### B1 共用設定與檢查任務放在 included build `shared/build-logic/`

- 決定：各模組共用的設定寫成 `buyledger.shared-module` 外掛；分層檢查與 Swift 介面檢查寫成一般的 Kotlin 類別，有自己的單元測試。
- 理由：檢查邏輯本身寫錯時會無聲放行，需要測試；寫在 `build.gradle.kts` 裡測不到。`04` 原本就要建立同一個目錄。
- 替代／更佳做法：`buildSrc` 少一個設定檔，但任何改動都會讓整個建置重跑；依賴分析的現成外掛功能較多，但只需要比對模組依賴。
- 證據：`build-logic` 16 個測試通過；故意讓 `:core-model` 依賴 `:bridge` 時建置失敗並指出該依賴。

### B2 Swift 介面檢查用 `generateReleaseSwiftPackage`，不用 `exportReleaseSwiftPackage`

- 決定：只產生 Swift 原始碼，不連結二進位檔。
- 理由：兩者產生的原始碼相同，約 5 秒對 33 秒；沒有改動時不到 1 秒。
- 替代／更佳做法：讀編譯後的 `.swiftinterface` 比解析原始碼可靠，但要先完整編譯。目前的解析器有單元測試，格式改變時摘要會先出現差異。
- 證據：兩個任務的輸出以 `diff -r` 比對相同；`iosArm64` 與 `iosSimulatorArm64` 的結果也相同。

### B3 介面檢查的禁止型別只看我們自己的模組，並禁止產生第三方套件的模組

- 決定：名稱以 `BuyLedgerShared` 開頭的模組檢查 `BigDecimal`、`StateFlow` 與失去型別的泛型；其他模組只允許標準函式庫 (`KotlinStdlib`) 與 coroutines (`Flow` 由 Swift Export 對應，`06` 之後的入口會用到)。
- 理由：`sharedClock()` 會帶進標準函式庫的 `Duration`，它有泛型函式，不是我們能改的；而公開宣告提到第三方型別時，Swift Export 一定會替那個套件產生模組，用這個跡象可以一次擋下所有套件。
- 替代／更佳做法：公開介面改成不回傳 `Clock`，只回傳毫秒數，可以讓摘要少 150 行，但會失去型別，`09` 以後的 Swift 端也需要 `Clock`。
- 證據：逐一加入 `BigDecimal`、帶 `BigDecimal` 的類別、泛型、`Any`、`StateFlow`、Koin 型別與改名，每一種都失敗並指出模組，還原後通過。

### B4 `verify()` 另加一個列出對外型別的測試類別

- 決定：`CoreModuleVerifyTest` 以 `ExposedTypes` 列出容器對外提供的型別。
- 理由：Koin 的 `verify()` 只檢查建構子參數；`Clock` 沒有被任何類別依賴時，移除綁定也不會失敗。
- 替代／更佳做法：改用 Koin 的編譯器外掛可以在編譯期檢查，但要多一個外掛並改寫宣告方式；等模組變多再評估。
- 證據：移除 `Clock` 綁定時測試以 `MissingKoinDefinitionException` 失敗，還原後通過。

### B5 識別碼採大寫 UUID

- 決定：`IdGenerator` 的正式實作輸出大寫。
- 理由：Swift 的 `UUID().uuidString` 是大寫，兩端會寫進同一份資料，大小寫不同時字串比對會失敗。
- 替代／更佳做法：統一成小寫比較符合 RFC 的建議輸出，但既有資料都是大寫，要改寫既有識別碼。
- 證據：`CoreModuleTest` 斷言格式。

## iOS 接入

### I1 Run Script 的內容放在 `apps/ios/scripts/embed-kotlin-shared.sh`

- 決定：Xcode 專案只呼叫腳本檔。
- 理由：腳本要檢查 JDK 並印出看得懂的訊息，寫在專案檔裡無法單獨測試，也不容易審查。
- 替代／更佳做法：官方文件的寫法是一行 `./gradlew`，較短，但缺少 JDK 時只會看到 Gradle 的錯誤。
- 證據：版本改成沒有安裝的 99 時，腳本失敗並顯示「找不到 JDK 99，安裝方式見 shared/README.md」；`JAVA_HOME` 指向不存在的路徑時，腳本自己找到 JDK 25。

### I2 Debug 建置多出的 `dsymutil` 警告先不處理

- 決定：保留現有的除錯符號設定，把原因寫進 `shared/README.md`。重新連結 App 時會多約 307 個 `could not open …libBuyLedgerShared.a(…)` 警告，沒有重新連結時沒有。
- 理由：警告全部來自 Kotlin 標準函式庫與平台函式庫預先編好的物件檔，不影響我們自己的程式碼；Release 沒有這些警告，dSYM 也含 Kotlin 符號，當機報告不受影響。
- 替代／更佳做法：模擬器的 Debug 改成不產生 dSYM (`DEBUG_INFORMATION_FORMAT` 設為 `dwarf`) 可以消除警告，已實測可行，但 Crashlytics 的腳本會改報另一個警告，要再讓它在模擬器略過，而且接實機的 Debug 建置仍會有。如果你在 Xcode 裡覺得這些警告干擾，可以改用這個做法。另外試過 Xcode 內建的 `DSYMUTIL_QUIET_OPERATION`，工具確實收到 `-q`，但警告數不變，已還原。
- 證據：連結器替這些物件檔寫進除錯資訊的紀錄格式和其他物件檔不同 (以 `nm -ap` 檢視，307 筆不是一般的 `OSO`)，`dsymutil` 因此打不開；數量和警告數相同。`./gradlew check` 連結 Kotlin 自己的測試時也有相同的警告，所以和 Xcode 專案的設定無關。改成 `dwarf` 後剩 1 個 Crashlytics 的警告。

### I3 SwiftUI Preview 只量 Gradle 的執行情形，沒有取得預覽畫面

- 決定：3.3 的 Preview 只記錄什麼時候會執行 Gradle，不把預覽畫面列為通過條件。
- 理由：以 Xcode 27 MCP 開啟專案產生預覽時，App 在啟動階段逾時 (`Timed out waiting for signal to perform the initial JIT link`)。拿掉這個 change 的 iOS 改動後結果相同，不是這次造成的。
- 替代／更佳做法：你平常在 Xcode 視窗開預覽時順便看一次；如果那裡也失敗，再另外處理。
- 證據：有改動時兩次、還原改動時一次，錯誤相同。第一次產生預覽要建置，期間 Gradle 執行三次；第二次沒有執行。

## CI

### C1 Gradle 快取用 `actions/setup-java` 內建的，不用 `gradle/actions/setup-gradle`

- 決定：JDK 與 Gradle 快取都由 `actions/setup-java@v6` 處理。原本的設計寫 `gradle/actions/setup-gradle`，已改。
- 理由：少一個第三方 action。它預設也只在預設分支寫入快取，`features/kmp-3.0.0` 上的 PR 在合併回 `main` 之前拿不到快取。
- 替代／更佳做法：`setup-gradle` 的快取較細，會清掉沒用到的檔案；`shared/` 變大、快取接近 GitHub 的 10 GB 上限時再評估。
- 證據：兩個 action 目前版本的說明文件。

### C2 iOS 模擬器的 Kotlin 測試自己一個 job，由獨立的小 job 判斷要不要跑

- 決定：以 `git diff` 比對基準提交，改到 `shared/` 或 `.github/` 才執行。
- 理由：macOS runner 較慢，只改 iOS 程式碼時不需要重跑；`ios-unit-tests` 本來就會編譯 `shared/`，共用程式碼壞掉仍會被擋下。workflow 自己改動時也要跑，否則新的設定沒有被驗證。
- 替代／更佳做法：`paths` 過濾只能套用在整個 workflow；`dorny/paths-filter` 較短，但又多一個第三方 action。
- 證據：在本機以空字串、全 0、目前提交與 `origin/main` 四種基準執行同一段判斷，結果依序為有改到、有改到、沒改到、有改到。

### C3 `features/kmp-3.0.0` 收到推送時也執行 CI

- 決定：`push` 的觸發分支加上 `features/kmp-3.0.0`；`~/.konan` 的快取鍵只用 Kotlin 版本。`13` 併回 `main` 後移除這個分支。
- 理由：PR 讀得到的快取只有自己與目標分支存下的；目標分支沒有執行過時，每個新 PR 第一次都要重新下載 Kotlin/Native 編譯器。這條分支也是出 build 的分支，合併後檢查一次可以發現兩個 PR 各自通過、合起來才壞的情況。
- 替代／更佳做法：維持只在 `main` 與 PR 執行，少跑一次，但每個 PR 第一次都比較慢。repo 是公開專案，runner 不計費。
- 證據：GitHub 文件說明快取的讀取範圍是目前分支、預設分支與 PR 的目標分支。

## 審查後的取捨

審查者與每項發現的處理寫在 `tasks.md` 的 5.2 紀錄，這裡只記需要選擇的項目。

### R1 目前的入口形狀先不改，在 `06` 改簽名時一起定案

- 決定：全域容器與獨立環境各有自己的取用函式 (`sharedClock()` 與 `SharedEnvironment.clock()`)，本 change 維持原狀；`06` 加入儲存位置參數時，改成兩者都以同一個環境型別提供，並共用一個設定值型別。
- 理由：架構審查指出 `09` 至 `12` 約三十個入口會因此各寫兩次，而且 UI 測試固定日期時，Kotlin 端的時鐘不會跟著固定。`06` 本來就要改這兩個函式的簽名，現在改只多一次變動，也還沒有真正的使用端可以驗證形狀。
- 替代／更佳做法：現在就改，`06` 會少一項工作，但要在沒有儲存位置與平台綁定的情況下先猜設定型別的內容。
- 證據：目前只有 `sharedClock()` 一個入口，Swift 正式程式碼還沒有使用它。

### R2 `buyledger.shared-module` 支援單一平台的模組，延到 `03`

- 決定：外掛目前固定宣告 iOS 與 Android 兩種 target；`03` 的第一個 task 把平台加進 `ModuleLayers`，由外掛讀同一張表決定。
- 理由：第一個只有 iOS 的模組 (`:interop-probe`) 在 `03` 才出現，本 change 沒有可以驗證的對象。
- 替代／更佳做法：拆成三個外掛 id，各模組的建置檔看得出平台，但平台資訊會和規格的模組表分開。
- 證據：`ModuleLayers` 的表已經列出全部模組，只缺平台欄。
