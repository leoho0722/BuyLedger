## Why

ios-dev-kit 8.2.0 `coding-style.md`「命名空間以成員為單位判斷」規定只被一個型別呼叫的成員搬回該型別。Orders 的 21 個無 case enum 共 79 個成員，其中 64 個只有一個呼叫型別；`apps/ios/CLAUDE.md` 的過渡例外也還列著 `OrderEditPickerOperations`、`OrderListInteraction` 與 `OrdersContainerPlan+Writes`／`+Requests` 待收回。使用者 2026-11-22 決定在 `02-ios-dev-kit-namespace-members`、`03-ios-dev-kit-format-styles` 之後以本 change 處理 (見 02 design「拆成三個 change」)；`03-order-quote-fee-entries` 會大改 Orders，先對齊才不會寫在舊結構上。

## What Changes

- 依成員搬遷 Orders 的命名空間 (2026-11-25 唯讀盤點，腳本實測：搬 64、改用頓號串接樣式後刪 1、保留 14，沒有無呼叫端的成員)：
  - 訂單清單：`OrdersFilterOperations`、`OrderListInteraction`、`OrderListDestinationOperations`、`OrdersBatchOperations`、`OrdersQuery` 全部，以及 `OrdersListQuery` 的 8 個成員，搬進 `OrderListFeature` (`OrdersFilterOperations` 其中 4 個搬進 `OrderFilterFeature`)。
    - `syncCommittedSelection` 依 kit 8.2.0 K4 改成 `State` 本體非 private 的 `mutating func`。
    - 批次目標狀態改成 `State` 的 computed property，由工具列讀取；日期分組改成 `State` 的方法。
    - 呼叫只有幾行的成員寫回 reducer 的 case，超過十行的 case 抽成 Feature 的 Private Method。
  - 訂單容器：`OrdersContainerPlan` (含 `+Writes`、`+Requests`)、`OrdersEditorOptions`、`OrderSummaryPrompt` 搬進 `OrdersFeature.State`。容器計畫改成 `State` 本體的非 private 方法，名稱改為 `requestOutcome(for:context:formID:)`、`writeOutcome(for:)`，`requiresFormID`、`requiresDateContext` 不改名。
  - 訂單編輯：`OrderEditDraftOperations` 搬進 `OrderEditFeature`；`categoriesDisplayText` 刪除，畫面改用 03 新增的頓號串接樣式。費率百分比換算 `OrderPercentConversion` 改成 `OrderEditFeature.State` 的三個百分比屬性，`OrderEditFeesSection` 改綁定它們 (使用者 2026-11-26 決定)。
  - 選項選擇器、合併、詳情導覽與成本組成：
    - `OrderEditPickerOperations`、`OrderEditOptionNormalizer` 搬進 `OrderEditPickersFeature`。
    - `OrderMergeCandidates` 寫回 `OrderMergeFeature.State` 的 init。
    - `OrdersDetailSelection` 寫進 `OrdersDetailNavigationFeature.State` 的同名方法。
    - `OrderCostBreakdown` 的成本組成寫進 `OrderDetailFeature.State.costComponents`，圓餅區塊寫回 `OrderDetailCostView`，`Component`／`Tone` 改巢進 `OrderDetailFeature.State` 為 `CostComponent`。
- 保留的命名空間：
  - `OrderStatusRules`、`OrderFilterConfirmations` 不動。
  - `OrderCategoryGroups` 的內層 `groups(categories:orders:campaigns:context:)` 只有同命名空間呼叫，改成 private。
  - `OrdersListQuery` 只剩 `mergedCategories`、`availablePaymentMethods`。
  - `OrderFilterPreviewFixtures` 屬 kit「App 與測試 target 共用的資料」，不適用。
- `OrderCategoryFilterRows` 的兩個巢狀 View 拆成頂層的 `OrderCategorySearchRow`、`OrderCategoryAllAndEmptyRows` (使用者 2026-11-26 決定)。
- 刪除 15 個被解散命名空間的檔案、`OrdersContainerPlan+Writes.swift`、`OrdersContainerPlan+Requests.swift` 與 `OrderCategoryFilterRows.swift`；`OrderList/Operations/`、`OrderEdit/Operations/` 兩個資料夾不再存在。
- 測試 (2026-11-25 唯讀盤點：94 個 `@Test` 直接呼叫或引用被搬走的成員)：
  - 改經擁有者驗證 (`State` 的方法與 computed property，或 Feature 的 `TestStore`)，情境與預期值逐條保留。
  - 與擁有者既有 `TestStore` 測試重複的 24 個，逐行確認既有測試涵蓋全部斷言後刪除；圓餅區塊的 2 個隨成員寫回 View 刪除。
  - 以被解散命名空間命名的測試檔與 `TestSupport` 改名、搬移或併入擁有者的檔案。
  - 守門測試 `OrderListSnapshotSourceScanTests` 改讀 `OrderListFeature.swift`；`ProjectionWriteBoundary*Tests` 合成樣本的路徑標籤換成仍存在的檔案。
- 文件：同步 `apps/ios/CLAUDE.md` (輔助型別規則、子資料夾範例、兩條過渡例外)、`apps/ios/README.md` 的專案結構，以及 `.claude/rules/ios-data-layer.md`、`ios-unit-tests.md`、`ios-navigation.md` 中的名稱引用。

## Non-Goals

- 過渡例外的另外 4 個跨檔 extension 檔 (`OrderDraft+WriteResult`、`LedgerOrder+OrderMutation`、`LedgerOrder+Samples`、`OrderStatus+Presentation`)：使用者 2026-11-26 決定另開 change，排在 `05-ios-dev-kit-8-test-fixtures` 之後。
- `OrderFeeEntryResolver` 三個沒有正式呼叫端的成員：依 02 的決定保留到 `03-order-quote-fee-entries`。
- 容器「先問需要的識別值與日期、再產生結果」的兩段式流程簡化成單一 reducer 方法：屬行為面的重寫，本 change 只依成員搬遷。
- 測試固定資料整理屬 `05-ios-dev-kit-8-test-fixtures`：重複的 `makeOrder`、`OrdersContainerPlanTestSupport.now` 這個 `fixedNow` 以外的第二個固定時間、`OrdersFeaturePerformanceTestSupport` 與 `OrderServiceResidueTestSupport` 的命名、Guards 工具型別清查。
- 被吸收的成員讓 `OrderListFeature.swift`、`OrdersFeature.swift`、`OrderEditFeature.swift` 變長，本 change 不拆子 Feature (理由見 design)。
- `mergedCategories` 不併進 `OrderCategoryGroups`，`OrdersRequestOutcome` 不巢進 `OrdersFeature`：規則不要求，維持最小改動。
- 不修改 `04-remove-legacy-fee-fields` 與 parked 的 `03-order-quote-fee-entries` 的 artifact；本 change 完成後，經使用者同意以 `/spectra-ingest` 更新 03 引用的 `OrderCostBreakdown`、`OrderPercentConversionTests` 與 `OrderEdit/Operations/`。
- 畫面、資料與無障礙行為不變：文字、key、accessibility identifier 與 String Catalog 逐字維持現狀。

## Impact

- Affected specs: none
- Affected code:
  - New:
    - apps/ios/BuyLedger/Features/Orders/Presentation/Components/OrderCategorySearchRow.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/Components/OrderCategoryAllAndEmptyRows.swift
    - apps/ios/BuyLedgerTests/Features/Orders/ 下改名或拆出的測試檔 (OrderFilterSelectionTests.swift、OrderListFeatureFilteredOrdersTests.swift、OrderListFeatureFilterCriteriaTests.swift、OrdersFeatureRequestRequirementsTests.swift、OrdersFeatureRequestOutcomeTests.swift、OrdersFeatureRequestPresentationTests.swift、OrdersFeatureWriteOutcomeTests.swift、OrdersFeatureSummaryPromptTests.swift、OrderDetailFeatureCostTests.swift、OrderEditFeatureFeeRatePercentTests.swift)
  - Modified:
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/OrderListFeature.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrdersListQuery.swift (移到 apps/ios/BuyLedger/Features/Orders/Domain/OrdersListQuery.swift)
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderFilter/OrderFilterFeature.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/Root/OrdersFeature.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Views/OrdersToolbarContent.swift、OrdersCompactView.swift、OrdersRegularListContent.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/OrderEditFeature.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditBasicSection.swift、OrderEditFeesSection.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Views/OrderEditPercentField.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEditPickers/OrderEditPickersFeature.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderMerge/OrderMergeFeature.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersDetailNavigation/OrdersDetailNavigationFeature.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderDetail/OrderDetailFeature.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderDetail/Views/OrderDetailCostView.swift、OrderDetailContentView.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderCategoryPicker/OrderCategoryPickerSheet.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderFilter/Views/OrderFilterCategorySection.swift
    - apps/ios/BuyLedger/Features/Orders/Domain/OrderCategoryGroups.swift
    - apps/ios/BuyLedgerTests/ 下引用被搬走成員的測試、apps/ios/BuyLedgerTests/Support/OrdersFeatureTestSupport.swift、OrderListFeatureTestSupport.swift、Guards/OrderListSnapshotSourceScanTests.swift、Guards/ProjectionWriteBoundary/ 兩個測試檔
    - apps/ios/CLAUDE.md、apps/ios/README.md、.claude/rules/ios-data-layer.md、.claude/rules/ios-unit-tests.md、.claude/rules/ios-navigation.md
  - Removed:
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Operations/ (OrdersFilterOperations.swift、OrderListInteraction.swift、OrderListDestinationOperations.swift、OrdersBatchOperations.swift)
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrdersQuery.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/ 的 OrdersContainerPlan.swift、OrdersContainerPlan+Writes.swift、OrdersContainerPlan+Requests.swift、OrdersEditorOptions.swift、OrderSummaryPrompt.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Operations/ (OrderEditDraftOperations.swift、OrderPercentConversion.swift、OrderEditOptionNormalizer.swift)
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEditPickers/OrderEditPickerOperations.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderMerge/OrderMergeCandidates.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersDetailNavigation/OrdersDetailSelection.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderDetail/OrderCostBreakdown.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/Components/OrderCategoryFilterRows.swift
    - apps/ios/BuyLedgerTests/Features/Orders/ 的 OrdersBatchOperationsTests.swift、OrdersFilterOperations*Tests.swift (5 檔)、OrdersFilterOperationsTestSupport.swift、OrdersQueryTests.swift、OrdersQueryCategoriesTests.swift、OrdersContainerPlan*Tests.swift (5 檔)、OrdersContainerPlanTestSupport.swift、OrderSummaryPromptTests.swift、OrderCostBreakdownTests.swift、OrderPercentConversionTests.swift、OrderEditDraftOperationsTests.swift (改名者見 New)
- Compatibility: no capability-level observable behavior changes
