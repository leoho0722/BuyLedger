KMP 遷移第 10 個 change (Phase 4 第二段)，在 `kmp/phase-4-shared-presentation-10` 實作，自 `09` 的 PR 分支頂端切出。

**分工**：主對話負責整合、建置、測試與提交，可以把不重疊的部分交給實作子代理；審查者規則同 `01` tasks 開頭，UI 部分依 `ios-hig-ui-ux` skill 檢查。每個提交各自一道審查閘門 (一次只審一個提交)。

**提交與 PR**：審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；CI 與審查都通過後，合併進 `features/kmp-3.0.0` 的 PR 由主對話合併，合併進 `main` 的由使用者決定 (`kmp-migration-governance`「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

**task 數超過 15 的理由**：共 18 個。四組 feature 各分成換 Store 與套 LeoKit 兩個 task，加上 `:capabilities` 的建立、第二個試點的閘門與文件、驗收、收尾；拆成兩個 change 會讓平台能力與第一個使用者分開審查。

**平行組**：3.1、4.1、5.1、6.1 的 Kotlin Store、外觀類別、測試與 Swift 改接由實作子代理平行寫，各寫一組 (檔案不重疊，範本是 `09` 的客戶頁)，主對話整合、建置與測試；四組共用的父層檔案 (`RootFeature.swift`、`MoreFeature.swift`、`OrdersFeature.swift`) 由主對話合併，`Destination.kt` 只在檔案末端新增 case。Store 改接合成一批提交，套 LeoKit 每組一個提交 (`decisions.md` 的 P1、P3)。各 task 改的檔案：

- 2.1：`shared/capabilities/` (新)、`shared/presentation/`、`shared/bridge/` 的建置設定、`shared/build.gradle.kts` 的模組表。
- 2.2：`apps/ios/BuyLedger/Core/Platform/`、`Features/AISummary/Data/`、`Features/App/Data/`、`App/` 的組裝根與啟動順序 (`AppLaunchConfigurator.swift`、`BLUITestHarness.swift`)、`shared/bridge/` 的 `IosPlatformBindings` 與各模組的註冊、對應的 Swift 與 Kotlin 測試。
- 2.3：`shared/fixtures/platform/` (新)、`apps/ios/BuyLedgerTests/` 的案例表測試、`shared/capabilities/` 的測試。
- 3.1：另改 `Shared/SharedStore/` 的宿主 (焦點)、`shared/data/` 的主檔目錄查詢來源與 `shared/bridge/src/iosDebugMain/` 的故障入口。4.1：另改 `shared/data/` 的開團查詢來源與對應的故障入口。
- 3.x 至 6.x：各組的 `shared/presentation/` Store、`apps/ios/BuyLedger/Features/<Feature>/`、父層檔案、snapshot 參考圖、`VisualTokenScanTests` 的允許清單。
- 7.1：`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`shared/CLAUDE.md`、`shared/fixtures/parity/README.md`。

**每組的固定步驟**：換 Store 提交 (Kotlin Store 與測試、`:bridge` 建立它的函式與「逐一建立一次」的測試、Swift `ViewState` 與對映、宿主、輸出轉成父層 action 的單一函式與「關閉時補送和 `.delegate` 得到同一個 action」的測試、刪 TCA reducer 與測試、對照表、snapshot 不更新參考圖即通過、審查通過後提交) → 套 LeoKit 提交 (畫面改用 LeoKit、只更新該組參考圖、從 `VisualTokenScanTests` 允許清單移除該組檔案、`Guards` 通過、UI automation 實測、審查通過後提交)。

## 1. 開工閘門

- [x] 1.1 開工條件：`09` 的 PR 已開，CI 與獨立審查都通過；本分支自它的分支頂端切出。`09` 還沒合併、build 還沒實機確認都不擋開工，合併前的條件在 7.4 核對。讀 `shared/README.md` 的互通結果表，確認「Swift 以 `async` 實作 `suspend` 成員」與取消的結果在目前的 Kotlin 版本沒有改變 (design「平台能力放在 `:capabilities`，介面只留原始能力」依它設計)；檢視 `09` 的 Store、宿主與 `ViewState` 寫法對六個畫面是否夠用 (列出缺口)，有缺口先擴充 `:presentation` 並跑 `CustomersStoreTest`；抄下 `09` 量測後選定的金額換算寫法。`09` 的 PR 之後又有修正時，把它的分支併入本分支並重跑受影響的測試。驗證：紀錄列出 `09` 的 PR 與切出的提交、結論、缺口與處理、選定的換算寫法。
- [x] 1.2 [after: 1.1] (要先知道 `09` 實際採用的寫法) 開工前先處理的審查項目：逐項定案並以 `/spectra-ingest` 改 design 與 spec 後，才進 2.1。驗證：每一項的完成條件成立，`spectra validate` 通過，紀錄寫明採用的方案與未採用的理由。
  - 常駐分頁何時建立 Store、輸入欄位的文字與焦點由誰持有，已由 `09` 定案並寫進 design「搬移的組別、宿主形狀與 Root 流程的改接」，這裡不再討論；測試在 3.1、3.2、4.1。
  - **換算結果的位數** (design「搬移的組別、宿主形狀與 Root 流程的改接」第一組、task 3.1)。問題：共用的換算函式回傳 50 位有效位數的商，Swift 的 `Decimal` 只有 38 位；直接放進狀態時，兩邊的尾數不同，而且超過 `CanonicalDecimal` 的 38 位上限，存不進資料庫也交不給 Swift。使用者已決定維持現在 iOS 的計算結果 (2026-12-25)：換算結果進入狀態之前，向零捨去到 38 位有效位數，和 Swift `Decimal` 的除法相同；只在一個函式處理，報價與匯率頁共用。完成條件：design 寫明位數、方式與使用者的決定；`FxStoreTest` 有除不盡的匯率案例，Swift 與 Kotlin 的對照案例比較畫面顯示的金額與前 30 位數字。換算之後的加總與乘積仍可能超過 38 位 (例如整數位變多)，計算時不截斷，交給 Swift 或輸出之前以 `LedgerDecimal.truncatedToCanonicalDigits` 捨去；`QuoteStoreTest` 有 1,200 日圓以 4.75 換算加國際運費 800 元的案例。
  - **還在 Swift 的規則** (task 3.1、4.1)。`04` 只搬公式，下列成員還沒有 Kotlin 版本：費用欄位的 `OrderFeeEntry.inputValue`、`ratePercentage`、`replacingInputValue` (`11`、`12` 也會用)；`QuoteFeature` 對商品金額、三種運費與目標毛利的「不小於 0」限制 (`:domain` 的 `QuoteInput` 要求輸入不小於 0，違反時建議售價可能差 10 元)；成本長條的比例 `costShare(of:)` (總成本不足 1 元時以 1 當分母)；近期訂單的 `LedgerOrder.itemSummary`；報價與分析各自的成本明細標題與顏色。建議：費用欄位的三項、`costShare(of:)` 與 `itemSummary` 搬到 `:domain`，輸入限制放進 `QuoteStore` 處理意圖的地方，標題與顏色留在平台端。完成條件：3.1、4.1 的對照表列出每一項的去處；費用欄位的三項有 Swift 與 Kotlin 結果相同的案例；`QuoteStoreTest` 有五個欄位輸入負數與總成本 0.5 元的案例。

## 2. 平台能力

- [x] 2.1 [after: 1.2] (互通結果先確認，審查項目先定案) 依 design「平台能力放在 `:capabilities`，介面只留原始能力」建立 `:capabilities` 模組：8 個能力介面、`SecretText`、推送型別、`Flow` 包裝、`AppEnvironmentEventBus`；依「偏好設定的共用規則與雙向同步」加入 `PreferencesCodec`、`PreferencesRepository`、`AiSummaryProviderOption` 目錄；依「AI 摘要的時間上限、截斷與金鑰」加入 `AiCredentialResolver`；型別名稱依「命名」(能力介面不用 `Store` 後綴)。`:presentation` 依賴它，`:bridge` 經 `startSharedKoin` 的平台綁定段註冊；`checkSwiftInterface` 的摘要加入 `:capabilities` 對應的產生模組。讓 spec「Platform capabilities reach shared stores through platform interfaces」的 Kotlin 部分成立。驗證：`cd shared && ./gradlew :capabilities:allTests checkModuleLayers` 0 失敗；包裝的測試涵蓋完成、失敗、取消時實作收到取消而且之後的片段不再送出；`SecretText` 的 `toString()` 不含原文。
- [x] 2.2 [after: 2.1] (Swift 實作 2.1 宣告的介面) 依 design「平台能力放在 `:capabilities`，介面只留原始能力」、「啟動順序」與「Swift 端的放置」新增 Swift 平台實作 (`Core/Platform/` 的通用實作、`Features/AISummary/Data/` 與 `Features/App/Data/` 的實作)，`09` 的 `IosPlatformBindings` 在 `storeFaultReporter` 之外依能力加網路、AI、裝置三組，由 `App/` 組裝根建立並傳給 `initKoin(configuration:bindings:)`，`makeSharedEnvironment(configuration:bindings:requiresWriteBack:)` 的測試呼叫端一起補上。寫回不在綁定裡，不改 `attachWriteBack(_:)`。`BLUITestHarness.prepareIfNeeded()` 拆成不需要資料庫的前半與建立測試資料庫的後半，前半移到 `startSharedContainer` 之前；平台實作在被呼叫時才取用底層的 Service。驗證：Koin `verify()` 通過；Swift 實作的單元測試 (以假的底層 Service) 涵蓋成功、每種失敗分類、取消後立刻返回、`UserDefaults` 變更會呼叫推送物件，以及建立平台實作時沒有取用底層的 Service；重設後啟動時，Koin 啟動時讀到的偏好是預設值；`BLUITestConfigurationUITests` 與 `LayerBoundaryTests` 0 失敗。
- [x] 2.3 [after: 2.2] (案例表的 Swift 測試要用 2.2 的實作，Kotlin 測試要用 2.1 的規則) 依 design「偏好設定的共用規則與雙向同步」與「平台能力放在 `:capabilities`，介面只留原始能力」的規則歸屬，由 Swift 錄製 `shared/fixtures/platform/preferences-cases.json`、`currency-catalog-cases.json`、`exchange-rate-cases.json` (含回應文字 `4.7123` 讀成 `4.7123` 的案例)，Kotlin 端以 `05` 擴充的對照檔外掛讀取 `shared/fixtures/platform/`，新增 `SettingsServiceCaseTests`、`PreferencesCodecTest`、`AiSummaryProviderCatalogTests`。讓 spec「User preferences keep their keys and formats」與「Rules behind platform capabilities live in shared code or in a shared case table」的案例表部分成立。驗證：兩邊對 `preferences-cases.json` 都 0 失敗；月目標 `0`、`12345.67`、`10000000` 來回不變；三份案例表都在 Swift 端驗證通過；供應商目錄兩邊相同。
  - spectra-exclude: shared-presentation-store / Testing an Android currency catalog implementation | Android 的實作由 `14` 建立，本 change 沒有對象；案例表在本 change 錄好，`14` 的測試以同一份驗證
  - spectra-exclude: shared-presentation-store / The network module implements a capability | 同上，模組的依賴方向由 `checkModuleLayers` 檢查

## 3. 第一組：匯率與報價 (第二個試點)

- [x] 3.1 [after: 2.3] (用 2.x 的匯率與幣別能力) 開始前先核對 `09` 的按鍵量測已在實機 (iPhone 12) 通過門檻，還沒通過時先完成它：之後的畫面都照抄同一個寫法。依 design「搬移的組別、宿主形狀與 Root 流程的改接」的第一組換 Store：
  - `FxStore`、`QuoteStore` (併入 `QuoteRateFeature`，報價改用 `QuotePricing`，匯率頁的換算金額使用同一個 `:domain` 換算函式)，選擇器依「畫面內的選擇器與 alert 由 Store 狀態表示」放進 Store 狀態。
  - `MoreFeature.Path` 的 `fx`、`quote` 改為 `SharedStoreElementFeature` 並列入 `sharedStores`；兩個 `ViewState` 與兩個 `…StoreFactory`，金額換算照抄 `09` 選定的寫法。
  - 在 `LedgerQueries` 加主檔目錄的查詢來源與它的讀取介面，`QuoteStore` 直接訂閱；`:bridge` 的 `iosDebugMain` 加 `lookups` 與 `exchangeRatesDelayed` 的故障入口。
  - 宿主加 `focusedField`、`SharedViewState` 的 `resolvedFocus(from:current:)` 與 `sharedFocus(_:host:)`。
  - 依「Swift 公式退場」刪除報價的 Swift 計算與 `quote-pricing` 的 Swift 對照測試，讓 spec「A fixture outlives the Swift implementation of its subject」對 `quote-pricing` 成立。
  - 驗證：依本檔開頭「每組的固定步驟」；`QuoteStoreTest` 涵蓋併入的匯率子層與四個選擇器；`FxStoreTest` 含 33 日圓以 4.4 換算為 7.5 (`quote-pricing-formula`)；`quote-pricing` 的 Kotlin 對照測試通過；對照表中每個被刪的焦點測試都對到宿主或畫面的測試；`resolvedFocus` 的測試涵蓋聚焦的欄位消失、不變與換欄；使用這兩個故障入口的 UI 測試結果不變；同一個容器同時取用訂單與主檔兩個查詢來源時，各自讀到正確的內容。
  - 量測輸入時的重算 (`09` 整體審查交接)：以 `SharedStoreHostPerformanceTests` 的方法，在報價畫面連續輸入金額與利潤率，記錄每按一鍵主執行緒忙碌的時間，並和 2.8.0 的 TCA 畫面以同一個操作比較。變慢或超過 100 毫秒時，把畫面拆成只收自己欄位值的子 view 再量一次；採用的寫法寫進 `apps/ios/CLAUDE.md`，數字寫進 `shared/README.md`。
- [ ] 3.2 [after: 3.1] (按鍵量測通過才請使用者確認) 依 design「搬移的組別、宿主形狀與 Root 流程的改接」的第二個試點條件驗收：使用者在 `12` 的 build 於報價各金額欄連續輸入數字，包含「12.5」、清空、沒有輸入就離開與換欄。和 `12` 的 7.5 同一次進行 (`09` 的 G8)。驗證：游標不跳，清空與還原的行為與 2.8.0 相同 (使用者回報)；不通過時以 `kmp/phase-4-fix-<m>` 修正 Store 或宿主，重出 build 後再確認。按鍵量測已通過，3.3 之後的 task 不等這項確認。
- [x] 3.3 [after: 3.2] (同一組畫面，接上共用 Store 之後才套) 套 LeoKit：匯率與報價畫面。讓 spec `dynamic-type-adaptation`「大金額維持一行」的情境對匯率結果與建議售價成立 (S10)。驗證：依「每組的固定步驟」；最大字級的 snapshot 以六位數以上的金額確認維持一行、沒有截斷；UI automation 實測匯率查詢、幣別切換、報價輸入與建議售價 (截圖紀錄)。

## 4. 第二組：總覽與分析

- [x] 4.1 [after: 3.3] (前一組通過才開始，且同改 `RootFeature.swift`) 換 Store：`DashboardStore`、`InsightsStore` (依 design「環境訊號與帳本曆法」訂閱事件、每次計算讀 `LedgerCalendarSource`)，`RootFeature.State` 的 `dashboard`、`insights` 改為可空的 `SharedStoreElementFeature` 狀態，由 `.onChange(of: \.launch.gate)` 在關卡變成 `ready` 時建立；在 `LedgerQueries` 加開團的查詢來源，並加 `campaigns` 的故障入口；依「搬移的組別、宿主形狀與 Root 流程的改接」刪除 `refreshDateContexts` 對兩頁的寫入、Root `onChange` 的月目標與訂單寫入及 `ProjectionWriteBoundaryScanner` 的登記，`Destination` 加四個 case 並轉成既有委派；依「Swift 公式退場」刪除 `Features/Dashboard/Domain/`、`Features/Insights/Domain/`、逐月的公式對照 (`DashboardFormulaProbe`、`MonthlyFormulaProbe` 與共用模組的逐月入口) 與 `dashboard-stats`、`insights-stats` 的 Swift 對照測試，新增 `InsightsStoreParityTests`；公式對照的測試改成只涵蓋逐筆訂單。讓 spec「Date-dependent shared stores follow the device calendar and environment events」成立。驗證：依「每組的固定步驟」；`grep -rn "struct DashboardStats\|struct InsightsStats" apps/ios/BuyLedger` 沒有結果；Kotlin 對照測試與 `InsightsStoreParityTests` (含同分) 通過；Store 測試涵蓋跨日與改時區後重算；Root 測試確認 `ready` 之前沒有建立任何 Store、變成 `ready` 時兩個各建立一次、重複的 `ready` 不重建；在 TCA 設定頁改月目標後總覽立即反映 (UI automation)；改過月目標再以重設的參數啟動時，總覽顯示預設的月目標 (UI 測試)。
- [x] 4.2 [after: 4.1] (同一組畫面，接上共用 Store 之後才套) 套 LeoKit：總覽與分析畫面 (圖表與熱度圖留在 App 設計系統、改用 LeoKit tokens)。讓 S10 的規則對總覽的淨利與指標成立。驗證：依「每組的固定步驟」；最大字級的 snapshot 以六位數以上的金額確認維持一行、沒有截斷；UI automation 實測總覽本月數字、走勢、分析趨勢與熱度圖，並在模擬器改時區後回到 App 看到日期更新 (截圖紀錄)。

## 5. 第三組：AI 摘要

- [x] 5.1 [after: 4.2] (前一組通過才開始) 依 design「AI 摘要的時間上限、截斷與金鑰」換 Store：`AiSummaryStore` (帶參數的工廠，串流經推送物件、30 秒上限與截斷在 Store)，`OrdersPresentationFeature.Destination.aiSummary` 改為 `SharedStoreElementFeature` 並列入 `sharedStores` (含佇列中還沒呈現的)，`OrdersFeature` 改經 `AISummaryStoreFactory` 的工廠依賴建立。讓 spec「Rules behind platform capabilities live in shared code or in a shared case table」對 AI 摘要成立。驗證：依「每組的固定步驟」；`AiSummaryStoreTest` 以虛擬時間涵蓋串流、完成、失敗、未設定金鑰、逾時有內容與無內容、關閉時取消；以假金鑰字串搜尋測試輸出沒有結果；以替身連續送 500 個片段，對映時間總和寫進紀錄。
- [x] 5.2 [after: 5.1] (同一組畫面，接上共用 Store 之後才套) 套 LeoKit：AI 摘要畫面。驗證：依「每組的固定步驟」；UI automation 以 UI 測試替身實測串流與取消 (截圖紀錄)。

## 6. 第四組：設定

- [x] 6.1 [after: 5.2] (前一組通過才開始，且同改 `MoreFeature.swift`) 換 Store：`SettingsStore` (讀寫 `PreferencesRepository`、經 `BiometricAuthenticator` 啟用 App 鎖、alert 在 Store 狀態、工廠參數 `showsMigrationStatusEntry` 與 App 版本)；`MoreFeature.Path.settings` 改為 `SharedStoreElementFeature` 並列入 `sharedStores`，輸出 `preferencesChanged` 轉成既有委派、目的地 `MigrationStatus` 推入 `06` 的狀態頁 (狀態頁不改，依 design「資料遷移狀態頁維持 Swift」)。讓 spec「User preferences keep their keys and formats」對設定畫面成立。驗證：依「每組的固定步驟」；變更預設幣別後 UserDefaults 的值與遷移前寫入的值相同 (單元測試)；訂單新增表單的預設幣別跟著變 (UI automation)。
- [x] 6.2 [after: 6.1] (同一組畫面，接上共用 Store 之後才套) 套 LeoKit：設定畫面 (資料遷移狀態頁不在範圍)。驗證：依「每組的固定步驟」；UI automation 實測設定變更後重啟仍保留、App 鎖開關、從設定頁進入資料遷移狀態頁 (截圖紀錄)。

## 7. 文件、驗收與收尾

- [x] 7.1 [after: 6.2] (文件寫最終狀態) 更新 `apps/ios/README.md`、`apps/ios/CLAUDE.md`、`shared/CLAUDE.md` (平台能力一覽與形狀、留在 Swift 的匯率與幣別清單規則逐條列出、依 design「命名」寫 `Store` 後綴的例外、平台能力只經 `IosPlatformBindings`，寫回不在其中；輸入文字與焦點的分界；新增查詢來源與故障入口的位置；Swift 公式退場後 fixture 由 Kotlin 維護)、`shared/fixtures/parity/README.md` (哪些主題已只剩 Kotlin) 與 `shared/fixtures/platform/` 的說明。依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：主對話內容審查；紀錄寫明結論。
  - spectra-exclude: kmp-migration-governance / Opening Phase 3 too early | 合併與出 build 的流程，由人與 GitHub 執行，App 的測試觀察不到；`08` 的 4.6、4.7 核對並記錄
  - spectra-exclude: kmp-migration-governance / The shadow phase covers every listed operation within a few days | 同上；`08` 的 4.6 以資料遷移狀態頁的回報記錄
  - spectra-exclude: kmp-migration-governance / The primary-store build covers every listed operation within a few days | 同上；`09` 的 11.9 以資料遷移狀態頁的回報記錄
  - spectra-exclude: kmp-migration-governance / The shadow phase finds a problem while a later change is in development | 同上；觀察期出現不符時才會發生
  - spectra-exclude: kmp-migration-governance / Starting Android before the iOS release change | 開工與合併的順序，由 `14` 的 1.1、`13` 的合併紀錄核對
  - spectra-exclude: kmp-migration-governance / A finding contradicts a later design | 規劃的流程，發現時以 ingest 改後面 change 的文件，提交紀錄即為證據
- [x] 7.2 [after: 7.1] (驗收在文件完成後的最終狀態上跑) 主對話跑全部 iOS 單元測試、snapshot、受影響的 UI 測試類別 (六個畫面、匯率與主檔目錄的載入失敗、Root 導覽，類別名稱列在紀錄) 與 `cd shared && ./gradlew check`。驗證：全部 0 失敗且執行數大於 0。
- [x] 7.3 [after: 7.2] (每個提交的閘門只看一個提交，開 PR 前還要審過整體) 審查本 change 的整體 diff：未參與實作的子代理執行 `/code-review`，`fable-arch-reviewer` 另外審架構 (新增 `:capabilities` 模組與平台能力介面)，讓 `kmp-migration-governance` 的「Every pull request of a phase branch is reviewed independently before it opens」成立。驗證：審查者、每項發現與取捨寫進紀錄；必修項目修正並重跑受影響的測試。
- [ ] 7.4 [after: 7.3] (審查後才能合併) 依 design「收尾順序」：開 PR (描述寫明要先合併 `09` 的 PR) → 核對合併條件：`09` 已合併，`11`、`12` 的 PR 也都只差「前一個 PR 已合併」→ CI 通過後由主對話合併進 feature branch → 使用者在 `12` 的 build 逐畫面確認 (和 `12` 的 7.5 同一次) → 和 `09`、`11`、`12` 依序在短命分支 archive 並開 PR，由主對話合併。本 change 不單獨出 build，版號、備份與回退目標的到期日都在 `12` 的 7.5。驗證：紀錄寫明每項合併條件的結果；PR 的 CI 通過；使用者實機確認 (使用者回報)；archive 的 PR 合併。
