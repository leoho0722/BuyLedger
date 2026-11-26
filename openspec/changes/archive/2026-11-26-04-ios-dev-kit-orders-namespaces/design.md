## Context

- ios-dev-kit 8.2.0 `coding-style.md`「命名空間以成員為單位判斷」的要點：
  - 呼叫型別往上追到不是命名空間的型別；Feature 與它的 `State`、`Destination` 算同一個 (K4)；測試、`#Preview`、`PreviewProvider` 不算。
  - 只被一個型別呼叫的成員搬回該型別，寫在它讀寫的型別本體，不另開 `extension Outer.Nested`，存取層級依實際呼叫範圍。
  - 唯一呼叫端是 View 時：純 UI 計算進 View 的 Private Method，業務邏輯進 `State`，給畫面顯示的格式化改用 `FormatStyle`。
  - 搬回後依「函式拆分」重新判斷：只在一處使用、未達 15 行的寫回呼叫處，TCA `core` 的 case 超過十行才抽 Private Method。
- 2026-11-25 唯讀盤點 (HEAD `35c76c00`，腳本實測)：
  - t17 盤正式程式碼：Orders 有 21 個頂層無 case enum，共 79 個成員 (`grep -cE '^    static (func|var|let)'`)，另有 9 個巢狀型別。
  - t1p 盤測試 target：94 個 `@Test` 直接呼叫或引用要搬的成員 (21 個檔 91 個、守門 3 個)。
  - 原始盤點只存在 session scratchpad，與本 change 有關的事實都寫在本文件與 tasks。
- 搬遷集中在三個 Feature 主檔：`OrderListFeature.swift` 現 427 行、要吸收 6 個檔共 786 行；`OrdersFeature.swift` 現 479 行、吸收 5 個檔共 372 行；`OrderEditFeature.swift` 現 604 行、吸收 `OrderEditDraftOperations` 的 228 行 (`wc -l` 實測，含檔頭與註解)。
- 正式程式碼面沒有成員只被 Preview 引用，也沒有無呼叫端的成員；`openspec/specs` 在 `@trace` 區塊外沒有引用這些名稱，所以是 no-spec。

## Goals / Non-Goals

**Goals:**

- 15 個命名空間解散，成員依條文搬回唯一的呼叫型別，畫面、資料、無障礙與錯誤行為不變：
  - 訂單清單：`OrdersFilterOperations`、`OrderListInteraction`、`OrderListDestinationOperations`、`OrdersBatchOperations`、`OrdersQuery`。
  - 訂單容器：`OrdersContainerPlan` (含兩個跨檔 extension)、`OrdersEditorOptions`、`OrderSummaryPrompt`。
  - 訂單編輯：`OrderEditDraftOperations`、`OrderPercentConversion`、`OrderEditOptionNormalizer`、`OrderEditPickerOperations`。
  - 其他：`OrderMergeCandidates`、`OrdersDetailSelection`、`OrderCostBreakdown`。
- `OrdersListQuery` 的 8 個單一呼叫型別成員搬進 `OrderListFeature.State`，命名空間只留兩個共用成員。
- `OrderCategoryGroups` 的內層多載改成 private；`OrderCategoryFilterRows` 拆成兩個頂層 View。
- 直接測被搬走成員的測試改經擁有者驗證，情境與預期值逐條保留；與擁有者既有測試重複的才刪除。
- `apps/ios/CLAUDE.md` 的輔助型別規則與兩條過渡例外依搬遷結果改寫。

**Non-Goals:**

- 見 proposal 的 Non-Goals。
- 不改任何規格、String Catalog 的 key、accessibility identifier 與 UI 測試。

## Decisions

### 範圍：只做 Orders 命名空間，跨檔 extension 另開 change

- 依 02 design「拆成三個 change」的歸屬，本 change 收 Orders 的命名空間、kit 8.2.0 K4 的 `syncCommittedSelection`、測試 target 的 `OrdersContainerPlanTestSupport.editState(of:)`，以及 `apps/ios/CLAUDE.md` 的兩條過渡例外 (`OrderEditPickerOperations`、`OrderListInteraction`；`OrdersContainerPlan+Writes`／`+Requests`)。
- **使用者 2026-11-26 決定**：同一條過渡例外的另外 4 個跨檔 extension 檔另開 change，排在 `05-ios-dev-kit-8-test-fixtures` 之後。
  - 併進本 change 要多 2 到 3 個 task，超過 15 個的上限。
  - `LedgerOrder+Samples` 的 `sampleOrders` 要改傳固定識別值 (kit 8.1.0，使用者 2026-11-22 決定歸 05)，05 之後再併檔才不會改兩次。
  - t17 的盤點結論給下一個 change 參考：`OrderStatus+Presentation` 併回 `Core/Domain/OrderStatus.swift` 會讓領域列舉帶畫面色調，替代做法是比照 `CampaignStatusStyle.tone(for:)` 改成 Orders 的樣式命名空間；另外 3 檔與主檔同層或能依賴 Core，沒有技術阻礙。

### 推翻「抽輔助型別而非子 reducer」

**Supersedes**: orders-feature-decomposition / D1 抽輔助型別而非子 reducer

- D1 (2026-08-22) 讓篩選、批次、合併各用一個無 case enum 承接 reducer 分支的主體，理由是不用子 reducer 也能拆出子域、相依留在 reducer。
- kit 8.0.0 起，只被一個型別呼叫的成員要搬回該型別；這三個子域 (合併流程後來已併進 `OrderMergeFeature`) 的成員都只有一個呼叫型別，D1 的核心選擇不再成立。
- D1 其餘仍成立的內容已寫在 `apps/ios/CLAUDE.md`「重複的計算或讀寫分派收進同域輔助型別」：輔助型別不宣告 `@Dependency`、相依由 reducer 解析後傳入，以及不用預設分支的子 reducer。本 change 改寫那條時保留這些要求。
- **使用者 2026-11-26 同意**推翻並標記 Supersedes。
- `order-edit-style-compliance` /「Orders 拆成容器、清單、詳情與寫入四個 Feature」中「純計算外移到獨立型別以壓容器行數」與 300 行預算也因本 change 失效：kit `file-templates.md` 明定沒有單檔行數上限。該決策的四個 Feature 拆分仍然成立，所以不標記 Supersedes，以免整筆被視為失效。主對話代定。

### 搬遷去處依呼叫方式決定

- **reducer 與 `State` 都呼叫、或其他型別要呼叫的**：寫成 `State` 本體的非 private 方法或 computed property (K4)：
  - `OrderListFeature.State`：`syncCommittedSelection()` (`mutating`)、`filteredOrders`、`listSnapshot()`、`refreshDateContext(_:)`、`applyFilterNavigation(searchText:category:)`、`filterSummary(language:)`。
  - `OrdersFeature.State`：容器計畫 4 個方法 (見下一個決策) 與 `makeEditOptions(now:calendar:)`。
  - `OrderEditFeature.State.applyAddedOption(_:)`、`OrdersDetailNavigationFeature.State.showDetail(orderID:)`。
- **只有 `State` 自己使用的**：寫回既有 computed property 或成為 private 方法，例如 `availableCategories`、`hasAvailableCategories`、`navigationTitleKey`、`loadState` 寫回 computed；`OrdersQuery.filteredOrders` (~27 行) 成為 `OrderListFeature.State` 的 private 方法，篩選欄位改讀 `self`。
- **在 init 內、實例尚未建立完成的**：
  - `OrderMergeCandidates.eligible` 與它的 private helper 只用一次、未達 15 行，寫回 `OrderMergeFeature.State` 的 init。
  - `OrderEditOptionNormalizer.normalized` (~60 行) 成為 `OrderEditPickersFeature.State` 的 `private static func` (init 中 `options` 尚未賦值，沒有可用的實例)。
- **只有 reducer 使用的**：
  - 一兩行到十行內的寫回 `core` 對應的 case，例如篩選值的單行更新、多選切換。
  - 寫回後 case 超過十行的抽成 Feature 的 Private Method，例如 `filterApplied`、`batchStatusChanged`、表單的選擇器套用。
  - `OrderEditPickerOperations.apply` 的 17 個 view case 攤平進 `core`，4 個 case 共用的 `add(name:kind:flags:)` 成為 Feature 的 Private Method (不讀 state，instance 方法)。
- **唯一呼叫端是 View 的**：
  - `OrdersBatchOperations.targetStatuses()` 排除已合併，是業務規則：`OrderListFeature.State` 的 computed property `batchTargetStatuses`，`OrdersToolbarContent` 讀 `store.batchTargetStatuses`。
  - `OrdersListQuery.dateSections` 分組是業務邏輯：`OrderListFeature.State.dateSections(of:locale:)`，讀自己的 `dateContext`；`OrdersCompactView` 傳入同一次快照的 `snapshot.orders`，維持單次篩選。比照 `OrderMergeFeature.State.candidateSections(locale:)`。
  - `OrderEditDraftOperations.categoriesDisplayText` 只是頓號串接：刪除，`OrderEditBasicSection` 就地寫 `store.draft.categories.formatted(.ideographicCommaList(omitsBlank: false))`。`omitsBlank: false` 的輸出就是 `joined(separator: "、")`，與現行相同 (讀 `IdeographicCommaListFormatStyle.format` 確認)。
  - 費率百分比與成本圓餅見後兩個決策。
- 以上「寫回」或「抽 Private Method」的界線 (一兩行、十行、15 行) 由實作者依 kit 原文逐個判斷，在回報列出各成員的最後去處，供審查核對。
- 主對話代定。替代方案：全部保留成 Feature 的 Private Method。不採用：kit 規定只用一次的小段邏輯留在原處。

### 容器計畫成為 OrdersFeature.State 的方法

- `OrdersContainerPlan` 的 4 個成員只讀 `OrdersFeature.State` 並回傳結果值，reducer 呼叫，依 K4 寫成 `State` 本體的非 private 方法，參數 `state:` 改讀 `self`：
  - `fulfill(_:state:context:formID:)` 改名 `requestOutcome(for:context:formID:)`，`writeResult(_:state:)` 改名 `writeOutcome(for:)`，名稱對應回傳的 `OrdersRequestOutcome`、`OrdersWriteOutcome`，也避免與 Feature 既有的 private `fulfill(_:state:)` 混淆。
  - `requiresFormID(_:)`、`requiresDateContext(_:)` 不改名。
- 全部寫在投影擁有者的主檔 `Root/OrdersFeature.swift`，符合「主檔以外不接收 `inout` 容器 State」；`ProjectionWriteBoundary` 的正式掃描不會新增命中 (t17、t1p 讀碼判斷，5.3 完整單元測試確認)。
- `OrderSummaryPrompt` 的 `summaryPrompt` (~20 行) 與 `itemsDigest` (~26 行)、`OrdersEditorOptions.make` 的 `names(master:used:)` 成為 `OrdersFeature.State` 的 private 方法；`make` 本體寫進 `makeEditOptions`，`orderSources`、`reconciliationStatuses` 各一行寫回引數。
- 不寫成 reducer 的 private 方法：那樣 25 個計畫測試只能走 `TestStore`，6 個「缺少識別值或日期」的防衛分支從 reducer 入口到不了 (t1p 8-A)。
- 「先問需要的識別值與日期、再產生結果」的兩段式流程是當初輔助型別不能持有依賴才有的，併進 Feature 後可以簡化，但那是行為面的重寫，本 change 不做。
- 主對話代定，依 t17、t1p 一致的建議。

### 費率百分比搬進 OrderEditFeature.State

- **使用者 2026-11-26 決定**，替代方案「留到 `03-order-quote-fee-entries`」與「寫成 View 的 private 方法」不採用。
- `OrderEditFeature.State` 新增三個可讀寫的 computed property：`cardFeeRatePercentage`、`platformFeeRatePercentage`、`paymentFeeRatePercentage`，比照既有的繫結入口 `chargedAmount`、`cardlessDeductionAmount`。
  - get：`draft` 的費率乘以 100。
  - set：輸入先以 `NSDecimalRound(_, _, 2, .plain)` 捨入到兩位小數再除以 100，與 `draft` 現值相同時不寫回。三個 setter 共用的換算寫成 `State` 的 private 方法。
  - 正負數中點都向遠離零的方向捨入 (`.plain`)，與現行相同。
- `OrderEditFeesSection` 改傳 `$store.cardFeeRatePercentage` 等三個百分比綁定；`OrderEditPercentField` 的 `value` 改為直接接收百分比，刪除對換算的呼叫，doc comment 同步。
- `OrderPercentConversionTests` 改寫成 `OrderEditFeatureFeeRatePercentTests`，經 `State` 的三個屬性驗證：
  - 範例百分比的捨入、換算回百分比與負數中點，預期值不變。
  - 「讀取後寫回目前顯示值不寫入」原本以記錄寫入次數的 `Binding` 驗證；改經 `TestStore` 送出相同顯示值的 binding，驗證狀態不變、`isDirty` 為 false。寫入次數在 `State` 屬性上觀察不到，這點的涵蓋改為值不變，在 task 紀錄註明。
- `03-order-quote-fee-entries` 把三個固定費率改成逐筆費用時，沿用這個換算方法；本 change 完成後經使用者同意 ingest 03。

### 成本組成型別巢進 OrderDetailFeature.State

- `OrderCostBreakdown.components` (~36 行) 只被 `OrderDetailFeature.State.costComponents` 使用一次，本體寫進 `costComponents`。
- `donutSlices` 唯一的呼叫端是 `OrderDetailCostView.donutSegments`：內容是把 `Decimal` 轉成圖表用的 `Double`，加上以系統樣式 `.twd(locale:)` 產生朗讀金額，依 kit `file-templates.md`「ViewModel 暴露原始型別，View 以 FormatStyle 就地格式化」寫回 `donutSegments` 的同一個 `map`；`DonutSlice` 沒有使用者，刪除。它的 2 個測試一起刪除，畫面由 `SnapshotOrderDetailTests` 的成本快照涵蓋。主對話代定 (t17 建議)。
- `Component` 與 `Tone` 由 `OrderDetailFeature.State` 產生、`OrderDetailContentView`、`OrderDetailCostView` 讀取，依 kit `file-templates.md`「會被 ViewModel 讀寫的狀態型別一律宣告在 ViewModel 的 Nested Types」，改成 `OrderDetailFeature.State.CostComponent` (`Tone` 巢在其中)，依 `formatting.md`「巢狀型別」寫在 `State` 本體；刪除 `OrderCostBreakdown.swift`。主對話代定 (t17 列的兩案中選 b)。
- `OrderCostBreakdownTests` 改寫成 `OrderDetailFeatureCostTests`：`components_*` 經 `State.costComponents` 驗證，`componentTitle_*` 隨型別改名。`components_貨到付款_含三種運費與七種色調` 若與 `OrderDetailFeatureTests.costComponents_貨到付款_提供七項金額與色調` 逐行比對後是子集就刪除，否則保留。

### 類別篩選列拆成兩個頂層 View

- **使用者 2026-11-26 決定**：`OrderCategoryFilterRows` 的 `SearchRow`、`AllAndEmptyRows` 拆成 `Components/OrderCategorySearchRow.swift`、`Components/OrderCategoryAllAndEmptyRows.swift` 兩個頂層 View，刪除原檔。kit `coding-style.md` 列的命名空間用途 (常數群、純 static 工具、`<Name>Records`) 不含 View。名稱主對話代定 (t17 建議)。
- 兩處呼叫端 `OrderCategoryPickerSheet`、`OrderFilterCategorySection` 改用新型別；原檔的兩個 `#Preview` 隨 View 搬到各自的檔，Preview 與本體同檔。
- 列的內容、`.id`、accessibility identifier 不變；`.claude/rules/ios-navigation.md` 引用 `OrderCategoryFilterRows.SearchRow` 的例子改指 `OrderCategorySearchRow`。

### 保留的命名空間與存取層級

- `OrderStatusRules` (2 與 4 個呼叫型別)、`OrderFilterConfirmations` (兩個 Feature 的 `Destination.State`) 不動。
- `OrderCategoryGroups` 的成員都有 `OrderCategoryPickerFeature` 與 `OrderFilterFeature` 兩個呼叫型別，留在命名空間。內層多載 `groups(categories:orders:campaigns:context:)` 的正式呼叫端只有同命名空間的外層多載，依 kit「存取層級依實際呼叫範圍，不為了測試放寬」改成 private。
  - 直接呼叫它的 13 處測試 (`OrderCategoryGroupsTests` 8、`OrderCategoryGroupsEntryPointTests` 1、`BLUITestSeedCategoryFilterTests` 的 helper 1、`OrdersFeaturePerformanceTests` 2、`OrdersFeaturePerformanceTestSupport` 1) 改經外層多載，以 `catalog: LookupCatalog(categories:)` 傳入主檔類別。
  - 外層多載會把訂單上出現的類別也併進來 (`OrdersListQuery.mergedCategories`)，固定資料要逐案確認：訂單類別都在主檔清單內時結果相同；不在時改寫固定資料讓預期值不變。數量不變。
- `OrdersListQuery` 只留 `mergedCategories` (3 個呼叫型別) 與 `availablePaymentMethods` (2 個)，型別說明改成描述這兩個成員。不併進 `OrderCategoryGroups`：規則不要求，主對話代定。
  - **使用者 2026-11-26 決定** (5.2 審查 t17 指出)：`OrdersListQuery.swift` 整檔從 `Presentation/OrderList/Queries/` 移到 `Features/Orders/Domain/`，內容不變。`Domain/OrderCategoryGroups` 呼叫 `mergedCategories`，留在 Presentation 會讓 Domain 依賴 Presentation (kit「Domain 只依賴 Core 與 Foundation」)。
- `OrderFilterPreviewFixtures` 由 5 個檔的 `#Preview` 與 `SnapshotOrdersBaselineTests` 共用，屬 kit「App 與測試 target 共用的資料」，不適用成員規則。主對話代定 (t1p 8-E)。
- `OrdersRequestOutcome` 搬遷後只有 `OrdersFeature` 使用，kit 沒有要求巢進 Feature，維持頂層型別。

### 03-format-styles 留下的兩個成員

- `categoriesDisplayText` 改用頓號串接樣式 (見「搬遷去處依呼叫方式決定」)。
- `filterSummary` 的各段以 `" · "` 串接，類別兩項以上顯示筆數、一項顯示原名，沒有頓號串接 (`OrdersListQuery.swift` 讀碼)；它是挑選與組合文案的 helper，本 change 只搬進 `OrderListFeature.State.filterSummary(language:)`，不改輸出。03 proposal 的描述不精確，不影響本 change。

### 測試的改寫、刪除與命名

- 成員搬成 private 後由擁有者的測試涵蓋，不為了測試放寬存取層級：改測 `State` 的方法與 computed property，或走 Feature 的 `TestStore`。
- **與擁有者既有測試重複的才刪除**，共 24 個 (t1p 依名稱、action 與 Given 對照；逐行比對過斷言的只有 3 處)：
  - 實作者刪除前逐條比對既有測試的 Given、送出的 action 與全部斷言，確認是超集；不是超集的改寫成擁有者的 `TestStore` 測試保留。
  - 每個 task 的紀錄列出刪除的測試與對應的既有測試。
  - 已知不刪、要轉寫的：`batchStatusChanged_混合狀態與選取_只請求實際變更`、`batchStatusChanged_狀態沒有變更_退出並清空選取`、`clearFilters_單項或混合條件啟用_還原預設並保留狀態與搜尋` (8 組參數)；`isActive_各種篩選值_依非預設值判斷` 受測的是 `OrderFilterSelection`，搬到新檔 `OrderFilterSelectionTests.swift`。
- 測試檔依 kit「`<TypeUnderTest><行為>Tests`」改名 (以 `mv` 搬檔，agent 不做 git 寫入)：

| 現有檔 (`BuyLedgerTests/Features/Orders/`) | 去處 |
| --- | --- |
| `OrdersBatchOperationsTests.swift` | 刪除；留下的 3 個併入 `OrderListFeatureSelectionTests.swift`；`writes_批次寫入成功_依編號套用變更` 與 `OrderWritesFeatureBatchDeleteTests` 的對應測試比對，重複就刪，否則搬進 `OrdersFeatureStatusWritesTests.swift` |
| `OrdersFilterOperationsTests.swift` | 刪除；`isActive` 搬到 `OrderFilterSelectionTests.swift` |
| `OrdersFilterOperationsClearFiltersTests.swift` | 刪除；參數化測試轉寫後併入 `OrderListFeatureClearFiltersTests.swift` |
| `OrdersFilterOperationsFilterSheetTests.swift`、`OrdersFilterOperationsSearchTests.swift` | 刪除 (全部重複) |
| `OrdersFilterOperationsFilteredOrdersTests.swift` | 改名 `OrderListFeatureFilteredOrdersTests.swift` |
| `OrdersFilterOperationsTestSupport.swift` | 刪除；`makeOrder` 搬進 `Support/OrderListFeatureTestSupport.swift`，`date(year:month:day:)` 成為 `OrderListFeatureFilteredOrdersTests` 的 `private func` |
| `OrdersQueryTests.swift` | 改名 `OrderListFeatureFilterCriteriaTests.swift`，private helper 改建 `OrderListFeature.State` 讀 `filteredOrders` |
| `OrdersQueryCategoriesTests.swift` | 拆開：2 個 `filteredOrders` 併入上一列；`hasAvailableCategories` 併入 `OrderListFeatureFilterLabelsTests.swift`；`mergedCategories` 改名 `OrdersListQueryTests.swift` |
| `OrdersContainerPlanTests.swift` | 改名 `OrdersFeatureRequestRequirementsTests.swift` |
| `OrdersContainerPlanRequestsTests.swift`、`OrdersContainerPlanCategoriesTests.swift` | 併成 `OrdersFeatureRequestOutcomeTests.swift` |
| `OrdersContainerPlanRequestPresentationTests.swift` | 改名 `OrdersFeatureRequestPresentationTests.swift` |
| `OrdersContainerPlanWritesTests.swift` | 改名 `OrdersFeatureWriteOutcomeTests.swift` |
| `OrdersContainerPlanTestSupport.swift` | 刪除；`now`、`calendar`、`makeRuleState`、`makeState(orders:)` 併入 `Support/OrdersFeatureTestSupport.swift` (名稱不變，該檔目前沒有同名成員)；`editState(of:)` 成為 `OrdersFeatureRequestPresentationTests` 的 `private func` |
| `OrderSummaryPromptTests.swift` | 改名 `OrdersFeatureSummaryPromptTests.swift`，經 `requestOutcome(for:)` 的 AI 摘要結果讀提示 |
| `OrderCostBreakdownTests.swift` | 改寫成 `OrderDetailFeatureCostTests.swift` |
| `OrderPercentConversionTests.swift` | 改寫成 `OrderEditFeatureFeeRatePercentTests.swift` |
| `OrderEditDraftOperationsTests.swift` | 刪除；頓號串接的一項、多項與空清單由 `IdeographicCommaListFormatStyleTests` 的 `omitsBlank: false` 案例涵蓋 (讀碼確認) |

- `OrdersFeatureSummaryPromptTests` 改經擁有者後，輸入訂單來自 `state.list.filteredOrders`，選取類別會先篩訂單，`state.list.dateContext` 也要先設：固定資料改成訂單類別與選取類別一致，提示的預期字面值不變。
- `RootFeatureLookupRenameTests` 原本拿 `OrdersEditorOptions` 對 store 的結果再算一次，改讀 `store.state.orders.makeEditOptions(now:calendar:)` 的結果，仍是對受測輸出斷言。
- 守門 `Guards/OrderListSnapshotSourceScanTests`：
  - 兩條讀 `Queries/OrdersListQuery.swift` 的快照測試，在本體併入 `State` 後互相矛盾，合併成一條：`OrderListFeature.swift` 的 `func listSnapshot()` 本體內 `filteredOrders` 恰好出現一次。
  - `dateSections` 那條改指 `OrderListFeature.swift` 的新宣告，斷言本體不再呼叫 `filteredOrders`。
  - 讀不到檔案會丟錯、找不到宣告時 `#require` 失敗，漏改會轉紅，不會靜默通過。
- `ProjectionWriteBoundaryGuardsTests`、`ProjectionWriteBoundaryOrdersTests` 合成樣本的 `relativePath` 只是標籤、不讀實體檔，改成仍存在的非擁有者檔 (例如 `Presentation/OrderList/OrderListFeature.swift`)，讓樣本不指向已刪的檔；`OrderDraft+WriteResult.swift` 的樣本標籤不動 (該檔仍存在)。

## Implementation Contract

- capability-level observable behavior 不變：畫面文字、key、accessibility identifier、篩選與批次結果、AI 摘要提示、成本組成的金額與色調都與 HEAD `35c76c00` 相同。
- 驗收：
  - `grep -rnE 'OrderMergeCandidates|OrderEditPickerOperations|OrdersDetailSelection|OrdersContainerPlan|OrdersEditorOptions|OrderSummaryPrompt|OrderCostBreakdown|OrderListDestinationOperations|OrderListInteraction|\bOrdersQuery\b|OrdersBatchOperations|OrdersFilterOperations|OrderPercentConversion|OrderEditOptionNormalizer|OrderEditDraftOperations|OrderCategoryFilterRows' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests apps/ios/BuyLedgerUITests` 沒有輸出。
  - 同一個 pattern 掃 `apps/ios/CLAUDE.md`、`apps/ios/README.md`、`.claude/rules/` 沒有輸出 (`openspec/` 的 `@trace` 與 archive 不算)。
  - `apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Operations/` 與 `OrderEdit/Operations/` 兩個資料夾不存在。
  - 保留的 5 個命名空間 (`OrderStatusRules`、`OrderCategoryGroups`、`OrdersListQuery`、`OrderFilterPreviewFixtures`、`OrderFilterConfirmations`) 的每個非 private 成員都有兩個以上的正式呼叫型別，或屬 kit「不適用」的類別；由 5.2 審查逐成員核對。
  - 完整 `BuyLedgerTests` 在 iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`，淺色) 0 失敗，snapshot 不重錄；`@Test` 數的增減與各 task 紀錄的刪除清單一致 (盤點估計約 −26 到 −28，推估，以 5.3 實際執行數確認)。
  - UI 測試在 iPhone 17 與 iPad Air 11-inch (M4) (`87D1F7D3-6EF8-4872-A56B-55EBC3D39160`) 各跑一次走到本 change 改動路徑的 19 個類別與 12 個方法 (清單見 5.4)，0 失敗。
- 失敗時：
  - 型別檢查逾時：見 Risks。
  - 重複測試比對後發現不是超集：轉寫保留，不刪。
  - 擁有者入口測試建立不出：停下回報主對話，由使用者決定 (kit 未規定)。

## Risks / Trade-offs

- [三個 Feature 主檔變長 (推估 `OrderListFeature.swift` 約 650 行、`OrdersFeature.swift` 約 640 行、`OrderEditFeature.swift` 約 700 行，以 `wc -l` 在 5.1 實測)] → kit 不允許跨檔 extension 自己的型別，也沒有單檔行數上限；唯一的拆法是抽子 Feature，屬行為設計，本 change 不做。之後清單的篩選或多選再加功能時，先評估把篩選抽成子 Feature。
- [`OrderListFeature.core` 攤平後約 25 個 case，含多層巢狀 pattern，可能型別檢查逾時] → 依 `apps/ios/CLAUDE.md` 拆成具名的 `Reduce` 段，段間明列 case 清單、不用預設分支；仍逾時才把該段改回 Feature 的 Private Method，在 task 紀錄寫明。
- [刪除重複測試時靜默掉涵蓋] → 逐條比對斷言後才刪，紀錄對應的既有測試；5.2 審查複核刪除清單。
- [清單與篩選的規則從純函式測試改成只剩 `TestStore` 一層涵蓋] → 已知取捨，kit 規定測試經擁有者驗證；`State` 的 computed property 與方法仍可直接測。
- [費率百分比的「同值不寫回」改成觀察值不變] → 寫入次數在 `State` 屬性上無法觀察，結果相同；在 3.2 紀錄註明。
- [`OrderCategoryGroups` 內層改 private 後，測試的固定資料語意改變] → 逐案確認訂單類別都在主檔清單內，預期值不變。
- [parked 的 `03-order-quote-fee-entries` 引用 `OrderCostBreakdown.swift`、`OrderCostBreakdownTests`、`OrderPercentConversionTests` 與 `OrderEdit/ (… Operations …)`] → 本 change 完成後經使用者同意 `/spectra-ingest` 03。`04-remove-legacy-fee-fields` 的 artifact 沒有引用本 change 改動的檔名 (t17 grep 0 處)。

## Migration Plan

- 每個 task 結束時都能編譯、受影響的測試通過：
  - 訂單清單分三段 (批次與互動 → 篩選與目的地 → 查詢)，前一段留下的呼叫先改成直接呼叫舊命名空間，下一段再收掉。
  - 容器先搬計畫 (2.1)，再把它呼叫的編輯選項與摘要提示收成 private (2.2)。
- 純程式碼搬遷，不涉及資料與 schema；回退以 git 還原本 change 的提交即可。

## Open Questions

(無)
