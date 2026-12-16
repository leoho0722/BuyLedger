## Context

- ios-dev-kit 8.2.0 `coding-style.md`「命名空間以成員為單位判斷」要求收納共用函式的無 case enum 逐一檢查成員：
  - 只被一個型別呼叫的成員，搬回該型別。
  - 沒有呼叫端的成員，連同只測它的測試刪除；仍有 `#Preview` 引用的成員不刪，先問使用者。
  - 呼叫型別的算法：
    - 正式程式碼只算正式呼叫端，`#Preview` 與 `PreviewProvider` 不算。
    - 往上追到不是命名空間的型別；遇到 `<Name>Records` 就停在那裡。
    - 同一頂層型別與它的巢狀型別 (例如 Feature 與 `State`) 算同一個呼叫型別，成員寫在讀寫它的型別本體，不另開 `extension Outer.Nested`。
    - 同一型別分散在不同檔的 `extension DependencyValues` 算多個型別。
  - 正式程式碼裡只對 Apple 系統框架型別做通用運算的成員，呼叫端能依賴 Core 時，改寫成 `Core/Extensions/` 的擴充，不搬回呼叫端。
- 2026-11-22 以 HEAD `1d7ba741`、kit 8.1.0 做唯讀盤點，計數都是腳本實測：
  - t17 盤正式程式碼：61 個頂層無 case enum，62 個成員要搬 (含刪除 1 個)，另有約 70 個 private helper 跟著搬。
  - t1p 盤測試 target：101 個命名空間，以及正式成員搬動後要跟著改的測試。
  - 原始盤點只存在 session scratchpad，與本 change 有關的事實都寫在本文件與 tasks。
- 範圍超出一個 change，使用者 2026-11-22 決定拆成三個依序進行的 change (見第一個決策)。
- 同日送 kit 8 個條文缺口：
  - K1 回傳 `LocalizedStringResource` 的格式化 helper。
  - K2 系統樣式的便利存取子。
  - K3 需要 `AppLanguage` 的通用樣式放哪裡。
  - K4 Feature 與巢狀 `State` 算幾個型別。
  - K5 搬成 private 後擁有者測不到。
  - K6 Guards 掃描器的位置。
  - K7 參數化測試資料命名空間的其他成員。
  - J1 `#Preview` 算不算呼叫型別。
- 本 change 原本只收不受這 8 題影響的項目。
- kit 8.2.0 (2026-11-24，`5bc44b4`) 定案這 8 題。主對話 2026-11-25 核對，本 change 已寫的決定只有 `LocalizationSourceScanner` 一項衝突 (規劃審查發現，已移出，見 Non-Goals)，其餘不衝突：
  - 要刪的 `SidebarBadgeCounts.accessibilityValue` 沒有 `#Preview` 引用 (grep 實測只出現在它自己的檔案)。
  - `activeOrderCount` 與 `aiSummaryModelCandidates` 寫在 `State` 本體，符合巢狀型別的算法。
- 定案後屬本 change 範圍的兩項 (K5 的 `PhotoDataProcessor`、K6 的 `SnapshotTestSupport`)，使用者 2026-11-25 依主對話建議執行 `/spectra-ingest` 併入；其餘項目的歸屬見 Non-Goals。

## Goals / Non-Goals

**Goals:**

- 下列成員依條文搬回唯一的呼叫型別或刪除，畫面、資料與錯誤行為不變：
  - `FeeBackfill`、`PersistenceStoreQuarantine`、`InsightsTrend`、`FxRates`、`SidebarBadgeCounts`。
  - `AppLogger.inference`、`FeeItemRules.normalized`、`AISummaryModelCatalog.candidates`。
  - `BLUITestErrorFactory` 與 `BLUITestStubs` 中只有單一呼叫型別的成員。
- `FxRateSnapshot.fallback` 改成唯讀 computed `static var`。
- `LookupRecordDispatch` 改名為 `LookupCatalogRecords`。
- 測試 target 的兩個小項 (`iosRootURL`、`LoadStateSampling`)。
- 「進行中」的訂單狀態集合收成 `OrderStatus.activeStatuses`。
- `PhotoDataProcessor` 改寫成 `Data` 擴充，`SnapshotTestSupport` 搬進 `Support/` 並改用主題名稱。
- `FeeBackfillTestSupport` 依新的受測型別改名 `FeeBackfillRecordsTestSupport`。
- 直接測被搬走成員的測試改經擁有者驗證，情境與預期值逐條保留。
- `persistence-error-contract` 的兩條需求改以資料庫的隔離操作為主詞。

**Non-Goals:**

- **格式化 helper 改寫成 `FormatStyle`，屬 `03-ios-dev-kit-format-styles`**，範圍如下：
  - 9 個 `*Formatters` 與 `CurrencyDisplayName`。
  - `*Formatters` 檔內不是格式化的成員 (`InsightsFormatters.trendBars`、`costDonutSlices`、`weekdayLabels`，以及 `QuoteFormatters.costShare`)。
  - `CampaignDateSectionBuilder` 與 `CampaignDateSectionBuilderTestSupport.makeContext(now:)`：使用者 2026-11-22 決定放 `03-ios-dev-kit-format-styles`。J1 定案後，`CampaignSectionList` 的兩個 Preview 改走擁有者對外的成員 (kit 8.2.0 J1 的例子是建立 `State` 後讀 `dateSections`)。
  - kit 8.2.0 的 K1 (挑選或組合文案的 helper 照成員規則判斷、搬進 `State` 時回傳 `LocalizedStringResource`)、K2 (系統樣式的便利存取子)、K3 (`Shared/` 屬 Core 層級，樣式放 Core 層級的 Formatters)。
  - K1 會推翻 `string-catalog-warning-cleanup` 的決策 1a (使用者 2026-11-07 核准 `QuoteFormatters`、`OrderFormatters` 各一個回傳完整句子 `String` 的個案例外)，`03-ios-dev-kit-format-styles` propose 時經使用者同意才推翻。
- **Orders 的命名空間解散，屬 `04-ios-dev-kit-orders-namespaces`**，範圍如下：
  - `OrdersFilterOperations`、`OrdersBatchOperations`、`OrderListInteraction`、`OrdersContainerPlan` 等。
  - kit 8.2.0 K4：`syncCommittedSelection` 改成 `State` 本體裡非 private 的 `mutating func`。
  - 測試 target 的 `OrdersContainerPlanTestSupport.editState(of:)`：只有 `OrdersContainerPlanRequestPresentationTests` 使用，2026-11-22 盤點列為要搬，原本沒有被任何 change 點名。
  - `apps/ios/CLAUDE.md`「重複的計算或讀寫分派收進同域輔助型別」的改寫：範例 `OrdersFilterOperations` 在 `04-ios-dev-kit-orders-namespaces` 才解散。
  - 過渡例外中 `OrderEditPickerOperations`、`OrderListInteraction`、`OrdersContainerPlan+Writes`／`+Requests` 三條。
- **kit 8.2.0 定案、屬 `05-ios-dev-kit-8-test-fixtures` 的測試 target 項目** (除特別註明者外，是主對話建議的歸屬，該 change propose 時再經使用者確認)：
  - `LocalizationCatalogSourceGuardsTests` 的巢狀 `LocalizationSourceScanner`：**使用者 2026-11-25 決定移出本 change**。它有自己的合成樣本測試 (`localizationSourceRules_合成原始碼樣本_命中禁止寫法`)，依 kit 8.2.0 K6 算測試 target 的工具型別，不能照 2026-11-22 的決定拆進測試型別；連同 `.claude/rules/ios-unit-tests.md`「只給一個測試型別用的寫成該測試型別的 `private` 成員」這條與 K6 不一致的規則，一起在 05 處理。
  - `SnapshotTests/SnapshotSectionView.swift`：由 2 個快照測試型別共用、沒有自己的測試，但它是 View struct 不是命名空間，算不算 K6「沒有自己測試的共用 helper」有兩種讀法，05 盤點時判斷。
  - K7：`AccessibilityIdentifierScanCases` 中測試本體直接使用的 2 個固定資料，改依 `file-templates.md`「測試固定資料依使用範圍宣告」處理；`@Test(arguments:)` 的資料與只組它的 private helper 留在原型別。
  - 測試借用共用常數當資料：`InsightsAttributionTests` 3 處與 `InsightsStatsBreakdownTests` 2 處為了經 `InsightsStats.init` 驗證，傳入 `TestDependencies.fixedNow` 與曆法當作不相關的日期 (同檔既有測試也這樣寫)；依 kit「測試沒有注入、也不必同值，卻借用 `fixedNow` 這類共用常數當資料」的檢查，列入 05 的 `TestDependencies` 整理 (5.2 審查 t1p 建議，主對話代定)。
  - K6：Guards 的工具型別算受測型別，留在原處、不套用成員規則；要清查只在工具內部使用、應改成 `private` 的成員，以及除了工具自己的驗證測試之外沒有呼叫端、應刪除的成員。`BuyLedgerTests/Guards/` 有 89 個 Swift 檔 (`find` 實測)，規模要先盤點。
- **K6 判定不用改**：`ColorContrast` 有自己的 `ColorContrastTests`，算測試 target 的工具型別，兩者留在 `BuyLedgerTests/Shared/DesignSystem/`。
- **啟動相關，留給 bootstrap 另案**：`AppLaunchConfigurator`、`BLUITestHarness`，以及 `PersistenceContainer.makeBootstrapForTesting`／`makePersistentForTesting` 改走正式入口。使用者 2026-11-22 決定。
  - 1.3 搬走 5 個隔離測試後，`PersistenceRecoveryTests` 只剩 `PersistenceRecoveryError.errorDescription` 1 條與 `PersistenceContainer` 4 條，檔名對不上單一受測型別；那 4 條本來就要在 bootstrap 另案改走正式入口，拆檔與改名一併留到那時，本 change 不拆。主對話代定。
- **另案處理的其他項目**：
  - 測試固定資料、`TestDependencies` 與 kit 8.1.0 定案的 4 項，屬 `05-ios-dev-kit-8-test-fixtures`，由原暫名 `03-ios-dev-kit-8-test-fixtures` 順延。
  - `ReconciliationStatusRenameMigration.carriedNames`，另行修正。
  - `PersistenceRecoveryError.fileMoveFailed` 的說明在底層說明前加上檔名，與 `persistence-error-contract`「that description SHALL remain the source error localized description」的措辭不一致。這是既有落差，本 change 沒有改這個檔；`/spectra-verify` 2026-11-25 指出，**使用者 2026-11-25 決定另開 change 處理** (二選一：需求改成「包含底層說明」，或拿掉檔名前綴)。
- **`04-remove-legacy-fee-fields` 的 artifact 不在本 change 修改**：它在 design 與 tasks 引用 `FeeBackfill.swift`，本 change 完成後經使用者同意以 `/spectra-ingest` 更新。要更新的不只檔名：
  - design 與 tasks 的 `FeeBackfill.swift` 改指 `FeeBackfillRecords.swift`；tasks 以 `cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery` 為 pattern 的驗收 grep，其允許清單 (現為 `FeeBackfill.swift`、`FeeBackfillTests.swift` 等) 改成本 change 之後實際含舊費率欄位的檔案 (`FeeBackfillRecords.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTestSupport.swift` 等，以當時 grep 為準)。
  - 它移除 `LedgerOrder` 與 target `OrderRecord` 的三個舊費率欄位並把 `fillMissing` 改引用 V18 shadow 時，回填的 20 條測試 (本 change 新寫的 18 條與 `FeeBackfillRecordsTests` 既有 2 條) 的資料列建構與容器 schema 都要跟著改；本 change 把這些建構收在 `FeeBackfillRecordsTestSupport` 一處 (見「搬成 private 的成員改經擁有者的測試涵蓋」)，到時只改那裡。

## Decisions

### 拆成三個 change，本 change 只收不受 kit 待定條文影響的項目

- **使用者 2026-11-22 決定**：拆成 `02-ios-dev-kit-namespace-members` (本 change)、`03-ios-dev-kit-format-styles`、`04-ios-dev-kit-orders-namespaces` 三個 change，依序進行。
- `04-ios-dev-kit-orders-namespaces` 會用到 `03-ios-dev-kit-format-styles` 新增的樣式 (例如篩選摘要與頓號串接)，所以排在它之後。
- `01-ios-dev-kit-7-alignment` 的 Non-Goals 寫這些差異「屬 02」，那是 01 自己的範圍界線，沒有限制後續怎麼拆。本決策記錄拆分後的歸屬，見 Non-Goals。
- 替代方案：
  - 全部放在一個 change：超過 15 個 task，而且格式化與 Orders 要等 kit 回覆。
  - 等 kit 回覆再一起做：本 change 的項目與 kit 回覆無關，等待只會延後 `03-order-quote-fee-entries`。
- kit 8.2.0 定案後，使用者 2026-11-25 依主對話建議，把 K5、K6 中屬本 change 範圍的兩項併入 (見「照片降採樣改寫成 Data 擴充」與「快照測試共用資料搬進 Support」)。Guards 的清查需要先盤點，放進本 change 會超過 15 個 task，所以歸 `05-ios-dev-kit-8-test-fixtures`。

### 回填計算併進 FeeBackfillRecords

- `FeeBackfill` 併進 `FeeBackfillRecords`，成為它的 private 成員：
  - 函式：`backfill`、`latestOrder`、`orderSourceConfigurations`、`sortedByKey`、`feeValues`。
  - 2 個常數。
  - 4 個巢狀型別：`OrderRow`、`FeeItemRow`、`OrderSourceConfiguration`、`Output`。
  - 刪除 `FeeBackfill.swift`。
- 唯一的呼叫端是 Records 停點 `FeeBackfillRecords.fillMissing(in:)`。
- `.claude/rules/ios-data-layer.md`「回填衍生資料」的性質不變：純計算、輸入輸出只用原始值與持久層自有 struct、名稱與列舉原始值寫字面值。改變的只是位置，從獨立型別變成 Records 的 private 成員。
- 純函式內的排序保留：缺少名稱 (`missingOrderSourceNames`、`missingPaymentMethodNames`) 的 `.sorted()` 與訂單來源設定依名稱排序，讓插入順序固定。寫回資料庫後讀不出這兩種順序，改寫後的測試以集合比對，所以這兩處排序沒有測試涵蓋，在 1.2 的紀錄註明；接受的付款方式排序會落盤，仍由測試驗證。主對話代定。
- **使用者 2026-11-20 同意推翻**舊判斷：`02-fee-items-and-lookups` /「依 ios-dev-kit 5.1.0 對齊 `static` 用法」中「`FeeBackfill.backfill` 合格」這一點。
  - 該決策依 5.1.0 判斷 `static` 用法是否合格，現在搬動的依據是 8.0.0 新增的成員規則。
  - 該決策其餘內容 (Records 命名、換持有者的改法、範圍外項目) 仍然成立，所以不標記 Supersedes，以免整筆被視為失效。

### 隔離備份併進 BuyLedgerDatabase

- `PersistenceStoreQuarantine.quarantine` 唯一的呼叫型別是 `BuyLedgerDatabase`。
- 本體改成這個 actor 的 private 方法 (actor 內有兩處呼叫)，連帶消除做檔案 I/O 的 `static func`。
- 兩個呼叫處的來源與備份目錄都相同，簽名收成一個目錄參數。
- helper 與常數依 kit「函式拆分」與 `static` 判斷順序寫回本體，不另立成員：
  - `storeFileURLs` (本體 3 行) 與 `nextAvailableDirectory` (本體約 10 行) 各只在 `quarantine` 使用一次、未達 15 行。
  - `storeFileNames` 只在一處使用，依第 1 步寫在使用處。
- 收成一個目錄後，第一個 `createDirectory(at:withIntermediateDirectories: true)` 作用在已確認含有 store 檔的目錄上，永遠成功，刪除；`directoryCreationFailed` 只來自建立 `Recovered-N`。production 原本就傳同一個目錄，行為不變。主對話代定。
- 刪除 `PersistenceStoreQuarantine.swift`。
- 行為依 `persistence-typed-errors` /「Decision: recovery error 與一般 persistence error 分離」維持不變：
  - 沒有可搬移的檔案時回傳 `nil`。
  - 只有實際操作失敗才丟 `PersistenceRecoveryError`。
- 規格中以 `PersistenceStoreQuarantine` 為主詞的兩條需求改寫主詞，要求的行為不變。
- `PersistenceRecoveryTests` 直接呼叫 `quarantine` 的 5 個測試，改經 `BuyLedgerDatabase(modelContainer:storeLocation: .directory(...))` 的 `quarantineStore()` 驗證，併進 `BuyLedgerDatabaseQuarantineTests`。
  - 與該檔既有 3 個測試重複的情境只留一份，保留斷言較完整的那份。
  - `errorDescription` 與 `PersistenceContainer` 的測試留在 `PersistenceRecoveryTests` (拆檔見 Non-Goals 的 bootstrap 一項)。
- 「建立備份目錄失敗」這一條的觸發方式與預期值必須改變，是本 change 唯一改預期值的測試：
  - 原測試讓備份路徑是一個檔案，預期底層錯誤 `NSFileWriteFileExistsError`；收成一個目錄後這個觸發方式不存在。
  - 改成移除 store 目錄的寫入權限，讓建立 `Recovered-N` 失敗；預期 `directoryCreationFailed`，底層錯誤 `NSCocoaErrorDomain`、`NSFileWriteNoPermissionError`。這個錯誤碼是依 Foundation 行為推定，主對話建置後實測；實測不同時記錄實際值與原因再寫成字面值。
  - 權限在 `defer` 還原，比照同檔移動失敗測試的寫法。
  - tasks 1.3 的紀錄寫明預期值改變與原因 (簽名收斂)。主對話代定。

### 走勢計算併回 InsightsStats

**Supersedes**: remove-data-model-codegen / 走勢計算抽成獨立型別

- **使用者 2026-11-20 同意推翻**。
- `InsightsTrend` 的 `makeTrendBuckets`、`previousPeriodProfit`、`comparisonRatio` 與兩個 private helper，唯一的呼叫端是 `InsightsStats.init`。
  - `comparisonRatio` 本體 4 行、只在 `init` 使用一次，依「函式拆分」寫回 `init` (5.2 審查 t17 指出，主對話採納)；其餘依 Private Method 區「呼叫者在前、深度優先」排列。
  - init 內 stored property 還沒賦值完，沒有可用的實例，所以寫 `InsightsStats` 的 private static。
  - 刪除 `InsightsTrend.swift`。
- 舊決策的理由是「純計算放無 case 的 enum」，被 kit 8.0.0 的成員規則取代。
- `InsightsStats.categoryBreakdown` 只被自己的 init 呼叫 (另有 5 處測試直接呼叫)，依「不為測試放寬存取層級」改成 private。
  - `InsightsAttributionTests` 3 處與 `InsightsStatsBreakdownTests` 2 處，改讀 `InsightsStats.init(...)` 的 `categories`；這 5 個測試的方法名稱由 `categoryBreakdown_` 開頭改成 `init_` 開頭，doc 同步改成經 `init` 驗證，情境與預期段不變。
  - 使用者 2026-11-22 同意併入本 change。

### 範例匯率併進 FxRateSnapshot.fallback

- `FxRates.toTWD` 只在 `FxRateSnapshot.fallback` 的 for-in 使用一次，依 `static` 判斷順序第 1 步把字典字面值直接寫在 for-in 的序列位置，刪除 `FxRates.swift`。序列位置沒有型別脈絡，字面值要自帶型別 (例如結尾加 `as [CurrencyCode: Decimal]`)，`.twd`、`1` 這類寫法才推得出型別。
- `fallback` 現在以立即執行的 closure 建立 `static let`，不符字面值常數的條件，所以改成唯讀 computed `static var`。
- 每次存取都重新計算，只用於 Preview 與測試，`Equatable` 比較的結果不變。
- 依據 `01-ios-dev-kit-7-alignment` /「kit 8.0.0 的同類差異併入本 change」：這一項由主對話代定放 02，與 `FxRates.toTWD` 一起改。
- 匯率轉換的歸屬沿用 `small-features-style-compliance` /「匯率換算收斂到 FxRateSnapshot」。
- `FxRatesTests` 唯一的測試併進既有的 `BuyLedgerTests/Core/Domain/FxRateSnapshotTests.swift` (已有 4 個 `twdRate_` 測試)，改經 `FxRateSnapshot.fallback` 驗證，再刪除 `FxRatesTests.swift`：
  - 基準 TWD，TWD 為 1；KRW、JPY、USD 的匯率是 0.0228、0.2105、32.45 的倒數。
  - 倒數在 `Decimal` 是無限位數，寫不成十進位字面值；預期值寫成測試內的算式，例如 `Decimal(1) / Decimal.literal("0.0228")`，與 `fallback` 的除法相同。不改用 `twdRate(for:)` 往返比對，往返不保證精確。主對話代定。

### 側邊欄進行中筆數由 RootFeature.State 提供

- `SidebarBadgeCounts.activeOrderCount(orders:)` 唯一的呼叫端是 `RootNavigationLayout`。它是持有 `StoreOf<RootFeature>` 的 View。
- 「哪些狀態算進行中」是業務規則，依條文搬成 `RootFeature.State` 的 computed property `activeOrderCount`。
  - 進行中的狀態集合 (已確認、已採購、運送中、部分到貨、已到貨) 原本在 `SidebarBadgeCounts` 與 `DashboardStats` 各有一份 `private static let activeStatuses`，內容相同。
  - **使用者 2026-11-25 決定**收成 `OrderStatus.activeStatuses`：依 `project-structure.md` 放置表「常數」一列，兩個型別使用就搬出，比照同檔既有的 `realizedStatuses`、`deliveryStatuses` (單一事實來源)。`activeOrderCount` 與 `DashboardStats` 都改引用它，刪除 `DashboardStats` 的私有副本；首頁統計的進行中筆數不變。
  - 徽章測試只鎖數量，換掉其中一個狀態仍是 5；比照 `OrderStatusTests` 既有的 `realizedStatuses` 成員測試，加一條明列 5 個狀態的測試，鎖住這個共用來源的成員。主對話代定。
  - 依 kit 8.2.0 巢狀型別的算法，寫在 `RootFeature.State` 本體，不另開 `extension RootFeature.State`；View 要讀，所以不加 `private`。
  - View 改成 `.badge(store.activeOrderCount)`。
- 徽章本身沿用 `order-edit-style-compliance` /「移除側邊欄智慧分組」保留的「訂單」列進行中徽章。
- `SidebarBadgeCounts.accessibilityValue` 沒有正式呼叫端，刪除，連同只測它的 `SidebarBadgeCountsTests` 與只有它使用的字串目錄條目 `common.general.label.ldProgress`。
  - 它雖然是顯示格式化，但沒有任何呼叫端，改寫成 `FormatStyle` 只會多一個沒用到的型別，所以直接刪除。主對話代定。
  - kit 8.2.0 規定仍有 `#Preview` 引用的成員不刪；它沒有 Preview 引用，不受影響。
  - 字串目錄條目一併刪除，否則下次建置會變成 `stale`，觸發 `LocalizationCatalogTests` 的守門。
- 刪除 `SidebarBadgeCounts.swift`。

### AI 總結日誌改用區域 Logger

- `AppLogger.inference` 只被 `AISummaryFeature` 的一個函式使用，依 kit `os.Logger` 專屬條件改成該函式內的區域 `let logger`。
  - `subsystem` 寫 `Bundle.main.bundleIdentifier ?? "BuyLedger"`。
  - `category` 寫字面值 `"Inference"`。
- 移除 `AppLogger.Category.inference` 與 `AppLogger.inference`。
- `AppLogger.swift` 依整檔對齊改完的樣子 (kit `os.Logger` 一列：`category` 用字面值；`static` 判斷順序第 1 步)：
  - `Category` 只剩一個 case、`subsystem` 只剩一個 getter 使用，兩者都刪除。
  - `persistence` 寫成 `Logger(subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger", category: "Persistence")`，分類字串不變。主對話代定。
- `core-codegen-style-compliance` /「Core 日誌分類不使用 Feature 名稱」仍然成立：Core 從此沒有推論分類。
- 區域 Logger 沿用分類字串 `"Inference"`，Console 依分類過濾的結果不變。主對話代定。
- `AppLogger.persistence` 有 3 個呼叫型別，留在命名空間。

### 費用項目正規化併進 LookupService

- `FeeItemRules.normalized` 唯一的呼叫端是 `LookupService` 的 private static `writeValidFeeItem`。
- 依 kit「函式拆分」，它只在一處使用、本體未達 15 行，寫回 `writeValidFeeItem` 的呼叫處，不另立 helper。
- 名稱修剪與拒絕空白名稱的行為依 `02-fee-items-and-lookups` /「`01-fee-prep-refactor` 收尾帶入的調整」，維持不變。
- `FeeItemRulesTests` 的 `normalized` 測試改到 `LookupServiceFeeItemsTests`，經 `LookupService` 的費用項目寫入驗證：名稱前後的空白與換行被去除，其餘欄位不變。
  - 該檔若已有同一情境，就不重複新增，並在 tasks 記錄對應的既有測試名稱。
- `FeeItemRules` 其餘成員有多個呼叫型別，留在命名空間。

### LookupRecordDispatch 改名 LookupCatalogRecords

- **使用者 2026-11-22 決定**改名並保留，在本 change 做。
- 它只使用呼叫端傳入的 `context`，被 `LookupService.liveValue` 與 `FeeItemRecords`、`OrderSourceRecords` 呼叫，性質是 Records。
- `apps/ios/CLAUDE.md` 的過渡例外已記錄待改為 `<Name>Records`；改名後適用「不適用」中 `<Name>Records` 一項，成員照舊保留。
- 新名稱 `LookupCatalogRecords` 由主對話代定：它負責整個主檔目錄 (`LookupCatalog`) 的讀取與依種類分派寫入。
- 只改型別名與檔名，函式簽名與本體不變。
- 依主檔種類拆成輔助型別的結構沿用 `01-fee-prep-refactor` /「主檔服務先依主檔種類拆成輔助型別，再改讀寫介面」。

### AI 模型候選清單由 SettingsFeature.State 提供

- **使用者 2026-11-22 決定**。
- `AISummaryModelCatalog.candidates` 只有 `SettingsView` 的 DEBUG 模型選擇器使用。
- 模型候選清單是 Domain 資料，View 不持有業務資料，改由 `SettingsFeature.State` 本體的 computed property `aiSummaryModelCandidates` 提供：
  - 只有 `#if DEBUG` 的模型選擇器讀它，屬性同樣包在 `#if DEBUG` 內，Release 不多一個沒有讀取端的成員；用 computed property 而不是 stored `let`，避免在 `@ObservableState` 的 stored property 外包條件編譯。
  - 第一筆寫 `AISummaryModelCatalog.defaultModel`，第二筆 `"gpt-oss:120b-cloud"`，預設模型只有一處字面值。主對話代定。
- `SettingsView` 改讀 `store.aiSummaryModelCandidates`。
- `defaultModel` 有 `SettingsSnapshot` 與 `SettingsFeature.State` 兩個呼叫型別，留在 `AISummaryModelCatalog`。

### 照片降採樣改寫成 Data 擴充

- **使用者 2026-11-25 依主對話建議併入**本 change。依據是 kit 8.2.0 `coding-style.md`「系統型別的通用運算」(K5)。
- `PhotoDataProcessor.downscaledJPEGData(from:maxPixelSize:compressionQuality:)` 唯一的正式呼叫型別是 `PhotoService` (`liveValue` 匯入照片時呼叫)。
  - 它只用 ImageIO 對 `Data` 做降採樣與 JPEG 重編碼，名稱與參數不帶業務名詞，呼叫端在 `Features/Orders/Data/`，能依賴 Core，符合改寫成擴充的條件。
  - 若照一般規則搬回 `PhotoService` 成為 private，唯一入口只接收測試建立不出的 `PhotosPickerItem`，現有 3 個測試就測不到。
- 改寫成 `apps/ios/BuyLedger/Core/Extensions/Data+Extensions.swift` 的 instance 方法 `downscaledJPEGData(maxPixelSize:compressionQuality:) -> Data?`：
  - 依 `formatting.md`「Extension 的使用時機」，`Data` 目前只有這一個功能，用預設檔名 `<Type>+Extensions.swift`，檔內以功能分區 `// MARK: - Image Downsampling`。方法名與分區名由主對話代定。
  - 兩個參數都不給預設值；本體與失敗時回傳 `nil` 的行為不變。
- `defaultMaxPixelSize` (1_600) 與 `defaultCompressionQuality` (0.75) 是 App 的設定值，依「常數」一列留在唯一使用它們的 `PhotoService`；各只在一處使用，依 `static` 判斷順序第 1 步直接寫在呼叫處 (`raw.downscaledJPEGData(maxPixelSize: 1_600, compressionQuality: 0.75)`)，引數標籤已說明意義。
- 刪除 `apps/ios/BuyLedger/Shared/Media/PhotoDataProcessor.swift`；`Shared/Media/` 沒有其他檔案，資料夾一併刪除。
- 測試依 `project-structure.md`「測試目錄」鏡像擴充所在的位置：
  - `PhotoDataProcessorTests` 改成 `apps/ios/BuyLedgerTests/Core/Extensions/Data+ExtensionsTests.swift` 的 `DataExtensionsTests` (型別名不能含 `+`，由主對話代定)。
  - 3 個測試的情境與預期值不變；呼叫改成 `source.downscaledJPEGData(maxPixelSize: 1_600, compressionQuality: 0.75)`，原本靠預設參數，現在明寫。
  - 刪除 `BuyLedgerTests/Shared/Media/` 資料夾。
- `Core/Extensions/` 既有的 `Bundle`、`Decimal`、`Image` 三個擴充檔不在本 change 修改。

### UI 測試替身依成員搬進各檔的 DependencyValues 擴充

- **使用者 2026-11-22 決定**：本 change 只搬 `BLUITestErrorFactory` 與 `BLUITestStubs`，啟動持有關係留給 bootstrap 另案。
- 兩個 `DependencyValues+BLUITest*Overrides.swift` 各自的 `extension DependencyValues` 依條文算兩個型別。
- 依呼叫型別搬動如下：

  | 成員 | 呼叫型別 | 去處 |
  | --- | --- | --- |
  | `BLUITestErrorFactory.exchangeRateLoadFailed` | `DependencyValues+BLUITestOverrides` (`applyUITestOverrides` 一處) | 寫回呼叫處：只在一個 closure 內使用一次，依 `static` 判斷順序第 1 步在 closure 的 `throw` 處直接建立，每次呼叫各建一次，與原本相同 |
  | `BLUITestErrorFactory.currencyMetadataLoadFailed` | `DependencyValues+BLUITestLookupOverrides` (`applyLookupOverrides` 內兩個 closure，引數相同) | 寫回呼叫處：closure 外一個區域 `let`，兩個 closure 共用 |
  | `BLUITestErrorFactory.unsupportedBase` | 經 `makeExchangeRateService` 追到 `DependencyValues+BLUITestOverrides` | 寫回 `applyUITestOverrides` 內匯率 Service 的 `fetchLatest` closure 的 `throw` (本體一行，依賴 closure 參數 `base`) |
  | `BLUITestErrorFactory.persistenceLoadFailed`、`persistenceSaveFailed` | 兩個 Overrides 檔 | 留在命名空間 |
  | `BLUITestStubs` 的 `makePhotoService`、`makeBiometricAuthService`、`makeAISummaryService` | `DependencyValues+BLUITestOverrides` | 該檔 `private extension DependencyValues` 的 instance 方法 (本體達 15 行) |
  | `BLUITestStubs` 的 `makeCalendarReminderService`、`makeExchangeRateService` | 同上 | 寫回 `applyUITestOverrides` 的呼叫處 (只用一次、未達 15 行) |
  | `BLUITestStubs` 的 private `makePalettePhotos` | 經 `makePhotoService` 追到同上 | 寫回 `makePhotoService` 的 closure |
  | 只被上列工廠使用的 private 常數 (延遲時間、AI 段落、照片色盤與邊長、行事曆事件識別碼) | 同上 | 跟著工廠搬，依 `static` 判斷順序寫在使用處或區域 `let` |
  | `BLUITestStubs.stubAPIKey` | `BLUITestCurrencyMetadataConfigurationStore` 與 AI 總結工廠 (搬進 `DependencyValues+BLUITestOverrides` 後) 兩個型別 | 留在命名空間 |
  | `BLUITestStubs.stubSupportedCodes` | `BLUITestCurrencyMetadataHTTPClient` (`data(for:)` 一處) | 依第 1 步寫在使用處 (`BLUITestStubs.twdBasedRates.keys.map(\.rawValue).sorted()`)；值呼叫 `map` 與 `sorted`，不符字面值常數條件，不寫成 `static let` |
  | `BLUITestStubs.twdBasedRates` | 匯率工廠與幣別清單替身兩個型別 | 留在命名空間，存取層級改 internal |

- 5 個 `make*Service` 工廠都只在 `applyUITestOverrides` 呼叫一次，依「函式拆分」(只數本體非空白、非註解的行) 分兩種，行數由 t1p 計數、實作時複核：
  - `makeCalendarReminderService` (約 11 行)、`makeExchangeRateService` (約 14 行) 未達 15 行，寫回 `applyUITestOverrides` 的呼叫處；closure 只捕捉區域值 (例如 `configuration` 的欄位)，不捕捉 `self`。
  - `makePhotoService` (約 20 行，加上寫回的色盤更多)、`makeBiometricAuthService` (約 16 行)、`makeAISummaryService` (段落文字只在 for-in 用一次，寫在序列位置後約 16 行) 達 15 行，改成 `private extension DependencyValues` 的 instance 方法。
  - 兩種都順帶修正 kit「正式程式碼不以 `static func` 建立或回傳 Service」的違規。
- 工廠是非 mutating 的 instance 方法，`DependencyValues` 是值型別，逃逸 closure 可以隱含捕捉 `self` 而建置不報錯 (SE-0269)；所以工廠回傳的 closure 只能引用參數、區域值與 `BLUITestStubs` 的 static 成員，不呼叫 `DependencyValues` 的 instance 成員，由審查確認。
- 錯誤值的建立依「函式拆分」寫回呼叫處，不搬成 `DependencyValues` 的成員：改成 instance 方法時，逃逸 closure 會捕捉 `mutating` 的 `self`，無法編譯。主對話代定，以建置確認 (`swiftc -parse` 不做型別檢查)。
- `makePalettePhotos` (本體約 8 行) 只在 `makePhotoService` 的 `cache.resolvedPhotos { }` closure 內使用一次，依「函式拆分」寫回該 closure；改成 instance 方法會讓 closure 隱含捕捉 `self`。只被工廠使用的常數 (色盤與邊長、延遲時間、AI 段落、行事曆事件識別碼) 依 `static` 判斷順序寫在使用處或區域 `let`。主對話代定。
- UI 測試不引用 App 的程式碼。替身的回傳值、延遲與錯誤都不變，UI 測試的預期值不用改。

### OrderFeeEntryResolver 的三個成員保留到 03-order-quote-fee-entries

- **使用者 2026-11-22 決定**。
- `OrderFeeEntryResolver.newOrderEntries`、`selectingOrderSource`、`selectingPaymentMethod` 目前沒有正式呼叫端，符合條文的第一種例外：已排定的後續變更要用，而且有變更文件點名。
  - 已 archive 的 `02-fee-items-and-lookups` tasks 1.3 點名這三個成員與 `03-order-quote-fee-entries`。
  - 本文件再次點名。
- `03-order-quote-fee-entries` 完成或取消後仍沒有呼叫端，就連同 `OrderFeeEntryResolverTests` 刪除。

### 測試 target 的小項

- **使用者 2026-11-22 決定**併入本 change 三項；其中 `LocalizationSourceScanner` 一項，**使用者 2026-11-25 決定移出**，歸 `05-ios-dev-kit-8-test-fixtures` (見 Non-Goals)：它有自己的合成樣本測試，依 kit 8.2.0 K6 是測試 target 的工具型別，不能拆進測試型別。剩下兩項不受 K6、K7 影響。
- `LocalizationCatalogLiteralScan.iosRootURL` 整個測試 target 沒有引用，刪除。
- `XCTestCase+LoadStateSampling.swift` 的巢狀 `private enum LoadStateSampling` 只放 3 個常數，依「常數」一列與 `static` 檢查清單 (包成 `Layout` 列舉的常數算違規) 改寫：
  - 三個常數各只在一處使用 (`firstAppearanceTimeout` 是 `assertLoadStateStaysStable` 的預設參數值，`sampleCount`、`interval` 在取樣迴圈)，依 `static` 判斷順序第 1 步把值 (10、15、0.2) 直接寫在使用處，移除巢狀 enum。
  - 原本常數上的說明 (例如取樣次數與間隔合計約 3 秒) 改成使用處的行內註解。主對話代定。

### 快照測試共用資料搬進 Support

- **使用者 2026-11-25 依主對話建議併入**本 change。依據是 kit 8.2.0 K6：`SnapshotTestSupport` 沒有自己的測試，不是測試 target 的工具型別，要搬到 `Support/` 並改成主題名稱。
- 成員的測試呼叫型別 (grep 實測)：
  - `campaignDate(daysAgo:)`、`CampaignOrderRow`、`makeOrders(for:rows:)`：`SnapshotCampaignsTests` 與 `SnapshotCampaignDetailTests`。
  - `makeOrderEditSnapshotState(original:)`：`SnapshotOrderEditTests` 與 `SnapshotOrderEditSectionsTests`。
  - private 的 `makeOrderEditCalendar()` 只被 `makeOrderEditSnapshotState` 使用。
  - 公開成員都有兩個測試型別呼叫，依成員規則留在命名空間。
- 它沒有對應的受測型別，依 `file-templates.md` 放測試 target `Support/` 裡以主題命名的無 case `enum`，不用 `TestSupport` 結尾。
  - 新名稱 `SnapshotTestData` 由主對話代定：它提供快照測試共用的訂單資料、日期與表單狀態。
  - 另一種讀法是 `makeOrderEditSnapshotState(original:)` 建立 `OrderEditFeature.State`，應歸既有的 `OrderEditFeatureTestSupport`。kit 條文本身沒有點名這個檔；依據是 kit 維護者 (skills-registry-ed) 2026-11-24 轉達、Leo 拍板的 K6 定案：「`SnapshotTestSupport` 沒有自己的測試，不算工具，要搬到 `Support/` 並改成主題名稱」，所以照定案整檔搬，不拆成員；`05-ios-dev-kit-8-test-fixtures` 只檢查成員是否符合固定資料規則，不重新決定位置。
  - 檔案移到 `apps/ios/BuyLedgerTests/Support/SnapshotTestData.swift`，4 個快照測試檔的引用跟著改名。
  - 成員簽名與本體不變；成員本身是否符合測試固定資料的規則，屬 `05-ios-dev-kit-8-test-fixtures`。
- 快照 baseline 依測試檔名存放，4 個測試檔留在 `SnapshotTests/`，baseline 不受影響。
- `TestSuiteIntegrityTests` 只允許 `SnapshotTests/` 底下的檔案建立 `Store`。`SnapshotTestData` 只建立 `LedgerOrder` 與 `OrderEditFeature.State`，沒有建立 `Store`，搬出 `SnapshotTests/` 不會觸發這個守門。

### 搬成 private 的成員改經擁有者的測試涵蓋

- 依條文「成員搬成 private 後，改由擁有它的型別的測試涵蓋，不為了測試放寬存取層級」，直接測被搬走成員的測試逐條改經擁有者的入口驗證：
  - 測試名稱的情境與預期值保留，方法名稱改成擁有者的入口。
  - 斷言改讀擁有者的輸出。
- `FeeBackfillTests` 的 18 個測試經 `FeeBackfill.backfill` 直接驗證純函式，改寫後放進 `FeeBackfillRecordsDerivationTests`：在記憶體容器放入對應的資料列 → 呼叫 `FeeBackfillRecords.fillMissing(in:)` → 讀回驗證。
  - `FeeBackfillRecordsTests` 現有 2 個測試的容器建立與讀回方式可當樣板。
  - 測試在搬動前先改寫，讓 `FeeBackfill` 搬進 `FeeBackfillRecords` 的那一步只改正式程式碼 (expand → migrate → contract)。
  - 「插入一筆訂單資料列」「建立記憶體容器」「讀回內容」收成 `FeeBackfillRecordsTestSupport` 的 static 成員，參數只有原始值 (識別碼、日期、訂單來源、付款方式、三個費率)，形狀沿用 `FeeBackfillTests` 現有的 `orderRow(...)`；`FeeBackfillRecordsDerivationTests` 與 `FeeBackfillRecordsTests` 共用。`04-remove-legacy-fee-fields` 改 schema 時只改這一處。主對話代定。
  - 「讀回內容」沿用 `FeeBackfillRecordsTests` 現有的 `readContent(from:)`，連同它回傳的 `StoreContent`、`OrderSourceContent`、`CardFeeItemContent` 三個型別一起搬進 `FeeBackfillRecordsTestSupport`。`StoreContent` 現在只讀回刷卡手續費與費用項目名稱，18 條測試需要的欄位 (例如三個費用項目的完整欄位) 由實作者補齊。
- `FeeBackfillTestSupport` 的受測型別 `FeeBackfill` 在 1.2 刪除，依 `file-templates.md`「`<TypeUnderTest>` 是這組測試型別共同的受測型別」改名 `FeeBackfillRecordsTestSupport` (檔名跟著改)，`FeeBackfillRecordsTests`、`SchemaMigrationTests` 的引用同步。
- `backfill_兩張訂單日期相同_識別碼較大者的費率勝出(isLargerIDFirst:)` 驗證「與輸入順序無關」；改經 `fillMissing(in:)` 後，讀取順序由 SwiftData 決定，`FetchDescriptor<OrderRecord>()` 沒有排序，不保證兩個參數產生兩種讀取順序。kit 規定擁有者測不到的情況先問使用者，**使用者 2026-11-25 決定**：
  - 保留參數化，參數改成控制資料列的插入順序。
  - 主對話在 1.1 實作後做變異驗證：暫時把同日比序改成「先讀到的勝出」(只比日期，同分保留先遇到的元素)，跑兩個參數，再還原。讀取順序沒有保證，變異驗證重跑 3 次，確認結果穩定。依結果處理：
    - 恰好一個參數失敗：兩種讀取順序都有測到，保留參數化。
    - 兩個都失敗：讀取順序不受插入順序影響，而且先讀到的是識別碼較小者；同日比序有測到，「與輸入順序無關」沒有測到。退回只留一條「識別碼較大者勝出」，紀錄寫明失去後者的涵蓋。
    - 都沒失敗：先讀到的固定是識別碼較大者，連同日比序本身都沒測到。先調整資料讓先讀到的是識別碼較小者 (例如對調兩筆的識別碼大小) 再驗一次；仍測不到就停下回報使用者，紀錄寫明同日比序沒有有效測試。
    - 3 次結果不一致時也停下回報使用者。
  - 實作結果與使用者的最後決定 (2026-11-25)：兩筆同日訂單的變異驗證 3 次結果不一致，依上一點停下回報；**使用者決定**改成 4 筆同日訂單 (識別碼最大者不在最前也不在最後插入，參數是插入順序陣列)，再做 5 次變異驗證並保留這條測試，作為機率性的防線。5 次都抓到 (以整條測試計 5/5，以參數計 10 次中 7 次)，測試的 `- Note:` 寫明讀取順序沒有保證。
- 這些任務不新增可觀察行為，不另寫先失敗的測試。新的 `RootFeature.State.activeOrderCount` 測試取代被刪的計數入口，徽章筆數原本沒有任何測試，這是新增的涵蓋。

## Implementation Contract

- **行為**：使用者看到的畫面、資料、錯誤訊息與 UI 測試替身的回應都不變。唯一新增的是 `RootFeature.State.activeOrderCount` 的單元測試；唯一改預期值的是「建立備份目錄失敗」的底層錯誤碼 (見「隔離備份併進 BuyLedgerDatabase」)。
- **介面與資料形狀**：
  - 移除的型別：`FeeBackfill`、`PersistenceStoreQuarantine`、`InsightsTrend`、`FxRates`、`SidebarBadgeCounts`、`LookupRecordDispatch`、`PhotoDataProcessor`、`SnapshotTestSupport`、`FeeBackfillTestSupport`，以及 `AppLogger.Category`。
  - 新名稱：`LookupCatalogRecords`、`SnapshotTestData`、`FeeBackfillRecordsTestSupport`。
  - 新成員：
    - `RootFeature.State.activeOrderCount: Int`，寫在 `State` 本體。
    - `SettingsFeature.State.aiSummaryModelCandidates: [String]`，`State` 本體的 computed property，包在 `#if DEBUG` 內。
    - `OrderStatus.activeStatuses: Set<OrderStatus>`，`activeOrderCount` 與 `DashboardStats` 共用。
  - 新擴充：`Data.downscaledJPEGData(maxPixelSize: CGFloat, compressionQuality: CGFloat) -> Data?`，不給預設值；`PhotoService.liveValue` 傳入 1_600 與 0.75。
  - `FxRateSnapshot.fallback` 改成唯讀 computed `static var`，型別不變。
  - `BuyLedgerDatabaseProtocol.quarantineStore()` 的簽名與錯誤型別不變。
  - `FeeBackfillRecords.fillMissing(in:)` 的簽名不變。
- **失敗模式**：`quarantineStore()` 的錯誤分類依 delta spec 不變 (`directoryResolutionFailed`、`directoryCreationFailed`、`fileMoveFailed(fileName:)`)。
- **改到的檔整檔對齊**：依 `apps/ios/CLAUDE.md`「ios-dev-kit 規範與專案差異」，改到的檔依 kit 整檔修正既有違規，不改寫合規內容。行寬以字元數計，中文字算 1。
  - 優先序：本文件 Non-Goals 列名的項目，與 `apps/ios/CLAUDE.md`「過渡例外」列名的項目，即使出現在改到的檔內也不在本 change 修正；其餘既有違規才整檔修正。
  - 實作者整檔檢查後，在回報列出順手修正的既有違規 (例如 `DashboardStats.recentOrdersCount` 只用一次的常數)，供審查與估時核對。
  - 例如 `SettingsView` 內的 `CurrencyDisplayName`、`AppLockFormatters` 呼叫屬 `03-ios-dev-kit-format-styles`；`PhotoService` 直接呼叫 PhotosUI、`BuyLedgerDatabase` 讀 `PersistenceContainer.bootstrap` 屬過渡例外。
- **驗收**：
  - 主對話建置後，在 iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 跑完整 `BuyLedgerTests`，0 失敗。`1d7ba741` 的基準是 2418 條、0 失敗、1 條略過；本 change 刪除與新增測試，記錄實際條數。
  - `grep -rnE 'FeeBackfill\b|FeeBackfillTestSupport|PersistenceStoreQuarantine|InsightsTrend\b|FxRates\b|SidebarBadgeCounts|LookupRecordDispatch|AppLogger\.inference|enum Category: String|FeeItemRules\.normalized|AISummaryModelCatalog\.candidates|BLUITestStubs\.make|(BLUITestErrorFactory\.|func )(exchangeRateLoadFailed|currencyMetadataLoadFailed|unsupportedBase)\b|iosRootURL|enum LoadStateSampling|LoadStateSampling\.(firstAppearanceTimeout|sampleCount|interval)|common\.general\.label\.ldProgress|PhotoDataProcessor|SnapshotTestSupport|private static let activeStatuses' --exclude-dir=build apps/ios` 沒有結果 (`LoadStateSampling` 只比對型別宣告與三個成員的存取，檔頭註解的檔名也含「`LoadStateSampling.`」；`--exclude-dir=build` 排除被 git 忽略、內含舊檔名的本機打包紀錄 `apps/ios/build/`)；`apps/ios/BuyLedger/Shared/Media/` 與 `apps/ios/BuyLedgerTests/Shared/Media/` 不存在。
  - 照片匯入：在 iPhone 17 以一般啟動 (不是 UI 測試模式，才會走 `PhotoService.liveValue`) 開啟訂單編輯，從系統照片挑選器加入一張模擬器相簿的照片，以 UI 自動化確認照片出現在照片區段。模擬器相簿沒有照片，或挑選器無法以 UI 自動化操作時，記錄為未驗證並回報，不自行加入照片。主對話代定。
  - UI 測試替身的改動，在 iPhone 17 跑 `Smoke`、`Tools`、`Navigation`、`More` 四個資料夾，以及 `Orders/Detail/PhotoViewerUITests`、`Orders/Detail/AISummaryUITests`、`Campaigns/CampaignEditDateRowUITests`，0 失敗 (依版面略過的照實記錄)。iPad 不跑：替身不影響版面。主對話代定。
  - 「訂單」分頁的進行中徽章，以 UI 自動化在 iPhone 17 的分頁列與 iPad Air 11-inch (M4) (`87D1F7D3-6EF8-4872-A56B-55EBC3D39160`) 的側邊欄各確認一次：筆數等於種子資料中進行中的訂單數。
  - 審查：t17 審正式程式碼、t1p 審測試，逐檔逐條做 style 閘門；主對話同時審架構、正確性與測試。
- **範圍**：只做 Goals 列出的項目；Non-Goals 的項目即使在改到的檔內出現也不處理。例外是「改到的檔整檔對齊」要求的既有違規修正，優先序見該項。

## Risks / Trade-offs

- [`FeeBackfillTests` 的 18 個情境改成資料庫資料列後，可能漏掉原本純函式輸入的某個欄位組合] → 改寫任務逐條對照原測試名稱與預期值，在 tasks 記錄新舊測試對應；審查者逐條比對。
- [`quarantine_建立備份目錄失敗_回報復原錯誤` 原本讓備份路徑是檔案；改經 `.directory` 後來源與備份是同一個目錄，觸發方式與底層錯誤碼都會變] → 改以移除 store 目錄的寫入權限觸發，權限在 `defer` 還原；預期錯誤碼 `NSFileWriteNoPermissionError` 是推定值，主對話建置後實測並在 1.3 紀錄實際值。經正式入口構造不出時回報主對話，不為測試放寬存取層級。
- [同日比序的參數化測試依賴 SwiftData 沒有保證的讀取順序] → 依使用者決定做變異驗證，依「搬成 private 的成員改經擁有者的測試涵蓋」的三種結果處理；「都沒失敗」時不直接退回，結果不一致或仍測不到時停下回報使用者。實作時 3 次結果不一致，使用者決定改成 4 筆同日訂單後 5 次都抓到，保留為機率性的防線。
- [`aiSummaryModelCandidates` 包在 `#if DEBUG` 內] → 2.5 要建置 Debug 與 Release 兩種設定，確認 Release 沒有殘留引用。
- [`BuyLedgerDatabase.swift` 由 220 行增加到約 330 行 (估算)；`FeeBackfillRecords.swift` 由 108 行增加到約 380 行 (估算)] → 都在單一職責內，不拆檔。實作後以 `wc -l` 確認。
- [`DependencyValues+BLUITestOverrides.swift` 由 205 行增加到約 380 行 (估算)] → 3 個工廠方法放既有的 `// MARK: - Private Method` 區，2 個寫回的工廠在 `applyUITestOverrides` 本體內；行數以實作後 `wc -l` 確認，行為由 UI 測試子集驗證。
- [刪除字串目錄條目時，Xcode 建置可能改寫 `Localizable.xcstrings` 的其他內容] → 建置後比對該檔的 diff，只保留刪除該條目的改動。
- [`PhotoService` 傳入的 1_600 與 0.75 沒有單元測試涵蓋：唯一入口只接收 `PhotosPickerItem`；原本 `PhotoDataProcessorTests` 經預設參數間接驗證 1_600] → 審查逐字比對兩個數值與原預設值相同；擴充的測試明寫 1_600，驗證同一組數值的輸出；照片匯入另以驗收的 UI 自動化確認。
- [刪除 `Shared/Media/` 資料夾與新增 `BuyLedgerTests/Core/Extensions/` 資料夾] → 專案是 Xcode 27 的資料夾同步 (`project.xcproj` 沒有逐檔引用)，增刪檔案與資料夾不用改專案檔；建置成功即確認。
