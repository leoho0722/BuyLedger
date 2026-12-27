## Summary

Phase 4 第一段。在 `shared/` 新增 `:presentation` 模組，提供自訂 Store (類 TCA 的狀態、意圖、副作用與跨 feature 輸出)、它的測試工具，以及 Swift 端的宿主，寫法由 `10` 至 `12` 與 Android 照抄。帳本寫入改經同一個 Kotlin 提交佇列，SwiftData 反向寫回以掛勾接在每筆提交前後，執行與序號仍在 Swift。訂單的存檔帶基底、狀態更新改在交易內執行，過期的內容不再覆寫別處的修改；任何帳本變更之後 TCA 都會重新載入。3.0.0 不再以 SwiftData 顯示主內容，切換沒有完成時顯示阻擋畫面並可重試。以客戶清單為試點，先換成 Kotlin Store (畫面不變)，再以 LeoKit 重做畫面並開始掃描視覺數值。

## Motivation

計畫的 Phase 4 要讓 iOS 與 Android 共用表現層邏輯：每個畫面的狀態、意圖處理與副作用寫在 Kotlin，兩個平台只寫原生畫面。在逐一搬其他 Feature 之前，要先定下這幾件事並驗證：

- **Store 的形狀**：符合 Swift Export 的規則 (不帶泛型、不拋例外、`Flow` 加 `currentState()`、明確的 `close()`)；輸入綁定需要 `send` 返回時狀態已經更新；畫面被蓋住時輸出不能遺失；使用者送出後立刻離開時，寫入仍要完成。
- **共存方式**：Phase 4 期間 TCA 與 Kotlin Store 並存。已搬的畫面要能由 TCA 父層呈現、導覽與接收事件；任何一邊寫入後 TCA 的帳本狀態都要跟上。
- **過期的整筆存檔**：TCA 以記憶體內的整筆訂單寫入。重新載入只更新清單，擋不住已開啟的表單以舊內容存檔。兩邊會被寫成同樣的錯誤內容，每天的比對也看不出來，所以存檔要在交易內核對基底。
- **寫回的位置**：從 `11` 起 Kotlin Store 會直接寫入帳本，寫回若留在 Swift Service 的組合裡會被繞過，裝回 2.8.0 或 2.7.0 時會少資料。提交順序與每筆提交前後的掛勾必須先移到所有寫入都會經過的 Kotlin 端，並在第一個 3.0.0 build 就接受實際使用的觀察。
- **沒有切換的裝置**：Kotlin Store 與 TCA 都讀共用資料庫，仍以 SwiftData 為主的裝置沒有正確的資料可以顯示。
- **對映的成本**：客戶頁資料少、沒有連續輸入，不能代表 `12` 的訂單清單。寫法被照抄之前，要以同等資料量的合成畫面量測。

試點選客戶清單：只讀訂單資料，能驗證 Store、宿主、輸出與資料同步。輸入綁定與注音以合成畫面驗證，正式畫面的輸入與父子組合由 `10` 的第一組 (匯率與報價) 作為第二個試點驗證。

資料安全條件：本 change 改變寫回的觸發位置，寫回的執行、序號與比對沿用 `07`、`08` 的程式；以交錯兩條寫入路徑、並發寫入、比對與對齊期間持續寫入的測試確認兩邊 checksum 相同。3.0.0 的阻擋與重試不刪除任何帳本檔案，也不改變 SwiftData；合併前要使用者確認。本 change 不單獨出 build，和 `10` 至 `12` 共用 `12` 的 build；依 `kmp-migration-governance`，出那個 build 之前使用者先做一次 Finder 本機備份。回退方式：從 TestFlight 裝回 2.8.0，同樣以共用資料庫為主；開 PR 前以含修正的 2.7.0 在模擬器演練一次回退與再升級，並以實際資料的副本確認每筆訂單原樣存回都成功。

## Proposed Solution

分成四個提交，每個提交各自審查；內容、介面與規則見 `design.md`。

- **提交一：寫入器與寫回掛勾**。`:data` 的 `LedgerWriter` 依到達順序一次提交一筆，並提供排他區段。Swift 實作 `LegacyWriteBack` 的兩個同步成員：提交前取得並存檔意圖序號，提交後收到寫回操作與結果代碼，由 `LedgerWriteCoordinator` 排進寫回佇列。寫入許可、序號追蹤、暫停與恢復、比對與對齊都留在 Swift。寫入器與三個 repository 由兩個平台共用的模組登記一次。掛勾在遷移組裝時以一次性的 `attachWriteBack(_:)` 接上，接上之前的寫入回報失敗；Android 不需要寫回。以共用資料庫為主時行為不變。
- **提交一之二：訂單帶基底的存檔**。存檔、合併帶呼叫端看到的內容，狀態與收款狀態改在交易內只改一個欄位並帶呼叫端看到的狀態。不同時不寫入，把最新內容套進共用訂單，並以既有的寫入失敗通知說明這次沒有儲存。還有寫入沒有回應時，編輯與合併先等它回應再開始。
- **提交二：Store、宿主、資料同步、3.0.0 出口與客戶頁換 Store**。
  - `:presentation` 的 `Store`、`StoreRuntime`、`StoreTester`；會寫入資料的副作用以 `Effect.Commit` 標明，關閉後仍要完成，失敗交給回報入口。
  - Swift 的 `SharedStoreHost`、`SharedStoreHandle` 與 TCA 元素；Root 最外層比對前後的 handle 並關閉已移除的。需要 TCA 的部分另放一個目錄，`12` 整個刪除。
  - 開啟另一個畫面的輸出使用共用的 `Destination`；父層的請求只經宿主送出。
  - 一套不帶內容的變更序號；訂單、主檔目錄與開團的載入子功能收到後重新載入，過期的結果以序號丟棄，判斷的規則集中在 `LedgerRefreshGate`。Kotlin Store 訂閱每種查詢唯一的熱來源。
  - 合成訂單清單 Store (只在 Debug)，以 2,000 列量測按鍵延遲並決定金額的換算寫法；注音 UI 測試共用同一個畫面。
  - `LaunchDecision` 在共用資料庫的 build 不再以 SwiftData 進入，改為阻擋畫面與重試；從阻擋畫面打開的狀態頁顯示相同的原因。
  - 客戶清單改由 Kotlin Store 驅動，snapshot 不更新參考圖即通過。
- **提交三：LeoKit**。以遠端 SwiftPM 引入 `https://github.com/leoho0722/LeoKit.git`，以 exact 規則釘在實作當時最新的可用版本 (規劃時是 `0.3.0`)；客戶頁套 LeoKit、更新 snapshot，加入 `VisualTokenScanTests`。

## Non-Goals (optional)

寫在 `design.md` 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **把寫回佇列、序號、許可與暫停恢復全部搬進 Kotlin**：約 650 行，要重寫 `07`、`08` 已審查的程式與測試，`13` 停止寫回時又全部移除。Kotlin Store 會繞過寫回的問題只需要提交順序與掛勾就能解決。
- **寫回留在 Swift Service 的組合，要求 Kotlin Store 也經 Swift 寫入**：每個寫入都要多一層回呼 Swift，Android 也不能沿用。
- **只靠重新載入避免過期的存檔**：擋不住已開啟的表單與重新載入套用前的存檔，所以另外在交易內核對基底。
- **依實體類型精細刷新 TCA 狀態**：漏列一種實體就會回到資料沒有更新的問題；過渡期一律全部重新載入。
- **在 Kotlin 使用現成的 MVI 函式庫**：計畫已決定自訂 Store；現成函式庫的泛型 API 不符合 Swift Export 的規則，仍需要一層外觀類別。
- **以 Swift 包一份 TCA reducer 呼叫 Kotlin Store**：狀態會有兩份；改由宿主直接持有 Kotlin 狀態，TCA 只負責呈現與導覽。
- **先全部搬完 Store 再一次套 LeoKit**：畫面與狀態管理的改動混在一起，審查困難；計畫要求每個 feature 先換 Store 再套 LeoKit。
- **以客戶頁或等 `12` 再量測**：客戶頁資料太少，等到 `12` 才發現寫法不適合時，已搬的畫面都要重做。

其餘取捨與理由見 `decisions.md`。

## Impact

- Affected specs: `shared-presentation-store` (新)、`leokit-adoption` (新)、`primary-store-switch`、`shadow-dual-write`、`legacy-store-import`、`migration-diagnostics`、`shared-ledger-database`、`order-write-ordering`、`order-merge`、`order-batch-status-update`、`order-write-integrity`、`persistence-error-contract`、`customer-summary`、`honest-state-feedback`、`app-layer-boundaries`、`color-system-foundation`、`design-system-color-contrast`、`dynamic-type-adaptation`、`test-guard-effectiveness`、`financial-formula-parity`、`kmp-shared-module`、`swift-export-interop`、`ui-test-launch-harness`、`kmp-migration-governance`
- Affected code:
  - Modified：
    - shared 設定與橋接：`shared/settings.gradle.kts`、`shared/core-model/build.gradle.kts`、`shared/bridge/build.gradle.kts`、`shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/` 的 `SharedKoin.kt`、`DataModule.kt`；`shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/` 的 `SharedEntryPoints.kt`、`SharedEnvironment.kt`、`LedgerModule.kt`、`IosPlatformModule.kt`；`shared/bridge/src/androidHostTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleVerifyTest.kt`、`shared/bridge/api/BuyLedgerShared.swift-api.txt`、`shared/fixtures/parity/repository-scenarios.json`、`apps/ios/scripts/embed-kotlin-shared.sh`、`shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt`
    - shared 資料層：`shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/` 的 `DatabaseHandle.kt`、`OrderRepository.kt`、`CampaignRepository.kt`、`LookupRepository.kt`、`LookupRepositoryResults.kt`、`LedgerDatasetRepository.kt`、`MigrationStateRepository.kt`；`shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/` 的 `OrderLedger.kt`、`CampaignLedger.kt`、`LookupLedger.kt`、`LedgerInspector.kt`；`shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/LedgerReset.kt`
    - iOS 組裝：`apps/ios/BuyLedger/App/BuyLedgerApp.swift`、`apps/ios/BuyLedger/App/AppLaunchConfigurator.swift`、`apps/ios/BuyLedger/App/Migration/MigrationAssembly.swift`、`apps/ios/BuyLedger/App/Migration/MigrationRuntime.swift`、`apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift`、`apps/ios/BuyLedger/App/Testing/Configuration/BLUITestConfiguration.swift`、`apps/ios/BuyLedger/App/Testing/Configuration/BLUITestMigration.swift`、`apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestOverrides.swift`
    - iOS 遷移：`apps/ios/BuyLedger/Core/Migration/Mirroring/` 的 `LedgerWriteCoordinator.swift`、`LedgerMirroring.swift`、`MirroredPair.swift`、`SerialWorkQueue.swift`；`apps/ios/BuyLedger/Core/Migration/Launch/` 的 `LaunchDecision.swift`、`LaunchPreparation.swift`、`LaunchBlockReason.swift`、`LaunchFacts.swift`、`LedgerPreparer.swift`；`apps/ios/BuyLedger/Core/Migration/Engine/` 的 `MigrationEngine.swift`、`MigrationOperations.swift`、`MigrationRequest.swift`、`MigrationAttentionReason.swift`；`apps/ios/BuyLedger/Core/Migration/` 的 `Alignment/AlignmentProcedure.swift`、`Comparison/LedgerComparison.swift`、`Ledger/SharedLedger.swift`、`State/MigrationStateStore.swift`；`apps/ios/BuyLedger/Core/SharedBridge/SharedNamespaces.swift`、`apps/ios/BuyLedger/Core/Diagnostics/AppLogger.swift`
    - iOS 資料層：`apps/ios/BuyLedger/Features/Orders/Data/` 的 `OrderService.swift`、`OrderMirror.swift`、`SharedOrderAdapter.swift`；`apps/ios/BuyLedger/Features/Campaigns/Data/` 的 `CampaignService.swift`、`CampaignMirror.swift`、`SharedCampaignAdapter.swift`；`apps/ios/BuyLedger/Features/Lookups/Data/` 的 `LookupService.swift`、`LookupMirror.swift`、`SharedLookupAdapter.swift`；`apps/ios/BuyLedger/Features/Orders/Domain/OrderError.swift`、`apps/ios/BuyLedger/Core/Currency/CurrencyMetadataService.swift`
    - iOS 功能：`apps/ios/BuyLedger/Features/Orders/Presentation/` 的 `Root/OrdersFeature.swift`、`Root/Plans/OrdersWriteOutcome.swift`、`OrderWrites/OrderWritesFeature.swift`、`OrderWrites/OrderWriteOperations.swift`、`OrderWrites/OrderMergeSavePlan.swift`、`OrderMerge/OrderMergeFeature.swift`、`OrdersPresentation/OrdersPresentationFeature.swift`、`OrderEdit/OrderEditFeature.swift`、`OrdersLoad/OrdersLoadFeature.swift`；`apps/ios/BuyLedger/Features/Lookups/Presentation/LookupCatalog/LookupCatalogFeature.swift`、`apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignLoad/CampaignLoadFeature.swift`、`apps/ios/BuyLedger/Features/Campaigns/Presentation/Root/CampaignFeature.swift`、`apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/`、`apps/ios/BuyLedger/Features/App/Presentation/RootLaunch/RootLaunchFeature.swift`、`apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift`、`apps/ios/BuyLedger/Features/App/Presentation/LaunchBlock/`、`apps/ios/BuyLedger/Features/More/Presentation/Root/MoreFeature.swift`、`apps/ios/BuyLedger/Features/Customers/Presentation/Root/CustomersView.swift`、`apps/ios/BuyLedger/Features/Customers/Presentation/Root/CustomerListRow.swift`、`apps/ios/BuyLedger/Features/Customers/Presentation/Root/CustomerTopCard.swift`、`apps/ios/BuyLedger/Features/More/Presentation/Root/MoreView.swift`、`apps/ios/BuyLedger/Features/Orders/Presentation/Root/Requests/`、`apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/OrderListFeature.swift`、`apps/ios/BuyLedger/Features/Orders/Domain/OrderStatusRules.swift`、`apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID+App.swift`
    - 專案與字串：`apps/ios/BuyLedger.xcodeproj/` 的 `project.xcproj` 與 `Package.resolved` (LeoKit 套件)、`apps/ios/BuyLedger.xctestplan`、`.github/workflows/ci.yml`、`apps/ios/BuyLedger/Resources/Localizable.xcstrings`
    - 測試：`apps/ios/BuyLedgerTests/Core/Migration/Mirroring/`、`apps/ios/BuyLedgerTests/Core/Migration/Launch/`、`apps/ios/BuyLedgerTests/App/Migration/`、`apps/ios/BuyLedgerTests/App/Testing/`、`apps/ios/BuyLedgerTests/Core/Currency/`、`apps/ios/BuyLedgerTests/Shared/DesignSystem/ContrastComplianceTests.swift`、`apps/ios/BuyLedgerTests/SharedBridge/`、`apps/ios/BuyLedgerTests/Parity/`、`apps/ios/BuyLedgerTests/Features/App/`、`apps/ios/BuyLedgerTests/Features/Orders/`、`apps/ios/BuyLedgerTests/Features/Lookups/`、`apps/ios/BuyLedgerTests/Features/Campaigns/`、`apps/ios/BuyLedgerTests/Features/Settings/`、`apps/ios/BuyLedgerTests/Features/More/MoreFeatureRelaysTests.swift`、`apps/ios/BuyLedgerTests/Guards/MigrationOwnershipScanTests.swift`、`apps/ios/BuyLedgerTests/Guards/TestSuiteIntegrityTests.swift`、`apps/ios/BuyLedgerTests/Guards/ActionGrouping/`、`apps/ios/BuyLedgerTests/Guards/ProjectionWriteBoundary/`、`apps/ios/BuyLedgerTests/Guards/ToolReadableWidthGuardTests.swift`、`apps/ios/BuyLedgerTests/SnapshotTests/SnapshotCustomersTests.swift`、`apps/ios/BuyLedgerTests/SnapshotTests/SnapshotLaunchBlockTests.swift`、`apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift`、`apps/ios/BuyLedgerUITests/Tests/Customers/CustomersLoadStateUITests.swift`、`apps/ios/BuyLedgerUITests/Tests/More/DataMigrationStatusUITests.swift`、`apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationLoadFailureUITests.swift`
    - 文件與規則：`shared/README.md`、`shared/CLAUDE.md`、`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`.claude/rules/ios-data-layer.md`、`.claude/rules/ios-data-migration.md`、`.claude/rules/ios-navigation.md`、`.claude/rules/ios-design-system.md`、`.claude/rules/ios-accessibility-localization.md`、`.claude/rules/ios-unit-tests.md`、`.claude/rules/ios-ui-tests.md`
  - New：
    - `shared/presentation/` (`Store`、`StoreRuntime`、`StoreTester`、`Destination`、客戶頁的狀態規則與外觀類別)
    - `shared/data/` 的 `LedgerWriter`、`LegacyWriteBack`、`WriteBackOperation`、`LedgerLookupKinds`、`LedgerQueryResult`、`records/OrderBaseComparison`、`ChangeCount.sq`、`LedgerChanges`、`LedgerChangeFeed`、`LedgerQuerySource`、`LedgerQuery`、`LedgerQueries`、`OrdersQueryLoader`；`shared/core-model/` 的 `callPlatform` 與 `StoredValueEnum` (取代 `RawValueEnum`，各列舉跟著改)；`shared/build-logic/` 的 `LedgerWriteCallers`；`shared/bridge/` 的 `IosPlatformBindings` 與 `iosDebugMain` 的合成 Store、故障注入入口
    - `apps/ios/BuyLedger/Shared/SharedStore/` (需要 TCA 的部分在 `TCA/` 子目錄)、`apps/ios/BuyLedger/Core/Platform/SharedStoreFaultReporter.swift`、`apps/ios/BuyLedger/App/LedgerBackgroundTime.swift` (取代 `App/Migration/MigrationBackgroundTime.swift`)
    - `apps/ios/BuyLedger/Core/SharedBridge/` 的 `LedgerChangeClient.swift`、`LedgerRefreshGate.swift`、`SharedEnvironmentKey.swift`、`SharedWriteRunner.swift`、`PendingWorkCounter.swift`、`SharedPhotoReader.swift`
    - `apps/ios/BuyLedger/Core/Migration/Mirroring/LedgerWriteBackHook.swift`、`apps/ios/BuyLedger/Core/Migration/Mirroring/LedgerExclusiveWork.swift`、`apps/ios/BuyLedger/Core/Migration/Launch/LaunchBlockReason+Message.swift`、`apps/ios/BuyLedger/Features/Orders/Domain/SeenOrder.swift`
    - 三個寫回 adapter：`apps/ios/BuyLedger/Features/Orders/Data/OrderWriteBack.swift`、`apps/ios/BuyLedger/Features/Campaigns/Data/CampaignWriteBack.swift`、`apps/ios/BuyLedger/Features/Lookups/Data/LookupWriteBack.swift`
    - `apps/ios/BuyLedger/Features/Customers/Presentation/Root/` 的 `CustomersStoreFactory.swift`、`CustomersViewState.swift`、`CustomersViewOutput.swift`、`CustomerSummary.swift`、`TopCustomer.swift`、`CustomerAvatar.swift`；`apps/ios/BuyLedger/App/Testing/SyntheticOrderList/`
    - `apps/ios/BuyLedgerTests/Shared/SharedStore/` (宿主、handle、元素與 `Performance/SharedStoreHostPerformanceTests.swift`)、`apps/ios/BuyLedgerTests/Guards/VisualTokenScan/`、`apps/ios/BuyLedgerTests/Parity/CustomersStoreParityTests.swift`、`apps/ios/BuyLedgerUITests/Tests/Forms/SyntheticOrderListUITests.swift`
  - Removed：
    - `apps/ios/BuyLedger/Features/Customers/Presentation/Root/` 的 `CustomersFeature.swift`、`CustomerRow.swift`、`CustomerRank.swift` (由 Kotlin 與 `CustomersViewState` 取代)
    - `apps/ios/BuyLedgerTests/Features/Customers/CustomersFeatureTests.swift`、`apps/ios/BuyLedgerTests/Features/Customers/CustomerRowTests.swift`、`apps/ios/BuyLedgerTests/Features/App/RootFeatureCustomersLoadStateTests.swift`
    - 三個 `…Mirror` 的寫入包裝與 `MirroredPair` 的寫入路徑 (檔案保留讀取探針與比較)
    - `apps/ios/BuyLedger/Features/Customers/Presentation/Formatting/CustomerRankBadgeStyle.swift`、`apps/ios/BuyLedger/Resources/Assets.xcassets/BLRankBadgeFirstBackground.colorset`
