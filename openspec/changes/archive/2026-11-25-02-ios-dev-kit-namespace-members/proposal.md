## Summary

依 ios-dev-kit 8.2.0 `coding-style.md`「命名空間以成員為單位判斷」，把 Orders 以外的命名空間成員搬回唯一的呼叫型別，或在沒有呼叫端時刪除；只對系統型別做通用運算的照片降採樣改寫成 `Data` 擴充；同時把 `FxRateSnapshot.fallback` 改成唯讀 computed property，`LookupRecordDispatch` 依 Records 命名改名。畫面與資料行為不變。

## Motivation

- kit 8.0.0 起，收納共用函式的無 case enum 要逐一檢查成員：只被一個型別呼叫的成員搬回該型別，沒有呼叫端的成員連同只測它的測試刪除。2026-11-22 的唯讀盤點 (t17 盤正式程式碼、t1p 盤測試 target，腳本實測) 在正式程式碼找到 62 個要搬的成員，大半在 Orders；另有 9 個 `*Formatters` 共 61 個格式化成員要改寫成 `FormatStyle`。
- 一次做完超出一個 change 的規模。使用者 2026-11-22 決定拆成依序進行的三個 change：
  - 本 change：Orders 以外的成員搬遷，加上測試 target 的小項。
  - `03-ios-dev-kit-format-styles`：格式化 helper 改寫成 `FormatStyle`。
  - `04-ios-dev-kit-orders-namespaces`：Orders 的命名空間解散。
- 同日送 kit 的 8 個條文缺口 (K1 到 K7 與 `#Preview` 算不算呼叫型別)，kit 8.2.0 (2026-11-24) 已定案。其中 K5 的 `PhotoDataProcessor` 與 K6 的 `SnapshotTestSupport` 屬本 change 的範圍，使用者 2026-11-25 依主對話建議執行 `/spectra-ingest` 併入；其餘項目的歸屬見 design 的 Non-Goals。
- `03-order-quote-fee-entries` 會大改訂單與費用，先對齊才不會寫在舊結構上。
- 使用者 2026-11-20 同意推翻兩項舊決定：`InsightsTrend` 併回 `InsightsStats`，`FeeBackfill` 併進 `FeeBackfillRecords`。

## Proposed Solution

- **持久化**：
  - `FeeBackfill` 的回填計算與 4 個巢狀型別成為 `FeeBackfillRecords` 的 private 成員。
  - `PersistenceStoreQuarantine.quarantine` 成為 `BuyLedgerDatabase` 的 private 方法。
  - 測試改經 `FeeBackfillRecords.fillMissing(in:)` 與 `BuyLedgerDatabase.quarantineStore()` 驗證；`FeeBackfillTestSupport` 改名 `FeeBackfillRecordsTestSupport`。
- **領域計算**：
  - `InsightsTrend` 的走勢計算併回 `InsightsStats` 的 private static，`InsightsStats.categoryBreakdown` 改成 private。
  - `FxRates.toTWD` 成為 `FxRateSnapshot.fallback` 內的區域常數，`fallback` 改成唯讀 computed `static var`。
- **各 Feature**：
  - 側邊欄「訂單」分頁的進行中筆數改由 `RootFeature.State` 提供，沒有呼叫端的徽章朗讀值刪除。
  - 「進行中」的訂單狀態集合收成 `OrderStatus.activeStatuses`，徽章與首頁統計共用。
  - AI 總結的日誌改為該函式內的區域 `Logger`。
  - 費用項目的正規化寫回 `LookupService.writeValidFeeItem` 的呼叫處。
  - AI 模型候選清單改由 `SettingsFeature.State` 提供。
  - `LookupRecordDispatch` 改名為 `LookupCatalogRecords`。
- **照片降採樣**：
  - `PhotoDataProcessor.downscaledJPEGData` 改寫成 `Core/Extensions/Data+Extensions.swift` 的 `Data` 擴充，不給參數預設值。
  - 像素上限 1_600 與壓縮品質 0.75 由 `PhotoService` 在呼叫處傳入。
  - 測試移到 `BuyLedgerTests/Core/Extensions/`，`Shared/Media/` 清空後刪除。
- **UI 測試替身**：
  - `BLUITestErrorFactory` 與 `BLUITestStubs` 中只有一個呼叫型別的成員，搬進呼叫它的那個檔的 `private extension DependencyValues`，或寫回呼叫處。
  - 建立 Service 的工廠不再以 `static func` 回傳 Service：未達 15 行的寫回呼叫處，其餘改成 instance 方法。
- **測試 target 的小項**：
  - 沒有呼叫端的 `LocalizationCatalogLiteralScan.iosRootURL` 刪除。
  - `LoadStateSampling` 的 3 個常數依 `static` 判斷順序寫在使用處。
  - `SnapshotTestSupport` 搬進 `Support/`，改用主題名稱 `SnapshotTestData`。
- **規格**：`persistence-error-contract` 兩條需求原本以 `PersistenceStoreQuarantine` 為主詞，改寫成以資料庫的隔離操作為主詞，要求的行為不變。
- **文件**：同步 `apps/ios/CLAUDE.md`、`apps/ios/README.md`、`.claude/rules/ios-data-layer.md`、`.claude/rules/ios-navigation.md` 中引用這些名稱的描述。

## Impact

- Affected specs: persistence-error-contract
- Affected code:
  - Modified:
    - apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfillRecords.swift
    - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerDatabase.swift
    - apps/ios/BuyLedger/Core/Domain/FxRateSnapshot.swift
    - apps/ios/BuyLedger/Core/Domain/OrderStatus.swift
    - apps/ios/BuyLedger/Core/Diagnostics/AppLogger.swift
    - apps/ios/BuyLedger/Features/Insights/Domain/InsightsStats.swift
    - apps/ios/BuyLedger/Features/Dashboard/Domain/DashboardStats.swift
    - apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift
    - apps/ios/BuyLedger/Features/App/Presentation/Root/RootNavigationLayout.swift
    - apps/ios/BuyLedger/Features/AISummary/Presentation/Root/AISummaryFeature.swift
    - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemRules.swift
    - apps/ios/BuyLedger/Features/Lookups/Data/LookupService.swift
    - apps/ios/BuyLedger/Features/Lookups/Data/FeeItemRecords.swift
    - apps/ios/BuyLedger/Features/Lookups/Data/OrderSourceRecords.swift
    - apps/ios/BuyLedger/Features/Orders/Data/PhotoService.swift
    - apps/ios/BuyLedger/Features/Settings/Domain/AISummaryModelCatalog.swift
    - apps/ios/BuyLedger/Features/Settings/Presentation/Root/SettingsFeature.swift
    - apps/ios/BuyLedger/Features/Settings/Presentation/Root/SettingsView.swift
    - apps/ios/BuyLedger/App/Testing/TestDoubles/BLUITestErrorFactory.swift
    - apps/ios/BuyLedger/App/Testing/TestDoubles/BLUITestStubs.swift
    - apps/ios/BuyLedger/App/Testing/TestDoubles/BLUITestCurrencyMetadataHTTPClient.swift
    - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestOverrides.swift
    - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestLookupOverrides.swift
    - apps/ios/BuyLedger/Resources/Localizable.xcstrings
    - apps/ios/BuyLedgerTests/Core/Domain/FxRateSnapshotTests.swift
    - apps/ios/BuyLedgerTests/Core/Domain/OrderStatusTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillRecordsTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/SchemaMigrationTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/PersistenceRecoveryTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/BuyLedgerDatabaseQuarantineTests.swift
    - apps/ios/BuyLedgerTests/Features/Insights/InsightsAttributionTests.swift
    - apps/ios/BuyLedgerTests/Features/Insights/InsightsStatsBreakdownTests.swift
    - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemRulesTests.swift
    - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceFeeItemsTests.swift
    - apps/ios/BuyLedgerTests/Guards/LocalizationCatalog/LocalizationCatalogLiteralScan.swift
    - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotCampaignsTests.swift
    - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotCampaignDetailTests.swift
    - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotOrderEditTests.swift
    - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotOrderEditSectionsTests.swift
    - apps/ios/BuyLedgerUITests/Support/XCTestCase+LoadStateSampling.swift
    - apps/ios/CLAUDE.md
    - apps/ios/README.md
    - .claude/rules/ios-data-layer.md
    - .claude/rules/ios-navigation.md
  - New:
    - apps/ios/BuyLedger/Core/Extensions/Data+Extensions.swift
    - apps/ios/BuyLedger/Features/Lookups/Data/LookupCatalogRecords.swift
    - apps/ios/BuyLedgerTests/Core/Extensions/Data+ExtensionsTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillRecordsDerivationTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillRecordsTestSupport.swift
    - apps/ios/BuyLedgerTests/Features/App/RootFeatureSidebarBadgeTests.swift
    - apps/ios/BuyLedgerTests/Support/SnapshotTestData.swift
  - Removed:
    - apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfill.swift
    - apps/ios/BuyLedger/Core/Persistence/Database/PersistenceStoreQuarantine.swift
    - apps/ios/BuyLedger/Core/Domain/FxRates.swift
    - apps/ios/BuyLedger/Features/Insights/Domain/InsightsTrend.swift
    - apps/ios/BuyLedger/Features/App/Presentation/Root/SidebarBadgeCounts.swift
    - apps/ios/BuyLedger/Features/Lookups/Data/LookupRecordDispatch.swift
    - apps/ios/BuyLedger/Shared/Media/PhotoDataProcessor.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillTestSupport.swift
    - apps/ios/BuyLedgerTests/Core/Domain/FxRatesTests.swift
    - apps/ios/BuyLedgerTests/Features/App/SidebarBadgeCountsTests.swift
    - apps/ios/BuyLedgerTests/Shared/Media/PhotoDataProcessorTests.swift
    - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotTestSupport.swift
