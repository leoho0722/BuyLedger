<!--
實際分派 (2026-11-26 apply)：使用者指示只派給 herdr 的 t8 (claude-haiku-max-impl)、t16 (claude-sonnet-xhigh-impl)，真有必要才另開 `haiku-max-implementer` 子代理；下列暫定的 t1n、t9 改由這兩位接手，各 task 的實作者記在該 task 下方。
平行組與分工 (2026-11-26 依 `hc ls` 暫定，主對話代定；apply 時重查 `hc ls` 再指派)：
- 組 A 訂單清單 (1.1 → 1.2 → 1.3)：三段都改 `OrderListFeature.swift`，同一位實作者依序做，暫定 t16 (claude-sonnet-xhigh-impl)。
- 組 B 訂單容器 (2.1 → 2.2)：都改 `OrdersFeature.swift`，暫定 t1n (codex-sol-xhigh-impl)。
- 組 C 訂單編輯 (3.1 → 3.2)：都改 `OrderEditFeature.swift`，暫定 t9 (codex-luna-max-impl)。
- 組 D 其他 (4.1、4.2 可同時；4.3 在 1.3 之後)：暫定 t8 (claude-haiku-max-impl)。
- 組 A 至 D 改的檔互不重疊 (2026-11-25 盤點逐檔比對)，可同時進行；例外是 4.3 與 1.3 都改 `App/Testing/BLUITestSeedCategoryFilterTests.swift`。
- 組 E：5.1 文件與守門樣本由主對話做；5.2 審查由 t17 審正式程式碼、t1p 審測試 (兩位做過唯讀盤點、沒有參與實作)，主對話同時審查；5.3、5.4 由主對話執行。
- 共同規則：
  - 實作者只改檔案，不 build、不跑測試、不做 git 寫入；搬檔與改名用 `mv`。Codex 實作者交回前對改到的 Swift 檔跑 `swiftc -parse`。
  - 改到的檔整檔對齊 kit (`apps/ios/CLAUDE.md`「ios-dev-kit 規範與專案差異」)；行寬以字元計，不改寫合規的內容。
  - 每個實作 task 交回時列出：每個成員的最後去處 (寫回呼叫處、`State` 方法或 computed、Feature Private Method)，以及刪除的測試與對應的既有測試。
  - 主對話在每個 task 交回後於 iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 跑該 task 列出的測試類別，執行數大於 0；同一時間只跑一組測試。
- 各組改的檔 (正式程式碼在 `apps/ios/BuyLedger/Features/Orders/`，測試在 `apps/ios/BuyLedgerTests/`)：
  - 1.1：`Presentation/OrderList/OrderListFeature.swift`、`Presentation/OrderList/Operations/OrdersBatchOperations.swift` 與 `OrderListInteraction.swift` (刪除)、`Presentation/Root/Views/OrdersToolbarContent.swift`；測試 `Features/Orders/OrdersBatchOperationsTests.swift` (刪除)、`OrderListFeatureSelectionTests.swift`、`OrdersFeatureStatusWritesTests.swift` (視比對結果)。
  - 1.2：`OrderListFeature.swift`、`Operations/OrdersFilterOperations.swift` 與 `OrderListDestinationOperations.swift` (刪除)、`Presentation/OrderFilter/OrderFilterFeature.swift`；測試 `Features/Orders/` 的 `OrdersFilterOperationsTests.swift`、`OrdersFilterOperationsClearFiltersTests.swift`、`OrdersFilterOperationsFilterSheetTests.swift`、`OrdersFilterOperationsSearchTests.swift` (刪除)、`OrderFilterSelectionTests.swift` (新增)、`OrderListFeatureClearFiltersTests.swift`。
  - 1.3：`OrderListFeature.swift`、`Presentation/OrderList/Queries/OrdersQuery.swift` (刪除) 與 `OrdersListQuery.swift`、`Presentation/Root/Views/OrdersCompactView.swift`；測試 `Features/Orders/` 的 `OrdersQueryTests.swift` (改名 `OrderListFeatureFilterCriteriaTests.swift`)、`OrdersQueryCategoriesTests.swift` (拆開，新增 `OrdersListQueryTests.swift`)、`OrderListFeatureFilterLabelsTests.swift`、`OrderListFeatureDatesTests.swift`、`OrdersFilterOperationsFilteredOrdersTests.swift` (改名 `OrderListFeatureFilteredOrdersTests.swift`)、`OrdersFilterOperationsTestSupport.swift` (刪除)、`OrderListFeatureFilterSheetTests.swift`，以及 `Support/OrderListFeatureTestSupport.swift`、`App/Testing/BLUITestSeedCategoryFilterTests.swift`、`Guards/OrderListSnapshotSourceScanTests.swift`。
  - 2.1：`Presentation/Root/OrdersFeature.swift`、`Presentation/Root/Plans/OrdersContainerPlan.swift`、`OrdersContainerPlan+Writes.swift`、`OrdersContainerPlan+Requests.swift` (刪除)；測試 `Features/Orders/` 的 5 個 `OrdersContainerPlan*Tests.swift` (改名或合併) 與 `OrdersContainerPlanTestSupport.swift` (刪除)、`OrdersFeatureFormPrefillTests.swift`、`OrdersFeatureDateRefreshTests.swift`，以及 `Support/OrdersFeatureTestSupport.swift`、`Features/App/RootFeatureForegroundTests.swift`。
  - 2.2：`OrdersFeature.swift`、`Plans/OrdersEditorOptions.swift` 與 `OrderSummaryPrompt.swift` (刪除)；測試 `Features/Orders/OrderSummaryPromptTests.swift` (改名 `OrdersFeatureSummaryPromptTests.swift`)、`Features/App/RootFeatureLookupRenameTests.swift`。
  - 3.1：`Presentation/OrderEdit/OrderEditFeature.swift`、`OrderEdit/Operations/OrderEditDraftOperations.swift` (刪除)、`OrderEdit/Views/Sections/OrderEditBasicSection.swift`；測試 `Features/Orders/OrderEditDraftOperationsTests.swift` (刪除)。
  - 3.2：`OrderEditFeature.swift`、`OrderEdit/Operations/OrderPercentConversion.swift` (刪除)、`OrderEdit/Views/OrderEditPercentField.swift`、`OrderEdit/Views/Sections/OrderEditFeesSection.swift`；測試 `Features/Orders/OrderPercentConversionTests.swift` (改寫成 `OrderEditFeatureFeeRatePercentTests.swift`)。
  - 4.1：`Presentation/OrderEditPickers/OrderEditPickersFeature.swift` 與 `OrderEditPickerOperations.swift` (刪除)、`OrderEdit/Operations/OrderEditOptionNormalizer.swift` (刪除)、`Presentation/OrderMerge/OrderMergeFeature.swift` 與 `OrderMergeCandidates.swift` (刪除)、`Presentation/OrdersDetailNavigation/OrdersDetailNavigationFeature.swift` 與 `OrdersDetailSelection.swift` (刪除)；測試 `Features/Orders/OrderMergeFeatureTests.swift`。
  - 4.2：`Presentation/OrderDetail/OrderDetailFeature.swift` 與 `OrderCostBreakdown.swift` (刪除)、`OrderDetail/Views/OrderDetailCostView.swift`、`OrderDetailContentView.swift`；測試 `Features/Orders/OrderCostBreakdownTests.swift` (改寫成 `OrderDetailFeatureCostTests.swift`)、`OrderDetailFeatureTests.swift` (視比對結果)。
  - 4.3：`Domain/OrderCategoryGroups.swift`、`Presentation/Components/OrderCategoryFilterRows.swift` (刪除) 與新增的 `OrderCategorySearchRow.swift`、`OrderCategoryAllAndEmptyRows.swift`、`Presentation/OrderCategoryPicker/OrderCategoryPickerSheet.swift`、`Presentation/OrderFilter/Views/OrderFilterCategorySection.swift`；測試 `Features/Orders/` 的 `OrderCategoryGroupsTests.swift`、`OrderCategoryGroupsEntryPointTests.swift`、`OrdersFeaturePerformanceTests.swift`、`OrdersFeaturePerformanceTestSupport.swift`，以及 `App/Testing/BLUITestSeedCategoryFilterTests.swift`。
  - 5.1：`apps/ios/CLAUDE.md`、`apps/ios/README.md`、`.claude/rules/ios-data-layer.md`、`.claude/rules/ios-unit-tests.md`、`.claude/rules/ios-navigation.md`、`Guards/ProjectionWriteBoundary/ProjectionWriteBoundaryGuardsTests.swift`、`ProjectionWriteBoundaryOrdersTests.swift`。
-->

## 1. 訂單清單

- [x] 1.1 依 design「搬遷去處依呼叫方式決定」，把批次操作與清單互動收回 `OrderListFeature`：
  - `OrderListInteraction.apply` 的各個 view case 攤平進 `OrderListFeature` 的 `core`，逐一列出、不用預設分支；其中呼叫 `OrdersFilterOperations`、`OrderListDestinationOperations` 的地方暫時直接呼叫它們，由 1.2 收掉。
  - `OrdersBatchOperations` 的多選切換、全選、清除選取寫回 `core`；`batchStatusChanged` 寫回後超過十行，抽成 Feature 的 Private Method；`targetStatuses()` 改成 `State` 的非 private computed property `batchTargetStatuses`，`OrdersToolbarContent` 改讀 `store.batchTargetStatuses`。
  - 刪除 `OrdersBatchOperations.swift`、`OrderListInteraction.swift`。
  - 測試：`OrdersBatchOperationsTests` 的 7 個與 `OrderListFeatureSelectionTests` 同名情境的測試逐條比對後刪除；`targetStatuses` 與兩個 `batchStatusChanged` (混合狀態與選取、狀態沒有變更) 轉寫成 `OrderListFeature` 的 `TestStore` 或 `State` 測試，併入 `OrderListFeatureSelectionTests.swift`；`writes_批次寫入成功_依編號套用變更` 與 `OrderWritesFeatureBatchDeleteTests` 的對應測試比對，重複就刪，否則搬進 `OrdersFeatureStatusWritesTests.swift`；刪除 `OrdersBatchOperationsTests.swift`。
  - 驗證：實作者內容審查；主對話建置並跑 `OrderListFeatureSelectionTests`、`OrderListFeatureFiltersTests`、`OrdersFeatureStatusWritesTests`、`OrderWritesFeatureBatchDeleteTests`，0 失敗；`grep -rnE 'OrdersBatchOperations|OrderListInteraction' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出；紀錄列出刪除的測試與對應的既有測試。批次改狀態的畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t16 (claude-sonnet-xhigh-impl)。`batchStatusChanged` 抽成 Private Method `requestBatchStatusChange(_:state:)`，其餘批次與互動的 view case 寫回 `core`；`core` 未拆段，建置沒有型別檢查逾時。
    - 刪除 7 個，各自的超集：`selectionModeToggled_一般模式_進入多選` → `selectionModeToggled_未在多選_進入多選`；`selectionModeToggled_多選模式_退出並清空選取` → `selectionModeToggled_多選中已勾選訂單_離開並清空勾選`；`orderSelectionToggled_未勾選的訂單_勾選該訂單` → `orderSelectionToggled_未勾選訂單_加入勾選`；`orderSelectionToggled_已勾選的訂單_取消勾選` → `orderSelectionToggled_已勾選訂單_取消勾選`；`clearSelectionTapped_已有選取_清空集合` → `clearSelectionTapped_已勾選多筆_清空勾選並留在多選`；`batchStatusChanged_目標為已合併_保留狀態與選取` → `batchStatusChanged_目標狀態為已合併_不寫入並維持選取` (以上在 `OrderListFeatureSelectionTests`)；`writes_批次寫入成功_依編號套用變更` → `OrdersFeatureStatusWritesTests.list_批次更新多筆訂單_跳過相同狀態並離開選取` 與 `OrderWritesFeatureBatchDeleteTests.batchStatusChangeRequested_寫入成功_依編號更新現有訂單` (`OrdersFeatureStatusWritesTests.swift` 不改)。
    - 轉寫保留 4 個，併入 `OrderListFeatureSelectionTests`：`batchTargetStatuses_批次狀態清單_保留順序並排除已合併`、`batchStatusChanged_混合狀態與選取_只請求實際變更`、`batchStatusChanged_狀態沒有變更_退出並清空選取`，以及 `selectAllTapped_狀態篩選中_只勾選相符狀態的訂單` (原 `selectAllTapped_清單有篩選_只選相符訂單`：既有測試篩類別、沒有狀態篩選，不是超集)。`@Test` 淨 −7 (原檔 11 個都不是參數化)。
    - 主對話在 iPhone 17 跑 1.1、2.1、3.1、4.1、4.2 合併的受影響 65 個類別 360 條，0 失敗。grep 只剩 `ProjectionWriteBoundaryGuardsTests.swift` 第 150、155 行的合成樣本路徑標籤，屬 5.1。

- [x] 1.2 [after: 1.1] (同改 `OrderListFeature.swift`，且要收掉 1.1 留下的直接呼叫) 依 design「搬遷去處依呼叫方式決定」，把篩選與目的地操作收回兩個 Feature：
  - `OrdersFilterOperations` 屬清單的 10 個成員：單行的篩選值更新、`clearFilters`、`categoryApplied` 寫回 `OrderListFeature.core`；`filterApplied` 寫回後超過十行，抽成 Private Method；`categoryPickerTapped`、`filterSheetTapped` 寫回既有的 private `presentFilterDestination`；`applyNavigation` 寫進既有的 `State.applyFilterNavigation(searchText:category:)`。
  - 屬篩選面板的 4 個 (`filterPendingDatePeriodSelected`、`filterPendingPaymentMethodSelected`、`filterCancelTapped`、`filterDiscardConfirmed`) 寫回 `OrderFilterFeature.core`；`filterCancelTapped` 依 kit 的 guard／else 規範改寫成 `if`／`else`。
  - `OrderListDestinationOperations`：`syncCommittedSelection` 依 kit 8.2.0 K4 改成 `OrderListFeature.State` 本體非 private 的 `mutating func syncCommittedSelection()`；`refreshDateContext` 本體寫進既有的 `State.refreshDateContext(_:)`；`apply` 的 5 個 case 攤平進 `core`。
  - 刪除 `OrdersFilterOperations.swift`、`OrderListDestinationOperations.swift`，`OrderList/Operations/` 資料夾不再存在。
  - 測試：`OrdersFilterOperationsTests` 的 4 個、`OrdersFilterOperationsClearFiltersTests` 的 1 個、`OrdersFilterOperationsFilterSheetTests` 的 9 個、`OrdersFilterOperationsSearchTests` 的 1 個，與 `OrderListFeature*Tests`、`OrderFilterFeatureTests` 的既有測試逐條比對後刪除；`clearFilters_單項或混合條件啟用_還原預設並保留狀態與搜尋` 的 8 組參數轉寫成 `OrderListFeature` 的 `TestStore` 參數化測試，併入 `OrderListFeatureClearFiltersTests.swift`；`isActive_各種篩選值_依非預設值判斷` 搬到新檔 `OrderFilterSelectionTests.swift`。刪除上述 4 個測試檔。
  - 驗證：實作者內容審查；主對話建置並跑 `OrderListFeature` 開頭的全部測試類別、`OrderFilterFeatureTests`、`OrderFilterSelectionTests`、`OrderCategoryPickerFeature` 開頭的測試類別，0 失敗；`grep -rnE 'OrdersFilterOperations\.|OrderListDestinationOperations' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出 (`OrdersFilterOperationsTestSupport` 由 1.3 處理)；`apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Operations/` 不存在。篩選畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t16 (claude-sonnet-xhigh-impl)。`filterApplied` 抽成 Private Method `applyFilterSelection(_:state:)`；`syncCommittedSelection()` 成為 `State` 本體非 private 的 `mutating func`；`filterCancelTapped` 改寫成 `if`／`else`；`core` 攤平後 24 個 case 未拆段，建置沒有逾時。
    - 刪除 14 個，各自的超集：`statusFilterSelected_切換已交付_更新狀態` → `OrderListFeatureFiltersTests.statusFilterSelected_集運中狀態_只列出相符訂單`；`datePeriodSelected_切換本月_更新日期區間` → `OrderListFeatureDatesTests.datePeriodSelected_即時時間與記錄不同_依記錄日期篩選`；`categoryApplied_套用服飾_更新類別並關閉` → `OrderListFeatureCategoryPickerApplyTests.destination_完成兩項類別且日期付款並用_套用類別並關閉`；`paymentMethodFilterSelected_切換現金_更新付款方式` → `OrderListFeatureFiltersTests.paymentMethodFilterSelected_分類與付款方式篩選並用_只列出同時符合的訂單`；`clearFilters_三項已是預設且有狀態搜尋_不改變整體狀態` → `OrderListFeatureClearFiltersTests.clearFiltersTapped_三項已是預設_保留狀態與搜尋且不委派`；`searchTextChanged_輸入搜尋文字B_更新搜尋文字` → `OrderListFeatureFiltersTests.searchTextChanged_多組查詢_只列出符合的訂單`；`filterPendingDatePeriodSelected_選取日期_暫存日期且不改已套用篩選` → `OrderFilterFeatureTests.filterPendingDatePeriodSelected_選擇本月_保留已套用日期`；`filterPendingPaymentMethodSelected_選取付款方式_暫存付款方式且不改已套用篩選` → `OrderFilterFeatureTests.filterPendingPaymentMethodSelected_選擇信用卡_保留已套用付款方式`；`filterApplied_類別改為服飾_更新類別並關閉面板` → `OrderListFeatureFilterDelegatesTests.destination_套用多類別_只列出符合的訂單`；`filterApplied_沒有變更_關閉面板並保留篩選` → `OrderListFeatureFilterDelegatesTests.destination_多類別集合相同_關閉且保留類別`；`filterSheetTapped_開啟面板_複製篩選並清空搜尋` → `OrderListFeatureFilterSheetTests.filterSheetTapped_開啟篩選面板_複製已提交篩選值`；`filterCancelTapped_沒有變更_直接關閉面板` → `OrderFilterFeatureTests.filterCancelTapped_沒有未套用變更_委派取消`；`filterCancelTapped_尚有變更_呈現捨棄確認` → `OrderFilterFeatureTests.filterCancelTapped_仍有暫存變更_呈現捨棄確認`；`filterDiscardConfirmed_確認捨棄_還原暫存` → `OrderFilterFeatureTests.destination_確認捨棄_還原暫存並委派取消`。
    - 轉寫保留 3 個：`categoryPickerTapped_點選類別_顯示選擇器` 的 Given 有非空搜尋文字、既有測試沒有，主對話決定轉寫成 `OrderListFeatureCategoryPickerTests.categoryPickerTapped_清單殘留搜尋文字_選擇器搜尋文字為空` (因此改到比對清單內的 `OrderListFeatureCategoryPickerTests.swift`)；`clearFilters_單項或混合條件啟用_還原預設並保留狀態與搜尋` 的 8 組轉寫成 `OrderListFeatureClearFiltersTests.clearFiltersTapped_單項或混合條件啟用_還原預設並保留狀態與搜尋(filterCase:)`；`isActive_各種篩選值_依非預設值判斷` 搬到 `OrderFilterSelectionTests`。4 個被刪檔共 17 個 `@Test`，`@Test` 淨 −14。
    - 主對話在 iPhone 17 跑 1.2、2.2、3.2 合併的受影響 78 個類別 (全部 `OrderListFeature*`、`OrderCategoryPickerFeature*`、`OrderEditFeature*`、`OrdersFeature*` 類別，以及 `OrderFilterFeatureTests`、`OrderFilterSelectionTests`、`RootFeatureLookupRenameTests`、`RootFeatureNewOrderOptionsTests`、`SnapshotOrderEditSectionsTests`) 400 條，0 失敗；grep 沒有輸出，`OrderList/Operations/` 不存在。

- [x] 1.3 [after: 1.2] (同改 `OrderListFeature.swift`) 依 design「搬遷去處依呼叫方式決定」與「保留的命名空間與存取層級」，把清單查詢收回 `OrderListFeature.State`：
  - `OrdersQuery.filteredOrders` 成為 `State` 的 private 方法，篩選欄位改讀 `self`，只傳曆法脈絡；刪除 `OrdersQuery.swift`。
  - `OrdersListQuery` 的 `listSnapshot`、`filteredOrders`、`availableCategories`、`hasAvailableCategories`、`filterSummary`、`navigationTitle`、`loadState` 本體寫進 `State` 的同名成員；`dateSections` 改成 `State` 的非 private 方法 `dateSections(of:locale:)`，`OrdersCompactView` 傳入同一次快照的訂單。`filterSummary` 的輸出逐字不變 (design「03-format-styles 留下的兩個成員」)。
  - `OrdersListQuery` 只留 `mergedCategories`、`availablePaymentMethods`，型別說明改成描述這兩個成員。
  - 測試：`OrdersQueryTests` 改名 `OrderListFeatureFilterCriteriaTests`，private helper 改建 `OrderListFeature.State` 讀 `filteredOrders`；`OrdersQueryCategoriesTests` 依 design 的對照表拆開，`mergedCategories` 的測試改名 `OrdersListQueryTests.swift`；`OrderListFeatureDatesTests` 的 4 個改呼叫 `State.dateSections(of:locale:)`；`BLUITestSeedCategoryFilterTests` 的 2 處 `OrdersQuery.filteredOrders` 改以種子訂單建 `OrderListFeature.State` 讀 `filteredOrders`；`OrdersFilterOperationsFilteredOrdersTests` 改名 `OrderListFeatureFilteredOrdersTests`；`OrdersFilterOperationsTestSupport` 刪除，`makeOrder` 搬進 `Support/OrderListFeatureTestSupport.swift` (`OrderListFeatureFilterSheetTests` 跟著改呼叫)，`date(year:month:day:)` 成為 `OrderListFeatureFilteredOrdersTests` 的 `private func`。
  - 守門 `OrderListSnapshotSourceScanTests` 依 design「測試的改寫、刪除與命名」改讀 `OrderListFeature.swift`：兩條快照測試合併成一條，`dateSections` 那條改指新宣告。
  - 驗證：實作者內容審查；主對話建置並跑 `OrderListFeature` 開頭的全部測試類別、`OrdersListQueryTests`、`BLUITestSeedCategoryFilterTests`、`OrderListSnapshotSourceScanTests`、`OrdersFeature` 開頭的測試類別，0 失敗；變異：在 `State.listSnapshot()` 本體多呼叫一次 `filteredOrders`，守門轉紅並指出該處，還原後通過；`grep -rnE '\bOrdersQuery\b|OrdersFilterOperations' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出。清單畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t8 (claude-haiku-max-impl)，接續 t16 的 1.1、1.2。`OrdersQuery.filteredOrders` 成為 `State` 的 private 方法 `filteredOrders(context:)`，computed `filteredOrders` 在 `dateContext` 為 `nil` 時回傳空陣列，否則呼叫它。
    - 主對話代定：task 寫的 `navigationTitle` 在 `State` 的同名成員是既有的 `navigationTitleKey` (`OrdersCompactView`、`OrdersRegularListColumn` 引用)，本體寫進它、不改名；版面守門 `listSnapshot_兩種版面路徑_各取一次快照且重用工具列值(layoutCase:)` 的 `OrdersLayoutCase` 加 `ordersArgument` 欄位，compact 預期 `dateSections(of: snapshot.orders`、regular 維持 `orders: snapshot.orders` (不放寬成只比對 `snapshot.orders`)；守門失敗訊息附上命中行。
    - 測試：`OrdersQueryTests` 改名 `OrderListFeatureFilterCriteriaTests` (7 個方法名不變)；`OrdersQueryCategoriesTests` 拆成 2 個 `filteredOrders_*` 併入 `OrderListFeatureFilterCriteriaTests`、`hasAvailableCategories_*` 併入 `OrderListFeatureFilterLabelsTests`、`mergedCategories_*` 搬到 `OrdersListQueryTests`；`OrdersFilterOperationsFilteredOrdersTests` 改名 `OrderListFeatureFilteredOrdersTests`；`OrderListFeatureDatesTests` 的 4 個測試改呼叫 `dateSections(of:locale:)`。守門兩條快照測試合併成一條，`@Test` 淨 −1 (其餘數量不變)。
    - 第一次建置 `OrderListFeatureFilterLabelsTests.swift` 缺 `import ComposableArchitecture` (`SharedReader`)，主對話補上，並把未變動的 `var state` 改成 `let` 消除新警告。
    - 主對話在 iPhone 17 跑 1.3、4.3 合併的受影響 76 個類別 (全部 `OrderListFeature*`、`OrdersFeature*`、`OrderCategoryGroups*`、`OrderCategoryPickerFeature*` 類別，以及 `OrdersListQueryTests`、`BLUITestSeedCategoryFilterTests`、`OrderListSnapshotSourceScanTests`、`OrderFilterFeatureTests`、4 個 `ProjectionWriteBoundary*Tests`、`SnapshotOrderCategoryGridTests`、`SnapshotOrderFilterEmptyStatesTests`、`SnapshotOrdersBaselineTests`、`SnapshotOrdersTests` 只比對) 371 條，0 失敗。變異：把 `listSnapshot()` 的 `orders.map(\.id)` 改成 `filteredOrders.map(\.id)`，`listSnapshot_建立清單快照_僅呼叫一次篩選()` 轉紅並列出兩個命中行，還原後通過。grep 沒有輸出。

## 2. 訂單容器

- [x] 2.1 依 design「容器計畫成為 OrdersFeature.State 的方法」，把 `OrdersContainerPlan` 的 4 個成員寫進 `OrdersFeature.State` 本體的非 private 方法：
  - `requestOutcome(for:context:formID:)` (原 `fulfill`)、`writeOutcome(for:)` (原 `writeResult`)、`requiresFormID(_:)`、`requiresDateContext(_:)`，參數 `state:` 改讀 `self`；reducer 的呼叫處同步。`OrderSummaryPrompt`、`OrdersEditorOptions` 這一步仍照舊呼叫，由 2.2 收掉。
  - 刪除 `OrdersContainerPlan.swift`、`OrdersContainerPlan+Writes.swift`、`OrdersContainerPlan+Requests.swift`。
  - 測試依 design 的對照表改名或合併 (`OrdersFeatureRequestRequirementsTests`、`OrdersFeatureRequestOutcomeTests`、`OrdersFeatureRequestPresentationTests`、`OrdersFeatureWriteOutcomeTests`)，改呼叫 `State` 方法，情境與預期值不變；`OrdersContainerPlanTestSupport` 的成員併入 `Support/OrdersFeatureTestSupport.swift`，`editState(of:)` 成為 `OrdersFeatureRequestPresentationTests` 的 `private func`；`OrdersFeatureFormPrefillTests`、`OrdersFeatureDateRefreshTests`、`RootFeatureForegroundTests` 改引用 `OrdersFeatureTestSupport`。
  - 驗證：實作者內容審查；主對話建置並跑 `OrdersFeature` 開頭的全部測試類別、`RootFeatureForegroundTests`、`ProjectionWriteBoundaryOrdersTests`、`ProjectionWriteBoundaryGuardsTests`，0 失敗，25 個計畫測試都在新檔執行；`grep -rn 'OrdersContainerPlan' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 只剩 5.1 要改的 `ProjectionWriteBoundary*Tests` 合成樣本標籤。容器呈現的畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t16 (claude-sonnet-xhigh-impl)。4 個成員寫在 `OrdersFeature.State` 本體，順序 `requiresDateContext` → `requiresFormID` → `requestOutcome(for:context:formID:)` → `writeOutcome(for:)`。
    - 25 個計畫測試全數保留，方法名第一段 `fulfill`／`writeResult` 改成 `requestOutcome`／`writeOutcome`：`OrdersFeatureRequestRequirementsTests` 3、`OrdersFeatureRequestOutcomeTests` 8 (原 Requests 7 加 Categories 1)、`OrdersFeatureRequestPresentationTests` 7、`OrdersFeatureWriteOutcomeTests` 7；`@Test` 淨 0。`OrdersContainerPlanTestSupport` 的 `now`、`calendar`、`makeRuleState()`、`makeState(orders:)` 併入 `OrdersFeatureTestSupport`，`editState(of:)` 成為 `OrdersFeatureRequestPresentationTests` 的 `private func`。
    - 主對話在 iPhone 17 跑受影響類別 (與 1.1 同一批 65 個類別 360 條，含 `RootFeatureForegroundTests`、兩個 `ProjectionWriteBoundary*Tests`)，0 失敗。grep 只剩 `ProjectionWriteBoundaryGuardsTests.swift` 第 160、165 行與 `ProjectionWriteBoundaryOrdersTests.swift` 第 114 行的樣本標籤。

- [x] 2.2 [after: 2.1] (同改 `OrdersFeature.swift`，且摘要提示的呼叫端要先在 `State` 內) 依 design「容器計畫成為 OrdersFeature.State 的方法」，把編輯選項與 AI 摘要提示收進 `OrdersFeature.State`：
  - `OrdersEditorOptions.make` 本體寫進 `makeEditOptions(now:calendar:)`，`orderSources`、`reconciliationStatuses` 寫回引數，`names(master:used:)` 成為 private 方法。
  - `OrderSummaryPrompt.summaryPrompt` 與 `itemsDigest` 成為 `State` 的 private 方法；提示內容逐字不變。
  - 刪除 `OrdersEditorOptions.swift`、`OrderSummaryPrompt.swift`；`Root/Plans/` 只剩 `OrdersRequestOutcome.swift`、`OrdersWriteOutcome.swift`。
  - 測試：`OrderSummaryPromptTests` 改名 `OrdersFeatureSummaryPromptTests`，7 個測試經 `requestOutcome(for:)` 的 AI 摘要結果讀提示，固定資料改成訂單類別與選取類別一致並先設 `state.list.dateContext`，提示的預期字面值不變；`RootFeatureLookupRenameTests` 的 2 處改讀 `store.state.orders.makeEditOptions(now:calendar:)`。
  - 驗證：實作者內容審查；主對話建置並跑 `OrdersFeature` 開頭的全部測試類別、`RootFeatureLookupRenameTests`、`RootFeatureNewOrderOptionsTests`，0 失敗；`grep -rnE 'OrdersEditorOptions|OrderSummaryPrompt' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出。AI 摘要畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t16 (claude-sonnet-xhigh-impl)。`makeEditOptions` 本體寫進 `State`，`names(master:used:)`、`summaryPrompt`、`itemsDigest` 成為 `State` 的 private 方法；`Root/Plans/` 只剩 `OrdersRequestOutcome.swift`、`OrdersWriteOutcome.swift`。
    - 7 個摘要測試改名為 `OrdersFeatureSummaryPromptTests`，經 `requestOutcome(for:)` 讀提示，`@Test` 淨 0。與 design 的差異：逐案比對後訂單類別與選取類別本來就一致 (選取類別非空的兩個測試中，一個沒有訂單、一個訂單與選取都是 `["書籍"]`)，固定資料只補 `state.list.dateContext`，不必改類別。
    - `RootFeatureLookupRenameTests` 的 2 處改讀 `store.state.orders.makeEditOptions(now:calendar:)`；`OrdersFeatureTestSupport` 不必改。
    - 主對話在 iPhone 17 跑受影響類別 (與 1.2 同一批 78 個類別 400 條)，0 失敗；grep 沒有輸出。

## 3. 訂單編輯

- [x] 3.1 依 design「搬遷去處依呼叫方式決定」，把 `OrderEditDraftOperations` 收回 `OrderEditFeature`：
  - `prepareDraft`、`photos` 寫回 `State.init`；`isNumericFieldFocused`、`hasRequiredFields`、`selectedPaymentMethod` 寫回既有 computed；`applyPhotos`、`applyPickers` 攤平進 `core`，原本的 private `apply` (~33 行) 成為 Feature 的 Private Method；`applyAddition` 本體寫進既有的非 private `State.applyAddedOption(_:)`。
  - `categoriesDisplayText` 刪除，`OrderEditBasicSection` 就地寫 `store.draft.categories.formatted(.ideographicCommaList(omitsBlank: false))`。
  - 刪除 `OrderEditDraftOperations.swift` 與 `OrderEditDraftOperationsTests.swift` (頓號串接的一項、多項、空清單已由 `IdeographicCommaListFormatStyleTests` 涵蓋)。
  - 驗證：實作者內容審查；主對話建置並跑 `OrderEditFeature` 開頭的全部測試類別、`OrdersPresentationFeatureTests`、`SnapshotOrderEditSectionsTests` (只比對、不重錄)，0 失敗；`grep -rn 'OrderEditDraftOperations' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出。表單畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t8 (claude-haiku-max-impl)。`prepareDraft`、`photos` 寫回 `State.init`；`selectedPaymentMethod` 寫回唯一呼叫端 `selectedPaymentMethodFlags`；原 private `apply` 成為 Feature 的 Private Method `apply(_:state:)` (與既有 `apply(_: Action.View, state:)` 以參數型別多載，5.2 審查確認命名)。
    - 刪除 `categoriesDisplayText_類別數量不同_依序以頓號串接或為空` (1 個 `@Test`、3 組參數)：一項、多項、空清單由 `IdeographicCommaListFormatStyleTests.ideographicCommaList_不略過空白_原樣以頓號串接` 涵蓋。
    - 攤平出的 `case .photos(.binding), .photos(.view), …`、`case .pickers(.binding), .pickers(.view)` 與 `apps/ios/CLAUDE.md`「父層不以 .send 或 reducer case 送出、攔截子層的 `.view(...)` action」衝突，主對話決定在 3.2 改成整組的 `case .photos:`、`case .pickers:`。
    - 主對話在 iPhone 17 跑受影響類別 (與 1.1 同一批，含全部 `OrderEditFeature*Tests`、`OrdersPresentationFeatureTests`、`SnapshotOrderEditSectionsTests` 只比對)，0 失敗；grep 沒有輸出。

- [x] 3.2 [after: 3.1] (同改 `OrderEditFeature.swift`) 依 design「費率百分比搬進 OrderEditFeature.State」，把費率百分比換算收進 `OrderEditFeature.State`：
  - 新增 `cardFeeRatePercentage`、`platformFeeRatePercentage`、`paymentFeeRatePercentage` 三個可讀寫的 computed property，捨入到兩位小數 (`.plain`) 與同值不寫回寫成三者共用的 private 方法。
  - `OrderEditFeesSection` 改傳三個百分比綁定，`OrderEditPercentField` 的 `value` 改為直接接收百分比；刪除 `OrderPercentConversion.swift`。
  - 測試：`OrderPercentConversionTests` 改寫成 `OrderEditFeatureFeeRatePercentTests`，範例百分比的捨入、換算回百分比與負數中點的預期值不變；「讀取後寫回目前顯示值」改經 `TestStore` 送出相同顯示值的 binding，驗證狀態不變、`isDirty` 為 false，紀錄註明寫入次數改由值不變涵蓋。
  - 驗證：實作者內容審查；主對話建置並跑 `OrderEditFeatureFeeRatePercentTests`、`OrderEditFeature` 開頭的全部測試類別，0 失敗；變異：拿掉捨入，範例百分比的測試轉紅，還原後通過；`grep -rn 'OrderPercentConversion' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出。費率輸入的畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t8 (claude-haiku-max-impl)。共用的 private 方法是 `writeFeeRate(_:percentage:)`；`OrderEdit/Operations/` 已刪除。
    - 主對話代定：測試方法名第一段用三個屬性的族名 `feeRatePercentage`；`rate`／`percentage` 兩組範例只跑刷卡欄 (既有的寫入範例已以欄位 × 範例參數化，涵蓋三個屬性)，案例數不變；3.1 攤平出的 `.photos(.view)`、`.pickers(.view)` 改成接在 delegate case 之後的 `case .photos:`、`case .pickers:` (`apps/ios/CLAUDE.md` 禁止父層以 reducer case 攔截子層 `.view`，`OrdersFeature` 的 `case .list:` 是同樣寫法)。
    - `OrderPercentConversionTests` 改寫成 `OrderEditFeatureFeeRatePercentTests`，5 個 `@Test` 一對一改名，`@Test` 淨 0。「讀取後寫回目前顯示值」的寫入次數在 `State` 屬性上觀察不到，改由 `TestStore` 送出相同顯示值後狀態不變、`isDirty` 為 false 涵蓋；初始狀態改用既有訂單建立 (只在建立後改草稿會讓 `isDirty` 為真)。
    - 主對話在 iPhone 17 跑受影響類別 (與 1.2 同一批 78 個類別 400 條，含 `SnapshotOrderEditSectionsTests` 只比對)，0 失敗。變異：把 `NSDecimalRound` 換成直接賦值，`OrderEditFeatureFeeRatePercentTests` 5 個中 3 個轉紅 (含 `feeRatePercentage_負百分比中點_捨入方向遠離零()` 的 `-0.04565` 對 `-0.0457`)，還原後 5 個通過。grep 沒有輸出。

## 4. 其他命名空間

- [x] 4.1 依 design「搬遷去處依呼叫方式決定」，把選項選擇器、合併候選與詳情導覽的命名空間收回各自的 Feature：
  - `OrderEditPickerOperations.apply` 的 17 個 view case 攤平進 `OrderEditPickersFeature.core`，`add(name:kind:flags:)` 成為 Feature 的 Private Method；`OrderEditOptionNormalizer.normalized` 成為 `OrderEditPickersFeature.State` 的 `private static func`。
  - `OrderMergeCandidates.eligible` 與它的 private helper 寫回 `OrderMergeFeature.State` 的 init；`OrderMergeFeatureTests` 型別說明中的「`OrderMergeCandidates` 與」刪除，`eligible` 那條改經 `State(primary:orders:dateContext:).candidates` 驗證。
  - `OrdersDetailSelection` 的兩個成員本體寫進 `OrdersDetailNavigationFeature.State` 的 `showDetail(orderID:)` 與 private `popUnavailable`，參數改讀 `self`。
  - 刪除 `OrderEditPickerOperations.swift`、`OrderEditOptionNormalizer.swift`、`OrderMergeCandidates.swift`、`OrdersDetailSelection.swift`。
  - 驗證：實作者內容審查；主對話建置並跑 `OrderEditPickersFeatureTests`、`OrderEditFeature` 開頭的全部測試類別、`OrderMergeFeature` 開頭的測試類別、`OrdersDetailNavigationFeatureTests`、`OrdersFeature` 開頭的測試類別，0 失敗；`grep -rnE 'OrderEditPickerOperations|OrderEditOptionNormalizer|OrderMergeCandidates|OrdersDetailSelection' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出。選擇器、合併與詳情的畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t8 (claude-haiku-max-impl)。實際的 view case 是 18 個 (task 寫 17)，全數攤平；`OrderEditPickersFeature.core` 未拆段，建置沒有逾時。`popUnavailable` 改成不帶參數的 private 方法，兩個呼叫端同步。
    - 沒有刪除測試；`eligible_各種資格組合_只回傳符合資格訂單` 改名 `candidates_各種資格組合_只回傳符合資格訂單`，經 `State(primary:orders:dateContext:).candidates` 驗證，預期值 `["O2", "O7"]` 不變。
    - 主對話在 iPhone 17 跑受影響類別 (與 1.1 同一批，含 `OrderEditPickersFeatureTests`、`OrderMergeFeature*Tests`、`OrdersDetailNavigationFeatureTests`)，0 失敗；grep 沒有輸出。

- [x] 4.2 依 design「成本組成型別巢進 OrderDetailFeature.State」，解散 `OrderCostBreakdown`：
  - `components` 本體寫進 `OrderDetailFeature.State.costComponents`；`donutSlices` 寫回 `OrderDetailCostView.donutSegments` 的 `map`，刪除 `DonutSlice`；`Component`、`Tone` 改成 `OrderDetailFeature.State.CostComponent` (`Tone` 巢在其中)，`OrderDetailContentView`、`OrderDetailCostView` 改用新型別名；刪除 `OrderCostBreakdown.swift`。
  - 測試：`OrderCostBreakdownTests` 改寫成 `OrderDetailFeatureCostTests`，`components_*` 經 `State.costComponents` 驗證、預期金額與色調不變；`donutSlices_*` 的 2 個刪除；`components_貨到付款_含三種運費與七種色調` 與 `OrderDetailFeatureTests.costComponents_貨到付款_提供七項金額與色調` 逐行比對，是子集就刪除。
  - 驗證：實作者內容審查；主對話建置並跑 `OrderDetailFeature` 開頭的測試類別、`SnapshotOrderDetailTests` (只比對、不重錄)，0 失敗；`grep -rn 'OrderCostBreakdown' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出。成本圖表的朗讀值驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t8 (claude-haiku-max-impl)；第一次建置 `OrderDetailFeatureCostTests.swift` 缺 `import ComposableArchitecture` (`SharedReader`)，主對話補上。
    - 刪除 3 個：`components_貨到付款_含三種運費與七種色調` (逐條比對後是 `OrderDetailFeatureTests.costComponents_貨到付款_提供七項金額與色調` 的子集；多出的 `id` 斷言等同 `title.key`)、`donutSlices_多項成本_依序產生各區段的字面值`、`donutSlices_沒有成本項目_回傳空陣列` (隨成員寫回 View 刪除，由 `SnapshotOrderDetailTests` 與 5.4 朗讀值實測承接)。其餘 4 個改名為 `costComponents_*`、`costComponentTitle_*`，預期值不變；`@Test` 淨 −3 (刪除的都不是參數化)。
    - 主對話在 iPhone 17 跑受影響類別 (與 1.1 同一批，含 `OrderDetailFeature*Tests`、`SnapshotOrderDetailTests` 只比對)，0 失敗、基準圖未變；grep 沒有輸出。

- [x] 4.3 [after: 1.3] (都改 `BLUITestSeedCategoryFilterTests.swift`) 依 design「類別篩選列拆成兩個頂層 View」與「保留的命名空間與存取層級」，調整類別相關的型別：
  - `OrderCategoryFilterRows` 的 `SearchRow`、`AllAndEmptyRows` 拆成 `Components/OrderCategorySearchRow.swift`、`Components/OrderCategoryAllAndEmptyRows.swift`，Preview 隨 View 搬到各自的檔，`OrderCategoryPickerSheet`、`OrderFilterCategorySection` 改用新型別；列的內容、`.id`、accessibility identifier 不變；刪除 `OrderCategoryFilterRows.swift`。
  - `OrderCategoryGroups.groups(categories:orders:campaigns:context:)` 改成 private；直接呼叫它的 13 處測試改經外層多載，以 `catalog: LookupCatalog(categories:)` 傳入主檔類別，逐案確認訂單類別都在主檔清單內，預期值不變。
  - 驗證：實作者內容審查；主對話建置並跑 `OrderCategoryGroups` 開頭的測試類別、`OrderCategoryPickerFeature` 開頭的測試類別、`OrderFilterFeatureTests`、`BLUITestSeedCategoryFilterTests`、`SnapshotOrderCategoryGridTests` (只比對、不重錄)，以及 `OrdersFeaturePerformanceTests` (屬 `BuyLedger.xctestplan` 略過的效能類別，以 `-only-testing` 單獨跑一次確認能編譯執行)，0 失敗；`grep -rn 'OrderCategoryFilterRows' --include='*.swift' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 沒有輸出。類別選擇器與篩選面板的畫面驗收在 5.4。
  - 紀錄 (2026-11-26)：
    - 實作 t16 (claude-sonnet-xhigh-impl)；`BLUITestSeedCategoryFilterTests.swift` 在 t8 改完 1.3 的兩處後才改 `groups(of:)`。
    - 兩個新 View 依 kit 把 `body` 內容抽成 Private Views，呼叫端 `OrderCategoryPickerSheet`、`OrderFilterCategorySection` 的 closure 改成 trailing closure (改到的檔整檔對齊，主對話同意)；列的內容、`.id`、accessibility identifier 不變。
    - 13 處測試改經外層多載：9 處訂單類別本來就在主檔清單內，只換呼叫；`OrderCategoryGroupsTests` 的 `groups_可用類別為空_回傳空陣列`、`groups_僅單一進行中類別_僅回傳開團中組`、`groups_所有類別皆為開團中_不回傳已收單組`、`groups_所有類別皆為已收單_不回傳開團中組` 4 處因外層會併入其他訂單的類別，改成只傳類別在可用清單內的訂單，預期值與數量不變。`@Test` 淨 0。
    - 主對話在 iPhone 17 跑受影響類別 (與 1.3 同一批 76 個類別 371 條)，0 失敗、基準圖未變。另把兩個效能類別暫時移出 `BuyLedger.xctestplan` 的 `skippedTests`，以 `-only-testing` 跑 `OrdersFeaturePerformanceTests`、`OrdersFeatureFilterSheetPerformanceTests` 共 8 條，0 失敗 (萬筆類別分組 632 ms)，跑完還原 test plan。grep 沒有輸出。

## 5. 收尾與驗收

- [x] 5.1 [after: 1.3, 2.2, 3.2, 4.1, 4.2, 4.3] (文件描述最終的名稱與位置) 主對話同步文件與守門樣本，讓文件不再引用已刪除的型別與資料夾：
  - `apps/ios/CLAUDE.md`：「重複的計算或讀寫分派收進同域輔助型別」依 kit 改寫 (範例 `OrdersFilterOperations` 換成仍存在的共用命名空間；依 design「推翻「抽輔助型別而非子 reducer」」保留輔助型別不宣告 `@Dependency`、相依由 reducer 解析後傳入等仍成立的要求)；「輔助型別讀值快照並回傳計畫」的描述改成容器 `State` 的方法；子資料夾範例拿掉 `Operations/`；過渡例外刪除 `OrdersContainerPlan+Writes`／`+Requests` 與「只有一個呼叫型別的既有輔助 enum」整條，另外 4 個跨檔 extension 檔保留並註明另開 change。
  - `apps/ios/README.md` 的專案結構：`Root/Plans/` 改成兩個結果型別的描述，移除 `OrderList/Operations/`、`OrderEdit/Operations/`。
  - `.claude/rules/ios-data-layer.md` 的 `OrderEditDraftOperations`、`OrdersEditorOptions` 引用改成 `OrderEditFeature.State.applyAddedOption`、`OrdersFeature.State.makeEditOptions`；`.claude/rules/ios-unit-tests.md` 以 `OrderEditDraftOperationsTests` 為例的那條改用仍存在的例子；`.claude/rules/ios-navigation.md` 的 `OrderCategoryFilterRows.SearchRow` 改成 `OrderCategorySearchRow`。
  - `ProjectionWriteBoundaryGuardsTests`、`ProjectionWriteBoundaryOrdersTests` 合成樣本中已刪檔的路徑標籤換成 `Presentation/OrderList/OrderListFeature.swift` 等仍存在的非擁有者檔。
  - 以 `wc -l` 量 `OrderListFeature.swift`、`OrdersFeature.swift`、`OrderEditFeature.swift` 的行數，記在本 task 下方。
  - 驗證：design「Implementation Contract」的兩條 grep 都沒有輸出；主對話跑 `ProjectionWriteBoundaryGuardsTests`、`ProjectionWriteBoundaryOrdersTests`，0 失敗；依 root `CLAUDE.md`「文件同步鐵則」對照 `git status --short` 逐列寫出「有影響，已同步」或「確認無文件影響」。
  - 紀錄 (2026-11-26，主對話)：
    - `apps/ios/CLAUDE.md`：輔助型別規則改寫成 kit「命名空間以成員為單位判斷」，共用命名空間的例子換成 `OrderCategoryGroups`、`OrderStatusRules`，保留輔助型別不宣告 `@Dependency`、由 reducer 解析後傳入；「輔助型別讀值快照並回傳計畫」改成主檔內容器 `State` 的方法 (`requestOutcome(for:context:formID:)`、`writeOutcome(for:)`)；子資料夾範例拿掉 `Operations/`；過渡例外刪除 `OrdersContainerPlan+Writes`／`+Requests` 與「只有一個呼叫型別的既有輔助 enum」，另外 4 個跨檔 extension 檔註明另開 change。
    - `apps/ios/README.md`：`Root/Plans/` 改成兩個結果型別的描述，移除 `OrderList/Operations/`、`OrderEdit/Operations/`。
    - `.claude/rules/`：`ios-data-layer.md` 改指 `OrderEditFeature.State.applyAddedOption`、`OrdersFeature.State.makeEditOptions`；`ios-unit-tests.md` 的例子改成 `OrderEditFeatureDatesTests`、`IdeographicCommaListFormatStyleTests`；`ios-navigation.md` 改指 `OrderCategorySearchRow`。
    - 守門樣本：`ProjectionWriteBoundaryGuardsTests` 的 `OrdersBatchOperations.swift` 標籤換成 `Presentation/OrderList/OrderListFeature.swift`、`OrdersContainerPlan+Requests.swift` 換成 `Presentation/Root/Plans/OrdersRequestOutcome.swift`；`ProjectionWriteBoundaryOrdersTests` 的 `OrdersContainerPlan.swift` 換成 `Presentation/Root/Plans/OrdersWriteOutcome.swift` (都是仍存在的非擁有者檔)。4 個 `ProjectionWriteBoundary*Tests` 在 1.3 那一批 (76 個類別 371 條) 執行，0 失敗。
    - 行數 (`wc -l`)：`OrderListFeature.swift` 723、`OrdersFeature.swift` 705、`OrderEditFeature.swift` 751 (design 推估 650、640、700)；5.2 修正拆開引數與歸檔前補回照片事件的窮舉後，`OrderEditFeature.swift` 為 764。
    - Implementation Contract 的兩條 grep 都沒有輸出；`OrderList/Operations/`、`OrderEdit/Operations/` 不存在。
    - 文件同步鐵則逐列對照 `git status --short`：
      - 新的硬規則或 gotcha：確認無文件影響 (沒有新的限制；過程中的缺 import 由編譯器直接指出)。
      - 技術棧、外部服務、環境設定：確認無文件影響。
      - 目錄結構、feature 模組、build／test 指令：有影響，已同步 `apps/ios/README.md` 的專案結構；跨平台佈局沒變，root `README.md` 確認無文件影響。`Presentation/Components/` 的描述「跨畫面共用的列、選單與類別篩選元件」仍涵蓋新增的兩個 View。
      - 讓既有描述失效的行為改變：有影響，已同步 `apps/ios/CLAUDE.md` 與上列三個規則檔；`openspec/specs` 只在 `@trace` 區塊引用舊名稱，依 root `CLAUDE.md` 不手改。

- [x] 5.2 [after: 5.1] (審查涵蓋全部改動與文件) 審查：
  - t17 審正式程式碼與文件、t1p 審測試，兩位都沒有參與實作，逐檔逐條做 style 閘門並回報清單；主對話同時審查架構、正確性、測試與風格，合併取捨。
  - 審查要逐成員核對：保留的 5 個命名空間的非 private 成員都有兩個以上正式呼叫型別或屬 kit「不適用」；每個被刪的測試都有對應的既有測試涵蓋全部斷言。
  - 驗證：審查回報的必修項目全數修正或經使用者裁決，紀錄寫在本 task 下方 (寫明決策來源)。
  - 紀錄 (2026-11-26)：
    - 審查者：t17 審正式程式碼與文件 (必修 6、建議 4)，t1p 審測試 (必修 12、建議 8)，兩位都沒有參與實作 (實作是 t16、t8)；主對話同時審查並合併取捨。
    - 行為 (t17)：與 HEAD `35c76c00` 逐項比對相同 (畫面文字、key、accessibility identifier、篩選與批次結果、AI 摘要提示、成本組成)；Non-Goals 沒被動到；Implementation Contract 的 grep 無輸出；20 個刪除檔沒有殘留引用。
    - 逐成員核對 (t17)：`OrderStatusRules.selectableStatuses(for:)` 2 個呼叫型別、`canMerge(status:)` 3 個；`OrderCategoryGroups.groups` 外層 2 個 (內層已改 `private`)，`initialExpansion`、`displayGroups`、`isSearching`、`toggled` 各 2 個；`OrdersListQuery.mergedCategories` 3 個、`availablePaymentMethods` 2 個；`OrderFilterConfirmations.discardChanges(discard:)` 2 個；`OrderFilterPreviewFixtures` 屬 kit「App 與測試 target 共用的資料」，不適用。
    - 被刪測試核對 (t1p)：1.1 的 7 個、1.2 的 14 個由既有測試以超集涵蓋；3.1 的 1 個由 `IdeographicCommaListFormatStyleTests` 涵蓋；4.2 貨到付款那條缺 `id` 斷言，已補 (下列 T1)；成本圓餅朗讀值的兩條沒有自動化測試，由 5.4 的 `ui-automation` 實測承接 (design 已知取捨)。
    - 主對話採納並已修正 (P 為正式程式碼，T 為測試)：
      - t8 修：P1 `OrderEditFeature.writeFeeRate` 的 `NSDecimalRound` 4 個引數改回每個一行；P2 `OrderEditPickersFeature.add(name:kind:flags:)` 宣告併成一行；P3 `OrderEditFeature.addItem` 的 `LedgerOrderItem` 4 個引數每個一行；P4 `OrderDetailFeature.State.validNames` 改 instance `private func`；P5 `costComponents` 的 `.filter` 續行多縮 4 格；P6 `OrderEditFeature` 的 `apply(_ selection:state:)` 改名 `applyPickerSelection(_:state:)`，與 `apply(_: Action.View, state:)` 區分；T1 `OrderDetailFeatureTests` 補 `components.map(\.id)` 的字面值斷言；T4 `OrderEditFeatureFeeRatePercentTests` 方法段改 `cardFeeRatePercentage_` 與 `binding_`，同值寫回那條的預期段改「草稿不變且未修改」，註解的 `State` 加反引號。T4 推翻 3.2 紀錄裡主對話「測試方法名第一段用族名 `feeRatePercentage`」的代定 (kit 要求方法段照抄程式碼名稱)。
      - t16 修：P7 `OrdersToolbarContent` 屬性依名稱字母排序 (`OrdersCompactView`、`OrdersRegularListContent` 與 Preview 的引數同步)、Private Views 呼叫者在前；T2 `OrderListSnapshotSourceScanTests` 斷言改回出現次數，命中行只用在失敗訊息；T3 `OrdersFeaturePerformanceTests` 類別分組門檻依實測取約 6 倍 (小規模 350 毫秒、大規模 3,600 毫秒)；T5 6 處未達斷行條件的斷行併成一行；T6 刪連續空行；T7 兩個測試檔的 Private Method 呼叫者在前；T8 `BLUITestSeedCategoryFilterTests` 建立與設定 `State` 移到 Given；T9 `OrdersFeatureRequestOutcomeTests` 三個 `private static func` 改 `private func`；T10 `OrdersFeatureFormPrefillTests` 的 `LedgerOrderItem` 4 個引數斷行；T11 同檔方法段 `mergeCandidatesCompleted_` 改 `presentation_`；T12 8 處呼叫引數的尾隨逗號拿掉；T13 `OrderCategoryGroupsTests` 4 處註解改成「`groups` 會併入訂單上的類別」。
      - 主對話修：`.claude/rules/ios-unit-tests.md` 的例子只留 `OrderEditFeatureDatesTests` (`IdeographicCommaListFormatStyleTests` 守的是樣式，不是畫面顯示值，改寫 5.1 的例子)；`OrderEditFeatureFeeRatePercentTests` 第 183 行註解的 `State` 加反引號 (t8 回報的同類問題，不在派工行號內)。
    - 使用者裁決：t17 指出 `Domain/OrderCategoryGroups.swift` 呼叫 `Presentation/OrderList/Queries/OrdersListQuery.mergedCategories`，Domain 依賴 Presentation (既有)。使用者 2026-11-26 選擇把 `OrdersListQuery.swift` 整檔移到 `Features/Orders/Domain/`，內容不變；design 與 proposal 已記錄。
    - 主對話代定不改：
      - `OrderFilterFeature.filterCancelTapped` 改 `guard`：1.2 明定依 kit 的 guard／else 規範改寫成 `if`／`else`，維持。
      - closure 屬性的文件註解改用動詞開頭：kit 沒有明定，全專案寫法一致，本 change 不改。
      - `OrderFilterCategorySection` 的 body 抽 Private Views：未達 kit 的拆分條件，不改。
      - 主對話筆記的 `CostComponent` 成員順序：kit 巢狀型別的順序是 stored、init、nested type、computed，現行合規，撤回。
      - 拆出新檔的檔頭日期：通則規定改名或拆出的檔沿用原檔建立日期，維持。
      - `OrdersListQuery.availablePaymentMethods` 沒有測試：既有缺口；`OrderCategoryGroups*Tests` 併檔不在本 change 範圍。
    - 修正的複核：主對話逐列看過 t8、t16 改後的程式碼，未再開審查輪 (主對話代定)；`git status --short` 與派工前比對，新增的改動只有派工列出的檔與 `OrdersListQuery` 的搬移。
    - 驗證：iPhone 17 跑 `OrdersFeaturePerformanceTests`、`OrdersFeatureFilterSheetPerformanceTests` (暫時從 `BuyLedger.xctestplan` 的 `skippedTests` 拿掉，跑完還原)、`OrderListSnapshotSourceScanTests`、`OrderEditFeatureFeeRatePercentTests`、`OrderDetailFeatureTests`，26 條 0 失敗；類別分組實測小規模 63 毫秒、大規模 634 毫秒。其餘修正檔由 5.3 的完整測試涵蓋。
    - 歸檔前 `/spectra-verify` (Critical 0、Warning 0、建議 2) 與 `/spectra-review` (建議 1) 的建議，使用者 2026-11-26 決定三項都採用，主對話修正：
      - review：`OrderEditFeature.core` 的照片子層事件改成 `case .photos(.delegate(let delegate))` 內 `switch delegate` 窮舉，再接 `case .photos: return .none`。HEAD 的 `OrderEditDraftOperations.applyPhotos` 原本窮舉，照片子層新增 delegate 時編譯器會提醒，搬回後只比對 `photoViewerRequested` 會讓新事件被靜默收掉。
      - verify：5.1 的行數紀錄補上修正後的 `OrderEditFeature.swift` 行數；proposal 的 Modified 補 `OrdersRegularListContent.swift` (5.2 P7) 與 `OrderEditPercentField.swift` (3.2)。
      - 驗證：iPhone 17 跑 `OrderEditFeaturePhotosTests`、`OrderEditPhotosFeatureTests`、`TestSuiteIntegrityTests`、`ActionGroupingScanTests`，26 條 0 失敗。

- [x] 5.3 [after: 5.2] (審查修正完才跑完整測試) 主對話在 iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 先設淺色外觀，跑完整 `BuyLedgerTests` (含守門與 snapshot)；驗證：0 失敗、snapshot 未重錄，通過數與基準 (03 完成時 2397 通過、1 略過) 的差異等於各 task 紀錄的刪除數加減新增數，數字寫在本 task 下方。
  - 紀錄 (2026-11-26，主對話)：
    - 完整 `BuyLedgerTests` (iPhone 17，iOS 26.5，淺色)：2372 通過、0 失敗、1 略過 (`printShapes_遷移計畫的每個版本_印出形狀字面值`，既有略過)；執行前後 `git status --short` 相同，snapshot 未重錄。
    - 基準更正：03 的 2397 是 4.4 那次的數字，03 歸檔前最後一次修正後的完整測試是 2398 通過、1 略過 (03 tasks.md 最後一條紀錄)，本 task 以 2398 為基準。
    - 差異：各 task 刪除的 `@Test` 函式 1.1 減 7、1.2 減 14、1.3 減 1、3.1 減 1、4.2 減 3，其餘 task 與 5.2 的修正增減 0，共減 26；2398 減 26 等於 2372，與實測相同。原始碼計數交叉核對：`BuyLedgerTests` 的 `@Test` 由 HEAD 的 2402 個變成 2376 個，同樣減 26。

- [x] 5.4 [after: 5.3] (完整單元測試通過後才跑 UI 測試，同一時間只跑一組) 主對話執行 UI 驗收：
  - 範圍：只跑走到本 change 改動路徑 (攤平的 reducer、搬進 `State` 的成員、改了綁定或型別的 View) 的類別與方法，不跑完整 UI 主回歸。使用者 2026-11-26 要求只保留真正需要跑的；逐類別的取捨由主對話依各測試的斷言判斷，只驗版面、旋轉、大量資料捲動、游標位置或其他分頁的不跑。
    - 整個類別 (19 個)：
      - 清單與篩選：`OrdersUITests`、`OrdersPaymentMethodMenuUITests`、`OrderFilterSheetUITests`、`OrderCategoryPickerUITests`、`OrdersRegularClearFiltersUITests`、`OrdersRegularColumnScopeUITests`、`OrdersNavigationUITests`、`OrdersLoadFailureUITests`。
      - 表單與選擇器：`OrderEditCreateUITests`、`OrderEditAddOptionUITests`、`OrderEditDirtyUITests`、`OrderEditKeyboardDismissUITests`、`OrderEditRenamedCategoryUITests`、`PhotoViewerUITests`。
      - 詳情的請求：`OrderDetailMoreMenuUITests`、`MergeFlowUITests`、`AISummaryUITests`。
      - 冒煙 (`apps/ios/CLAUDE.md` 規定)：`RootNavigationLaunchUITests`、`RootNavigationOrientationUITests`。
    - 單一方法 (12 個，以 `-only-testing:BuyLedgerUITests/<類別>/<方法>` 指定)：
      - `OrdersRegularColumnWidthUITests/testStatusFilterSelected_狀態膠囊可點_保留符合條件的path` (篩選後清掉不可見的詳情)。
      - `OrdersAdaptiveLayoutUITests/testSearchTextChanged_並排已選取後搜尋命中與排除_命中保留選取且排除後清空` (選取同步)。
      - `OrdersSelectionUITests/testOrderSelectionToggled_收合版多選選取兩筆_筆數只在導覽列標題出現一次` (多選標題搬進 `State`)。
      - `BLUITestConfigurationUITests/testLaunch_指定固定參考時間_種子訂單依今天與昨天分區段` (日期分組搬進 `State`)。
      - `OrdersSearchInputFocusUITests/testTapLeftToFocus_類別搜尋既有保養輸入品_接續在尾端` (類別搜尋列拆成頂層 View 後焦點不變)、`OrdersSearchInputFocusUITests/testTapLeftToFocus_訂單搜尋深連結取代既有文字_接續在新文字尾端` (`applyFilterNavigation`)。
      - `RootNavigationCustomerOrdersUITests/testCustomerTapped_有客戶排行資料_切到訂單清單` (由 Root 帶搜尋文字進訂單清單)。
      - `OrderEditInputFocusUITests` 的 4 個刷卡費率方法 (費率改綁定 `State` 的百分比屬性)：`testDismissNumericKeyboard_刷卡費率輸入小數_依格式捨入`、`testTapLeftToFocus_刷卡費率再次點左側_保留已輸入文字`、`testFocusFromLeft_刷卡費率零值輸入_即時取代`、`testFocusFromLeft_刷卡費率未輸入即失焦_還原原值`。
      - `OptionPickerCurrencyUITests/testOptionLabel_訂單編輯正體中文_顯示名稱` (表單選項正規化搬進 `State`)。
    - 不跑 (斷言與本 change 改動無關，或改動已由上列涵蓋)：`OrderEditDateRowUITests`、`OrderEditRotationUITests`、`OrderEditDraftRotationUITests`、`OrderCategoryPickerLargeUITests`、`OrderFilterSheetLargeUITests`、`OrdersRegularAccessibilitySizeUITests`、`OrdersRegularSearchBarUITests`、`RootNavigationRegularColumnsUITests`、`OrderDetailUITests`、`OrdersOrientationUITests`、`MergeFlowInputFocusUITests`、`OptionPickerInputFocusUITests`、`RootNavigationContinuityUITests`、`RootNavigationLoadFailureUITests`、`CustomersLoadStateUITests`，以及上列單一方法所屬類別的其餘方法。
    - 實作過程若改到上列以外的 View、accessibility identifier 或 Page Object，把直接驗它的 UI 類別補進範圍並在本 task 下方註明。
  - iPhone 17 與 iPad Air 11-inch (M4) (iPadOS 27.2，`87D1F7D3-6EF8-4872-A56B-55EBC3D39160`) 各跑一次；跑前兩台都先單獨跑 `OrderEditKeyboardDismissUITests` 確認不在硬體鍵盤狀態。
  - 以 `ui-automation` 在 iPhone 17 實測：訂單清單切換篩選與搜尋後列表與篩選摘要正確；多選後批次改狀態只改勾選且狀態不同的訂單；訂單編輯的費率輸入 `1.555` 後顯示 `1.56`；訂單詳情的成本圓餅朗讀值為台幣金額；類別選擇器搜尋時輸入框不失焦。
  - 驗證：兩台各自 0 失敗 (依版面略過的照實記錄)，`ui-automation` 觀察寫在本 task 下方。
  - 紀錄 (2026-11-26，主對話)：
    - 範圍：照上列 19 個類別與 12 個單一方法執行，沒有增減 (實作與 5.2 修正沒有改到範圍外的 View、accessibility identifier 或 Page Object)；以 `BuyLedgerUITests` scheme 加類別或方法層級的 `-only-testing` 執行。
    - iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`，淺色)：鍵盤前提 `OrderEditKeyboardDismissUITests` 2 通過；主要範圍 82 個測試，58 通過、0 失敗、24 略過。略過的都是依版面宣告只適用 regular 版面的測試 (`OrderCategoryPickerUITests` 5、`OrdersRegularColumnScopeUITests` 9、`OrdersRegularClearFiltersUITests` 2、`OrdersPaymentMethodMenuUITests` 2、`OrdersNavigationUITests` 3、`RootNavigationLaunchUITests` 1、`OrdersRegularColumnWidthUITests` 與 `OrdersAdaptiveLayoutUITests` 的指定方法各 1)。
    - iPad Air 11-inch (M4) (iPadOS 27.2，`87D1F7D3-6EF8-4872-A56B-55EBC3D39160`，淺色)：鍵盤前提 2 通過；主要範圍 82 個測試，64 通過、0 失敗、18 略過。略過的是只適用 compact 版面的測試 (`OrderFilterSheetUITests` 11、`OrdersUITests` 三條窄版關閉搜尋、`OrdersNavigationUITests` 與 `OrdersSelectionUITests` 的收合版各 1、`BLUITestConfigurationUITests` 的日期區段 1)，以及 `OrderEditInputFocusUITests` 的 `testTapLeftToFocus_刷卡費率再次點左側_保留已輸入文字` (宣告數字 Popover 開著時無法再點同一欄)。這一輪 MCP `test_sim` 在 30 分鐘無回應時被中止，xcodebuild 照常跑完，結果取自該次 log 的 `Executed 82 tests, with 18 tests skipped and 0 failures` 與 `** TEST EXECUTE SUCCEEDED **`。
    - `ui-automation` 實測 (iPhone 17，以 `-BLUITest -BLUITestSeed categoryFilter` 啟動，10 筆訂單)：
      - 篩選與搜尋：篩選畫面選「美妝」套用後，觸發鈕顯示「篩選：美妝」，筆數 5，列出 001、003、006、007、010 (與種子資料的美妝訂單相同)；再搜尋「007」只剩 `UITEST-CF-007`，篩選摘要不變；搜尋「08」顯示空狀態「沒有符合條件的訂單」(008 是零食，已被類別排除)。
      - 批次改狀態：多選勾 001、003 後標題為「已選 2 筆」。第一次套用時主對話的輔助腳本依標籤點到選單後方的「已下單」狀態膠囊，實際觸發的是同座標的選單項目「部分到貨」：001、003 改為部分到貨，未勾選的 007、010 維持已確認。再勾 001 (部分到貨) 與 007 (已確認) 套用「部分到貨」：007 改為部分到貨，001 維持，010 仍為已確認，套用後離開多選。
      - 費率輸入：新增訂單表單的刷卡手續費以軟體數字鍵盤輸入 `1.555`，按鍵盤工具列「完成」後欄位顯示 `1.56`。
      - 成本圓餅：`UITEST-CF-010` 詳情的圓餅整體朗讀為「圈狀圖，共 2 個類別，占比最高為 商品金額 $1,000」，區段「商品金額」朗讀值 `$1,000`、「刷卡手續費」朗讀值 `$22`，與圖例相同的台幣格式。
      - 類別搜尋焦點：篩選畫面的類別搜尋框輸入「3」後群組縮成「開團中 (1)」，再輸入「3」後欄位值為「33」、群組消失，過程中軟體鍵盤一直顯示，輸入框沒有失焦。
    - 文件同步：實測遇到兩個環境 gotcha，已寫進 `apps/ios/CLAUDE.md` (MCP `test_sim` 30 分鐘無回應會被中止、`snapshot-ui` 預設目標清單有上限與選單蓋住的同名元素)。
