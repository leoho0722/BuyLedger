## Context

- KMP 遷移第 2 個 change (Phase 1 的第一段)，系列對應表與分支規則見 `kmp-migration-governance` 規格與 `01-kmp-migration-baseline` 的 design。工作分支 `kmp/phase-1-shared-foundation`，自 `kmp/phase-0-baseline` 切出，不等它的 PR 合併 (見「下一個 change 不等前一個 PR 合併」)；Phase 1 的三個 change (`02`、`03`、`04`) 依序進行，前一個的 PR 未合併時從它的分支切出 (`kmp/phase-1-shared-foundation-03`)，全部合併後出 2.6.0。
- 計畫中使用者已決定：共用邏輯與原生 UI、iOS 互通用 Swift Export (Kotlin 至少 2.5.0)、相依注入用 Koin、Swift 只透過 `initKoin` 與不帶泛型的取用函式碰到 Koin。
- Kotlin 官方文件 (2026-12-22 以 Context7 查 `kotlin-web-site` 的 `native-swift-export-setup`、`native-swift-export-migration-guide`)：Kotlin 2.5.0 的 Swift Export 進入 Beta，Xcode 以 Run Script 執行 `embedSwiftExportForXcode`；直接的 `api` 相依會完整匯出，`implementation` 與遞移相依只匯出從已匯出 API 走得到的部分，每個匯出的模組各自產生一個 Swift 模組，用到的 Swift 檔要另外 `import`；相依的可見度可設為 `HIDDEN`，隱藏模組只產生沒有內容的宣告 (shallow declaration)，公開宣告提到隱藏模組的型別時執行期會終止 (fatal error)；參數型別是「以具體型別實例化的泛型類別」的函式不會匯出。整合方式有兩種，可以同時宣告：`xcodeIntegration()` 註冊的 `embedSwiftExportForXcode` 依賴 Xcode 的環境變數，`swiftPackageIntegration()` 註冊的 `export<BuildType>SwiftPackage` 可以由 Gradle 直接執行。App 用前者，介面摘要用後者。
- 現況：`apps/ios/BuyLedger.xcodeproj/project.xcproj` 是 Xcode 27 的 JSON 格式，App target 的 build phases 依序為 compile-sources、frameworks、resources 與「Run Script: Crashlytics Symbol Upload」；有一個 configuration 設 `ENABLE_USER_SCRIPT_SANDBOXING = YES`。單元測試 bundle 掛在 App 上執行 (`TEST_HOST`)。CI 的 iOS job 跑在 `xcode-27` runner，以 `mobilebuildmcp` 建置。App 大量使用 TCA 的 `Shared` 型別 (`@Shared`、`@SharedReader`)，也有 `Shared/` 原始碼目錄與 `BuyLedgerTests/Shared/` 測試目錄。
- `shared/` 在 `01` 之後只有 `fixtures/parity/`；`01` 已讓 `upload-testflight.sh` 把 `shared` 列入 build input 並檢查分支 (架構審查 I8)；本 change 把新的建置腳本 `apps/ios/scripts/embed-kotlin-shared.sh` 也列入。
- **架構審查 (2026-12-22)**：與本 change 有關的是 Swift 可見面沒有在模組層定義 (I3)、模組名 `Shared` 撞名 (M1)、缺完整的模組依賴表 (M2)、Koin 測試隔離 (M3)、iOS 建置可能需要 Android SDK (M4)、測試 bundle 可能多一份 Kotlin runtime (M7)、Run Script 的 input／output 與「每次重新確認」矛盾 (M8)，以及 `:network` 實際在 `15` 加入 (`14`–`15` 審查 M6)。第二輪審查 (同日) 再指出四項：原本把 `:bridge` 以外的模組全部隱藏，`09` 到 `13` 由 Swift 實作的介面與 State 會用不了 (C1)；`checkSwiftInterface` 掛在 Gradle 的 `check`，直接整合的任務離開 Xcode 跑不起來 (I1)；`:network` 要依賴 `:data` 但表不允許 (I2)；`14` 需要的 Android 入口沒有人提供 (Android 審查 I3)。各項的處理寫在下方對應的決策。

## Goals / Non-Goals

**Goals:**

- `shared/` 是一個能在本機與 CI 建置、測試的 KMP Gradle build，模組之間的依賴方向在建置時檢查。
- iOS App 的每一次 Xcode 建置 (含單元測試與 UI 測試的 host App) 都經 Swift Export 取得最新的 `BuyLedgerShared` 模組。
- Swift 看得到的宣告只有 `:bridge` 的公開 API 與它提到的型別，並有自動檢查與可審查的介面摘要。
- Koin 的組裝方式定案 (組裝根在 `:bridge`，測試可建立獨立環境)，並在 CI 檢查依賴沒有漏註冊。
- 2.6.0 (Phase 1 結束時) 的 App 已連結 Kotlin runtime，讓 `03` 能量測體積與實機行為。

**Non-Goals:**

- 不搬任何公式或資料邏輯 (屬 `04`、`05`)。
- 不驗證 Swift Export 文件沒寫明的行為 (例外、取消、`async` 實作 `suspend`、`StateFlow`、`HIDDEN` 的實際效果)，屬 `03`。
- 不建 Android App (屬 `14`)；Android target 只用來編譯與跑 host 單元測試。
- 不引入 SQLDelight、Ktor 或 bignum 以外的第三方函式庫。
- 不改 TCA、畫面或 SwiftData。

## Decisions

### 下一個 change 不等前一個 PR 合併

- 前一個 change 的 PR 還沒合併時，下一個 change 從那個 PR 的分支接著切出，不停下來等；PR 一樣開向 `features/kmp-3.0.0`，描述寫明要先合併哪一個，前一個合併後再把 feature branch 併進來。階段的進場條件、實機安裝、觀察期或使用者確認仍要等條件成立；開工前提只要求「前一個 change 已合併」的，PR 已開、檢查通過而且含 archive 時視為成立，暫存中的各 change 因此不必逐一改寫。
- 接著切出的分支，`/code-review` 以切出點為基準，不重審前一個 change；`<phase branch>-<NN>` 在自己的 PR 合併後刪除，phase branch 在階段最後一個 change 合併後刪除。
- repo 以合併提交 (merge commit) 合併 PR，前一個分支的提交會原樣進 feature branch，接著切出的分支不需要 rebase。
- 未採用：開 PR 時以前一個分支為目標。差異比較乾淨，但前一個分支沒有先合併時，合併會進到錯的分支。
- 決策來源：不等合併是使用者的要求 (2026-12-23)；分支名稱與 PR 目標由主對話代選。

### shared 是獨立的 Gradle build

- `shared/settings.gradle.kts` 是 Gradle 根，`rootProject.name = "buyledger-shared"`；wrapper (`shared/gradlew`) 與 version catalog (`shared/gradle/libs.versions.toml`) 都放在 `shared/`。
- Android App (`14`) 以 `includeBuild("../../shared")` 組合建置引用，不在 repo 根放 Gradle 設定。
- 決策來源：主對話代定。替代方案見 proposal。

### 模組分層與依賴表

- 完整的模組清單與允許的依賴寫進 `kmp-shared-module` 規格的模組表 (依架構審查建議 M2；層級與位置是主對話代選)：

| 層 | 模組 | 加入的 change | target | 允許依賴 |
| --- | --- | --- | --- | --- |
| 0 | `:core-model` | `02` | iOS、Android | 無 |
| 1 | `:domain` | `04` | iOS、Android | `:core-model` |
| 1 | `:capabilities` | `10` | iOS、Android | `:core-model` |
| 1 | `:interop-probe` | `03` | iOS | `:core-model` |
| 2 | `:data` | `05` | iOS、Android | 第 0、1 層 (不含 `:interop-probe`) |
| 3 | `:migration` | `06` | iOS | 第 0 至 2 層 (不含 `:interop-probe`) |
| 3 | `:presentation` | `09` | iOS、Android | 第 0 至 2 層 (不含 `:interop-probe`) |
| 3 | `:network` | `15` | Android | 第 0 至 2 層 (不含 `:interop-probe`) |
| 4 | `:bridge` | `02` | iOS、Android | 其餘全部，各自從該模組支援的平台 source set 依賴；`:interop-probe` 只在 Debug |

- 平台能力介面 (`NameCollator` 以外、需要平台實作的介面，例如匯率、AI 摘要、行事曆、憑證) 放在 `:capabilities`，不放 `:presentation` 也不放 `:domain`：放 `:domain` 會把平台概念混進純公式層，放 `:presentation` 會讓 `:network` 為了取得介面而依賴整個表現層 (主對話代選，架構審查後各 change 一致採用)。`04` 的 `NameCollator` 是公式的輸入，介面留在 `:core-model`，iOS 的實作在同一模組的 iosMain。
- `:network` 只有 Android 使用 (Ktor)，在 `15` 加入。它除了實作 `:capabilities` 的介面，也要依賴 `:data` (依 `15` 的「平台綁定」)，所以允許第 0 至 2 層 (依第二輪架構審查 I2)。
- target 規則改為「只給 Android 用的模組不宣告 iOS target，只給 iOS 用的模組不宣告 Android target」；`:bridge` 同時是 Android App 的組裝根，所以兩種 target 都要 (依架構審查建議 M2：原文要求每個模組都宣告三個 target，對只有 iOS 有內容的模組過嚴)。
- 守門：根 `build.gradle.kts` 註冊一個 `checkModuleLayers` 任務 (掛在 `check` 底下)，讀每個專案的 project 依賴並對照同一份表，不符時失敗並指出依賴；表只寫在這個任務與規格，新增模組時同時改兩處。任務、分層表與各模組共用的設定 (`buyledger.shared-module` convention plugin) 放在 included build `shared/build-logic/`，檢查邏輯因此有自己的單元測試；`04` 的 fixture plugin 之後也放在這裡。未採用 Gradle 外掛 (例如 dependency-analysis)：只需要比對 project 依賴，自寫任務不多一個外部相依。
- 決策來源：依架構審查建議，表的內容與守門寫法主對話代選。

### 套件根與 Swift 模組名

- Kotlin 套件根為 `com.leoho.buyledger.shared`，各模組再加一層 (`…shared.coremodel`、`…shared.bridge`)，對齊 App 的 bundle id `com.leoho.BuyLedger`。
- 每個模組的 Swift Export `rootPackage` 設為該模組自己的套件 (例如 `:bridge` 是 `com.leoho.buyledger.shared.bridge`)，Swift 端直接以型別名稱使用，不帶套件前綴；設成共同的 `com.leoho.buyledger.shared` 時，每個名稱前面都會多一層 `bridge.`。`:bridge` 匯出的 Swift 模組名為 `BuyLedgerShared`。其他模組有宣告被 `:bridge` 的公開 API 提到時會各自產生 Swift 模組 (見下一節)，名稱由 convention plugin 依模組名設定，固定為 `BuyLedgerShared` 加上模組名，例如 `BuyLedgerSharedData`、`BuyLedgerSharedMigration`、`BuyLedgerSharedCapabilities`、`BuyLedgerSharedPresentation`；不設定時名稱由 Gradle 模組名推得，`:data` 可能變成 `Data`，與 Foundation 的型別同名 (推論，主對話代選)。
- 原本的模組名 `Shared` 未採用：在看得到 TCA `Shared` 型別的檔案裡，`Shared.xxx` 會被解析成型別而不是模組；App 的 `Shared/` 目錄與 `BuyLedgerTests/Shared/` 也已被設計系統與在地化使用。橋接相關測試因此放在 `apps/ios/BuyLedgerTests/SharedBridge/` (依架構審查建議 M1，名稱主對話代選；未採用 `LedgerKit`：與既有的 `LeoKit` 太接近)。
- 決策來源：主對話代定。

### 只有 :bridge 對 Swift 可見

- 對 Swift 公開的範圍是「從 `:bridge` 的公開 API 走得到的宣告」：`:bridge` 自己的公開宣告，加上它們直接或間接提到、宣告在其他模組的型別。`:bridge` 以 `implementation` 依賴其他共用模組，沒有被提到的宣告依官方文件不會匯出；只有 `:bridge` 決定哪些東西對 Swift 公開，這是標題的意思。
- 因此 Swift 可以使用或實作宣告在其他模組的型別，不必在 `:bridge` 重寫一份：`:migration` 的匯入與清空入口 (`06`)、`:capabilities` 的介面與值型別 (`10`、`11`、`13`)、`:data` 的寫回介面與操作型別 (`09`)、`:presentation` 的 State、Intent 與 Output (`09` 到 `12`)。用到的 Swift 檔各自 `import` 對應的產生模組 (名稱見「套件根與 Swift 模組名」)。
- `HIDDEN` 只用在型別絕不可出現在公開 API 的模組：`:domain` 與 `:bridge` 直接依賴的第三方套件 (`kotlinx-coroutines` 除外，`Flow` 由 Swift Export 對應)；`:network` 只有 Android target，iOS 看不到它。遞移的第三方套件由「產生了套件模組就失敗」的檢查擋下。公開宣告提到隱藏模組的型別時執行期會終止，所以要由 Swift 使用的型別不能放在這些模組。DSL 寫法 apply 時以 Context7 查 2.5.x 的版本。
- `swift-export-interop` 的邊界規則 (金額為字串、不帶泛型、不拋例外、不含 `BigDecimal`、不與 App 型別同名) 適用於每一個走得到的宣告，不論宣告在哪個模組；沒有被公開 API 提到的內部宣告可以自由使用 `BigDecimal`、泛型 (`09` 的 `Store<S, I, O>`) 與第三方型別。`:core-model` 的領域值型別帶 `BigDecimal` 又沿用 Swift 的名稱，公開 API 不提到它們。
- 只在 Debug 對 Swift 公開的宣告 (`03` 的 `:interop-probe` 與之後的故障注入、種子入口) 都經 `:bridge` 的 Debug 專用原始碼提到，Release 沒有。
- 守門：
  - `:bridge` 的 `checkSwiftInterface` 任務掛在 `check` 底下：先執行 `generateReleaseSwiftPackage` 產生 Swift 介面 (`:bridge` 同時宣告 `xcodeIntegration()` 與 `swiftPackageIntegration()`，兩邊的 `HIDDEN` 設定相同)，再讀**每一個**產生的 Swift 模組。共用模組的公開宣告出現 `BigDecimal`、`StateFlow` 或泛型佔位型別時失敗並指出模組與宣告；公開宣告提到第三方型別時，Swift Export 會替那個套件產生模組，所以標準函式庫與 coroutines (`Flow`) 以外的套件模組一律視為違規。標準函式庫自己的宣告不檢查：`Clock` 會帶進 `Duration`，它有泛型函式，不是我們能改的。用 `generate` 而不是 `export`：兩者產生的 Swift 原始碼相同，前者不連結二進位檔，約 5 秒，後者約 33 秒 (實測)。Xcode 建置不執行它，避免開發中途每次建置都要先更新摘要。
  - 介面摘要 (公開宣告的簽名清單) 提交在 `shared/bridge/api/BuyLedgerShared.swift-api.txt`，依產生的 Swift 模組分段；`checkSwiftInterface` 比對重新產生的摘要，不同時失敗。摘要一律以 Release、不帶 Debug 專用 Gradle 屬性的組態產生，Debug 專用的入口不在裡面，所以只有這一份。Kotlin 升級、`:bridge` 或走得到的宣告改動時，PR 一併提交新摘要，審查者看 diff 即可知道 Swift 端的介面變化。`SharedBridgeTests` 逐一呼叫摘要列出的入口，清單目前由人工維護；`03` 加入讀摘要的守門測試後改為自動比對。
  - 已實測：這個任務不需要 Xcode 的環境變數，`iosArm64` 與 `iosSimulatorArm64` 產生相同的 Swift 原始碼。
- `03` 以第二個非 `:bridge` 模組的介面與 data class 驗證這條規則 (Swift 能否實作、建立與比較)，並驗證 `HIDDEN` 的效果。不可行時的退路：在 `:bridge` 為這些型別宣告對外版本與 adapter，並以 `/spectra-ingest` 改 `09` 到 `13`。
- 未採用：把 `:bridge` 以外的模組全部設為 `HIDDEN` (Swift 實作的平台介面與每個畫面的 State 都用不了，每個型別都要在 `:bridge` 重寫一份)；每個畫面在 `:bridge` 另寫一份對外 State (約三十個畫面要多一層對映)；全部模組以 `api` 完整匯出 (Store 核心的泛型與 `BigDecimal` 都會進 Swift 介面，建置也變慢)。
- 決策來源：可見範圍、`HIDDEN` 的使用時機、摘要的產生方式與退路是主對話代選 (依第二輪架構審查 C1、I1)；守門與摘要的需求依架構審查建議 I3。

### Swift Export 經 Run Script 直接整合

- App target 在 compile-sources 之前加「Run Script: Embed Kotlin Swift Export」，內容只呼叫 `apps/ios/scripts/embed-kotlin-shared.sh` (檢查 JDK 後執行 `./gradlew :bridge:embedSwiftExportForXcode`)，放在檔案裡才能單獨測試與審查，`ENABLE_USER_SCRIPT_SANDBOXING` 對 App target 設為 `NO` (Gradle 要寫 `shared/build`)。
- 腳本不設 input／output 清單、每次建置都執行 (與既有的 Crashlytics 腳本相同)，是否重做由 Gradle 的 up-to-date 判斷。原本的「設 input／output 讓 Xcode 判斷」未採用：清單漏列任何 Kotlin 或 Gradle 檔時 Xcode 會跳過腳本，App 編到舊的 Kotlin 產物而沒有任何訊息 (依架構審查建議 M8)。
- 同一個 target 只連結 Swift Export 的產物，不連結 Objective-C 匯出的 framework，避免載入兩份 Kotlin runtime。單元測試 bundle 使用 host App 內的 Kotlin 程式碼，不自己再連一份：連兩份時同一行程有兩份 Kotlin runtime 與兩個 Koin 容器，測試驗到的不是 App 那一份，而且不會報錯。以 `nm` 檢查測試 bundle 不含 Kotlin runtime 的符號；`SharedBridgeTests` 另由 App 模組的啟動函式建立全域容器，再從測試 bundle 呼叫一次 `initKoin()`，斷言回傳「已建立」，有兩份 runtime 時會變成建立成功而失敗 (依架構審查建議 M7)。檢查不過時 (靜態庫可能因測試檔 `import` 產生的模組而被自動連結)，先從測試 target 拿掉自動連結，讓符號由 host App 解析；仍不過就讓測試只經 App 模組的薄包裝呼叫共用程式碼、不直接 `import` 產生的模組。兩種做法都不行時停下來回報，不帶著兩份 runtime 往下做 (主對話代選)。
- 建置需要 JDK：本機與 CI 都用同一個釘選的 JDK 大版本 (25)，只寫在 `shared/gradle/gradle-daemon-jvm.properties`，Run Script 與 CI 都讀這個檔。`/usr/libexec/java_home -v 25` 找不到 25 時會回傳其他版本而且不報錯，所以腳本另外讀 JDK 的 `release` 檔核對；`JAVA_HOME` 指向其他版本時改找 25，不直接失敗。Android SDK：只建置 iOS 時不需要 (實測：沒有 `ANDROID_HOME` 與 `local.properties` 時建置成功)，Run Script 不檢查 (依架構審查建議 M4)。
- 決策來源：Swift Export 是使用者的決定；接法依官方文件。

### Koin 的組裝與 Swift 入口

- 組裝根在 `:bridge` 的 `commonMain`：`startSharedKoin(platformModules: List<Module>)` 組合三段模組清單：共用 (`coreModule`，之後各 change 依序加入)、iOS 專用 (`06` 起的匯入與遷移狀態，只在 iosMain 提供)、平台綁定 (各平台實作的能力介面)。模組清單是函式，每個容器都建立新的 `Module`：Koin 的單例存在 `Module` 裡，共用 `Module` 物件會讓獨立環境與全域容器用到同一批單例。Android App (`14`) 也依賴 `:bridge` 並呼叫同一個組合函式，`14` 不另建 `sharedModules` (主對話代選，架構審查後各 change 一致採用；依架構審查建議 M2)。Koin module 的定義都放在 `:bridge`，下層模組不依賴 Koin。`startSharedKoin` 與模組清單都是 `internal`，參數裡的 Koin 型別因此不會進 Swift 介面；各平台只經自己 source set 的入口呼叫。
- `androidMain` 的入口 (依第二輪 Android 審查 I3，寫法主對話代選；由 `14` 實作，`02` 只定形狀，因為 repo 還沒有 Android App 可以呼叫)：
  - `fun androidSharedModules(location: LedgerStorageLocation, platformModules: List<Module>): List<Module>`：回傳正式組裝用的完整模組清單，讓 `14` 的 JVM 測試能以同一組模組呼叫 `verify()`。
  - `fun startSharedKoin(context: Context, location: LedgerStorageLocation, platformModules: List<Module>)`：App 啟動時建立全域容器。
  - `fun makeSharedEnvironment(location: LedgerStorageLocation, platformModules: List<Module>, clockEpochMillis: Long?): AndroidSharedEnvironment`：以 `koinApplication {}` 建立隔離環境，instrumented 測試各用自己的資料庫目錄。
  - 三者都收 `05` 在 `:data` 宣告的 `LedgerStorageLocation`，iosMain 由 `06` 起以 `SharedConfiguration` 轉成同一個型別；Android 端可以看到 Koin 型別，Swift 介面看不到 androidMain。
- `iosMain` 提供：
  - `fun initKoin()`：建立 App 用的全域容器，只能成功呼叫一次 (重複呼叫是程式錯誤，在 Kotlin 端接住並回傳結果型別，不讓例外跨到 Swift)。
  - 不帶泛型的頂層取用函式 (例：`fun sharedClock(): Clock`)，取自全域容器。
  - `fun makeSharedEnvironment(clockEpochMillis: Long?): SharedEnvironment`：以 `koinApplication {}` 建立不影響全域容器的獨立環境，`SharedEnvironment` 以不帶泛型的成員提供同樣的取用 (例：`clock()`)；測試各自建立，之後 `06` 起加入資料庫目錄參數，讓每個測試有自己的共用資料庫 (依架構審查建議 M3，主對話代選，架構審查後各 change 一致採用)。未採用「只在測試提供重設全域容器的入口」：測試依字母順序在同一個行程執行，重設會讓並行或前後測試互相影響。
- Koin 的型別不出現在任何 Swift 程式碼；`iosMain` 以私有的 `KoinComponent` 物件取用全域容器。
- `verify()` 只檢查建構子參數，看不出「沒有任何類別依賴、但對外提供」的型別漏註冊；`CoreModuleVerifyTest` 另以一個列出所有對外型別的測試類別補上 (實測：移除 `Clock` 綁定時失敗)。
- `sharedClock()` 回傳的 `Clock` 屬於 Kotlin 標準函式庫，使用它的 Swift 檔要另外 `import KotlinStdlib`。
- 需要 Swift 提供的東西等第一次用到時才加：`06` 以值型別傳入儲存位置 (`initKoin(configuration:)`)，`09` 以 Swift 實作的平台介面 (第一個是寫回) 擴充成 `IosPlatformBindings`；名稱排序不需要 Swift，`04` 直接在 iosMain 註冊；本 change 不先放空介面或空設定。
- `BuyLedgerApp.init` 在建立 SwiftData 容器之前呼叫 `initKoin()`；單元測試 host 不跑 App 啟動流程，需要共用物件的測試以 `makeSharedEnvironment` 建立自己的環境，`SharedBridgeTests` 以一個測試驗證全域入口。
- 決策來源：Koin 與 Swift 入口規則是使用者的決定；組裝根、測試環境、初始化時點與綁定介面的引入時點由主對話代定。

### 注入的時間與識別碼

- 共用模組裡讀「現在時間」與產生識別碼都經注入的 `Clock` (kotlin.time) 與 `IdGenerator` 介面，不直接呼叫 `Clock.System` 或 `Uuid.random()`；正式實作只在 Koin module 註冊處出現。這是 root `CLAUDE.md`「環境相依性與依賴注入」在 Kotlin 端的對應。
- 決策來源：既有 repo 規則。

### 正規化十進位字串的 Kotlin 實作

- `:core-model` 以 `kotlin-multiplatform-bignum` 的 `BigDecimal` 實作與 `01` 相同的正規化字串規則 (`CanonicalDecimal.format(BigDecimal): String`、`CanonicalDecimal.parse(String): BigDecimal?`，解析失敗回 `null`)，測試用 `01` 的範例表。這是之後公式 (`04`) 與資料庫 (`05`) 共用的基礎，也是本 change 唯一的「真內容」，避免 `:core-model` 是空模組。
- `BigDecimal` 不跨到 Swift；`:bridge` 提供 `fun normalizeDecimalString(value: String): String?`，讓 Swift 測試能驗證兩端的正規化結果一致。
- 決策來源：主對話代定 (函式庫是計畫指定的 `kotlin-multiplatform-bignum`)。

### CI 的共用模組 job

- 新增三個 job：`changes` (ubuntu) 判斷這次有沒有改到 `shared/` 或 `.github/`；`shared-tests` (ubuntu) 跑所有模組的 Android host 單元測試 (含 Koin `verify()`)、`checkModuleLayers` 與 `build-logic` 自己的測試，每次都執行；`shared-ios-tests` (`xcode-27`) 只等 `changes`，有改到時才跑 `iosSimulatorArm64Test` 與 `checkSwiftInterface` (不需要 Xcode 的環境變數)。手動觸發或找不到基準提交時一律視為有改到。兩個測試 job 互不等待，其中一個失敗時另一個照樣有結果。
- `push` 的觸發分支加上 `features/kmp-3.0.0`：PR 只讀得到自己與目標分支存下的快取，目標分支沒有執行過時每個新 PR 都要重新下載編譯器；出 build 的分支也因此在每次合併後檢查一次。`13` 把 feature branch 併回 `main` 後移除。
- 安裝 JDK 與還原快取的步驟寫成 repo 內的 composite action `.github/actions/setup-shared-build`，新增的兩個 job 與既有的 `ios-unit-tests`、`ui-regression` (Xcode 建置會跑 Gradle) 都用它：`actions/setup-java` 釘 JDK 25 並開啟內建的 Gradle 快取，macOS 另以 `actions/cache` 快取 `~/.konan` (Kotlin/Native 編譯器與相依，依架構審查建議 M8)，快取鍵只含 Kotlin 版本，改其他套件的版本時不失效。
- 不需要任何 repository secret，符合 `ci-guardrails` 的既有需求。
- 決策來源：主對話代定。

## Implementation Contract

- **建置**：在乾淨 clone 中，`cd shared && ./gradlew check` 成功 (含 Android host 測試、iOS 模擬器測試、`checkModuleLayers` 與 `checkSwiftInterface`)；`mobilebuildmcp simulator build` 以 `BuyLedger` scheme 建置 iPhone 17 (iOS 27.2) 成功，建置 log 中出現 `embedSwiftExportForXcode`；第二次建置在 `shared/` 沒有改動時 Gradle 任務為 up-to-date。
- **模組分層**：暫時讓 `:core-model` 宣告依賴 `:bridge` 時 `checkModuleLayers` 失敗並指出該依賴 (變異驗證後還原)。
- **Swift 介面**：`import BuyLedgerShared` 後可呼叫 `initKoin()`、`sharedClock()`、`makeSharedEnvironment(clockEpochMillis:)`、`normalizeDecimalString(value:)`；介面摘要已提交，以 Release 產生並涵蓋每個產生的 Swift 模組；不經 Xcode、直接在終端機執行 `./gradlew :bridge:checkSwiftInterface` 成功；Swift 程式碼中沒有以 `Koin` 開頭的識別字與 `get<` (以 `grep` 驗證，`initKoin` 不算)；暫時在 `:bridge` 加一個回傳 `BigDecimal` 的 public 函式時 `checkSwiftInterface` 失敗；暫時讓 `:bridge` 的公開函式回傳宣告在 `:core-model`、帶 `BigDecimal` 屬性的類別時同樣失敗，並指出該類別所在的模組。
- **正規化一致**：`SharedBridgeTests` 以 `01` 的範例表呼叫 `normalizeDecimalString(value:)`，結果與 Swift 端 `01` 的轉換完全相同。
- **Koin 驗證**：Android host 測試對 `coreModule` 呼叫 `verify()` 通過；刻意註解掉一個綁定時 `verify()` 失敗 (變異驗證)。iOS 模擬器測試呼叫 `initKoin()` 後呼叫介面摘要列出的每個取用函式不崩潰；兩個以不同固定時間建立的 `SharedEnvironment` 各自回傳自己的時間，全域容器不受影響。
- **單一 Kotlin runtime**：測試 bundle 的 `nm` 輸出沒有 Kotlin runtime 的符號，結果寫進 `shared/README.md`。
- **啟動**：App 正式模式在模擬器啟動到根畫面，`initKoin()` 只執行一次；`RootNavigationLaunchUITests` 通過。
- **失敗模式**：JDK 缺少時 Run Script 以明確訊息失敗 (例如「找不到 JDK，見 shared/README.md」)，不讓 Xcode 只顯示 Gradle 的堆疊；Android SDK 若為必要，同樣處理。
- **範圍外**：公式、資料庫、Swift Export 行為驗證、Android App、畫面、發版流程 (已在 `01`，本 change 只把新的建置腳本加進檢查清單)。

## Risks / Trade-offs

- [每次 Xcode 建置都多跑 Gradle，增量建置變慢] → 由 Gradle 的 up-to-date 與設定快取判斷是否重做；量測 `shared/` 沒改動時的增量建置時間並記錄 (預估增加數秒，屬估計，task 3.3 量測確認)。
- [關閉 App target 的 user script sandboxing 放寬了所有 Run Script 的寫入範圍] → App target 只有 Crashlytics 與本腳本兩個 Run Script，在 PR 描述明確說明。
- [Swift Export 是 Beta，產生的介面可能隨 Kotlin 修補版改變] → Kotlin 版本在 version catalog 釘死到修補版；升級另開 PR，介面摘要的 diff 與 `SharedBridgeTests` 一起審查。
- [「走得到的宣告才匯出」與 `HIDDEN` 的實際效果未驗證] → `03` 驗證；內部宣告意外對 Swift 公開時介面摘要會出現差異，`checkSwiftInterface` 先失敗，不會無聲通過；Swift 不能實作其他模組的介面時走「只有 :bridge 對 Swift 可見」的退路。
- [公開 API 誤提到隱藏模組的型別，執行期才終止] → 摘要看得到宣告的簽名，審查時對照 `:domain` 的型別 (`04` 建立 `:domain` 時加上自動檢查)；`SharedBridgeTests` 逐一呼叫取用函式，提到隱藏型別的函式會在測試中終止。
- [CI 的 macOS runner 跑 Kotlin/Native 編譯很慢] → iOS 模擬器的 Kotlin 測試只在 `shared/` 或 `.github/` 有變動時執行，Android host 測試每次都跑；`~/.konan` 快取。
- [SwiftUI Preview 也會觸發 Run Script] → 預覽建置若因此明顯變慢，記錄在 `shared/README.md` 並評估以 `ENABLE_PREVIEWS` 判斷略過 (略過時預覽仍要能使用上一次的產物)。
- [Debug 建置重新連結時多出約 300 個 `could not open …libBuyLedgerShared.a(…)` 警告] → 來源是 `dsymutil` 讀不到 Kotlin 標準函式庫預先編好的物件檔，我們自己的 Kotlin 程式碼、Koin 與 bignum 的除錯符號都在，Release 沒有這些警告而且 dSYM 含 Kotlin 符號 (實測)。App target 的 Debug 也產生 dSYM 是 Crashlytics 腳本的要求，不為此更改；寫進 `shared/README.md` 的排錯。

## Migration Plan

- 合併後的 feature branch 建置需要 JDK 25；`apps/ios/README.md` 的開發環境設定先更新再合併。
- 回退：revert 本 change 的 PR 即可，沒有資料遷移。
