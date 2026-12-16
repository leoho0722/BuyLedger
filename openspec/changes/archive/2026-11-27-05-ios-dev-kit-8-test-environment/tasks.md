<!--
平行組與分工 (2026-11-26 依 `hc ls` 暫定，主對話代定；apply 時重查 `hc ls` 再指派)：
- 組 0 (1.1)：改名與基礎設施，改到幾乎所有測試檔，必須最先單獨完成；暫定 t16 (claude-sonnet-xhigh-impl)。
- 組 A 至 G (2.1 至 2.7)：依資料夾切開，各組改的檔互不重疊 (2026-11-26 依 `grep -rl` 逐檔歸組，t17 規劃審查實測無遺漏)，1.1 完成後可同時進行；暫定 t16 做 2.3、2.5、2.6，t8 (claude-haiku-max-impl) 做 2.1、2.2、2.4、2.7，各自依序。
- 組 I：3.1 由 2.1 的實作者接著做 (同改 snapshot 檔)；3.2 文件由主對話做；3.3 審查由 t17 與 t1p 唯讀審查 (兩位做過盤點、沒有參與實作)，主對話同時審查；3.4 由主對話執行。
- 共同規則：
  - 實作者只改檔案，不 build、不跑測試、不做 git 寫入；改名用 `mv`。Codex 實作者交回前對改到的 Swift 檔跑 `swiftc -parse`。
  - 依 design 各決策改寫；TestSupport 成員的簽章不變；第 2 節改到的檔整檔對齊 kit，但屬 06、07 的項目不做，借用共用常數的寫回也屬 06 (design「改到的檔整檔對齊的範圍」、「借用的常數寫回移到 06」)。
  - 每個第 2 節的 task 交回時列出：標 `@Suite` 與逐個 `@Test` 的型別清單 (與盤點不同時說明)、在 trait 之下覆寫的測試與覆寫了哪幾項、維持自己 `withDependencies` 的測試、改引用 `fixedNow` 的處數。
  - 主對話在每個 task 交回後於 iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 建置並跑該 task 列出的測試範圍，執行數大於 0；同一時間只跑一組測試。
- 各組改的檔 (測試在 `apps/ios/BuyLedgerTests/`)：
  - 1.1：`Support/TestDependencies.swift` (改名 `Support/TestEnvironment.swift`)、新增 `Support/TestErrors.swift`、新增 `Support/FixedDateEnvironmentTrait.swift`、全部引用 `TestDependencies.` 或 `makeUnderlyingError` 的測試檔 (只做機械替換)、試點 `Features/Insights/InsightsFeatureDateContextTests.swift`。
  - 2.1：`SnapshotTests/` 全部 18 檔、`Support/SnapshotTestData.swift`。
  - 2.2：`Features/App/`、`Support/RootFeatureTestSupport.swift`。
  - 2.3：`Features/Campaigns/`、`Support/CampaignFeatureTestSupport.swift`、`Support/CampaignIntegrationTestSupport.swift`。
  - 2.4：`Features/Orders/` 中檔名以 `OrderList`、`OrderFilter`、`OrderCategory`、`OrderDateSection`、`OrdersLoad`、`OrdersSearch` 開頭的檔 (含 `OrderFilterFeatureTestSupport.swift`、`OrderCategoryPickerFeatureTestSupport.swift`)、`Support/OrderListFeatureTestSupport.swift`。
  - 2.5：`Features/Orders/` 中檔名以 `OrderEdit`、`OrderDraft`、`OrderMerge`、`OrderWrites`、`OrderDetail` 開頭的檔 (含各自的 TestSupport)。
  - 2.6：`Features/Orders/` 其餘的檔 (`OrdersFeature*`、`OrdersPresentation*`、`OrderService*`、`OrderSaveGuardTests.swift` 等)、`Support/OrdersFeatureTestSupport.swift`、`Support/OrdersPresentationFeatureTestSupport.swift`。
  - 2.7：`Features/` 的 `Lookups`、`More`、`Settings`、`AISummary`、`Insights` (1.1 的試點檔除外)、`Dashboard`、`Customers`、`FX`、`Quote`，`Core/`、`App/Testing/`、`Guards/ServiceTestValueStrictnessTests.swift`、`Support/CurrencyMetadataServiceTestSupport.swift`。
  - 3.1：`Support/TestEnvironment.swift`、`SnapshotTests/` 中拿掉 trait 的檔。
  - 3.2：`apps/ios/CLAUDE.md`、`apps/ios/README.md`、`.claude/rules/ios-unit-tests.md`。
  - 4.1 (2026-11-27 ingest 新增，kit 8.3.0)：`Support/FixedDateEnvironmentTrait.swift` 改為 `Support/DependenciesTrait.swift`、`Support/TestEnvironment.swift` 的註解、全部引用 `.fixedDateEnvironment` 的測試檔 (機械替換)、3.2 的三份文件。3.3 的審查者交回第一輪結果後才動原始碼，避免審查中檔案變動；實作者依當下 `hc ls` 指派。
-->

## 1. 基礎設施

- [x] 1.1 依 design「改名 TestEnvironment，底層錯誤另立 TestErrors」與「fixedCalendar 改成 static func」建立固定環境的唯一入口：
  - 開工前主對話在 iPhone 17 跑完整單元測試 (含 snapshot)，記下通過、失敗、略過數作為本 change 的基準。
  - `Support/TestDependencies.swift` 以 `mv` 改名為 `Support/TestEnvironment.swift`，檔頭第 2 行的檔名與命名空間改名 `TestEnvironment`；`fixedCalendar` 改成 `static func fixedCalendar() -> Calendar`；新增 `static func fixDateEnvironment(_ values: inout DependencyValues)`，設定 `date` 為 `fixedNow`、`calendar` 為 `fixedCalendar()`、`timeZone` 為同一個 UTC。`withFixedNow` 暫時保留 (3.1 刪除) 並改用 `fixDateEnvironment`；`makeUTCCalendar` 保留給 06 刪除。
  - `makeUnderlyingError(message:)` 搬到新檔 `Support/TestErrors.swift` 的無 case enum `TestErrors`，檔頭與分區依 kit 樣板。
  - 機械替換依序做：先把 `TestDependencies.makeUnderlyingError` 換成 `TestErrors.makeUnderlyingError`，再把其餘 `TestDependencies.` 換成 `TestEnvironment.`，最後把 `TestEnvironment.fixedCalendar` 換成 `TestEnvironment.fixedCalendar()`；這一步不觸發整檔對齊。
  - 依 design「自寫 trait，不連結 DependenciesTestSupport」新增 `Support/FixedDateEnvironmentTrait.swift`：`struct FixedDateEnvironmentTrait: SuiteTrait, TestTrait, TestScoping` (`isRecursive` 為 `true`，`provideScope` 的 `performing` 參數寫 `@concurrent @Sendable () async throws -> Void`，本體以 `withDependencies(TestEnvironment.fixDateEnvironment)` 包住 `function()`) 與 `extension Trait where Self == FixedDateEnvironmentTrait` 的 `static var fixedDateEnvironment`；檔頭、分區與 `///` 依 kit。`apps/ios/BuyLedger.xcodeproj/project.xcproj` 不改 (不連結 `DependenciesTestSupport`)。
  - 試點：`Features/Insights/InsightsFeatureDateContextTests.swift` 改標 `@Suite(.fixedDateEnvironment)` (不加 import)，刪掉各測試重寫的固定時間與行事曆；注入後以字面值 `Date(timeIntervalSince1970: 1_777_507_200)` 組 `now:` 的 2 處依 design「必須同值的字面值改引用 fixedNow」改引用 `TestEnvironment.fixedNow`。
  - 驗證：實作者內容審查；主對話建置測試 target 成功並跑 `InsightsFeatureDateContextTests` 與 `OrderServiceReadsTests` (直接呼叫 `withDependencies` 的代表)，0 失敗，log 沒有 `Class _TtC12Dependencies… is implemented in both`；變異驗證：暫時拿掉試點的 `@Suite(.fixedDateEnvironment)`，`InsightsFeatureDateContextTests` 2 條失敗後還原並重跑通過；`grep -rn 'TestDependencies' apps/ios/BuyLedgerTests`、`grep -rn 'import DependenciesTestSupport' apps/ios/BuyLedgerTests` 與 `grep -n 'DependenciesTestSupport' apps/ios/BuyLedger.xcodeproj/project.xcproj` 沒有輸出；`TestEnvironment`、`TestErrors`、`FixedDateEnvironmentTrait` 的成員符合 design Implementation Contract (`withFixedNow` 除外)。

## 2. 依資料夾改用 trait

- [x] 2.1 [after: 1.1] (真依賴：要用 1.1 建立的 `TestEnvironment.fixDateEnvironment`) 18 個 snapshot 測試型別改用 trait，行為與現況相同：依 design「Snapshot 先整型別標 trait，再試著縮小」，每個型別標 `@Suite(.fixedDateEnvironment)`，拿掉每個測試的 `withFixedNow { }` 包覆；原本在 `LookupCatalog.withIsolatedStorage` 內層的，隔離 helper 保留，只拿掉 `withFixedNow`，三段註解依 kit 放進留下的 closure。驗證：實作者內容審查；主對話建置並跑 `SnapshotTests/` 全部類別 (不重錄)，0 失敗、沒有新的 baseline 差異；`grep -rn 'withFixedNow' apps/ios/BuyLedgerTests/SnapshotTests` 沒有輸出。

- [x] 2.2 [after: 1.1] (真依賴：同 2.1) `Features/App/` 的 Root 測試改用 trait：
  - 依 design「trait 的標註範圍」，盤點的 26 個型別標 `@Suite`，`RootFeatureTests`、`RootLaunchFeatureTests` 等只有部分需要的標在各 `@Test`；刪掉重寫的固定時間與行事曆。
  - 依 design「部分注入與自訂時間的處理」：`RootFeatureForegroundTests` 的午夜與 `mayFirst`、`RootFeatureNewOrderOptionsTests` 的 2026-06-01 在 trait 之下只覆寫 `date`，刪除這兩檔共 5 處 `let calendar = …fixedCalendar` 加 `$0.calendar = calendar` 的別名注入；`RootFeatureForegroundTests.appLock_跨午夜…` 只改 `firstWeekday`，在 trait 之下只覆寫 `calendar`；`RootLaunchFeatureTests.loadRequested_連續送出兩次…` 原本只注入 `date`，改 trait 後單獨實跑。
  - 驗證：實作者內容審查，交回時逐處列出上述 5 處別名的處理結果；主對話建置並跑 `RootFeature`、`RootLaunchFeature` 開頭的全部測試類別，0 失敗；`grep -rnE '\$0\.date = \.constant\(TestEnvironment\.fixedNow\)|\$0\.calendar = TestEnvironment\.fixedCalendar' apps/ios/BuyLedgerTests/Features/App` 沒有輸出。

- [x] 2.3 [after: 1.1] (真依賴：同 2.1) `Features/Campaigns/` 的開團測試改用 trait：
  - 盤點的 16 個型別標 `@Suite`，其餘部分需要的標在各 `@Test`；只注入 `fixedCalendar` 的 9 個測試與只注入 `fixedNow` 的 `CampaignFeatureWriteFailuresTests`、`CampaignFeatureWritesTests` 各 1 個改 trait 後單獨實跑。
  - `CampaignListFeatureDateContextTests.task_已載入時再次執行…` 只改 `firstWeekday`，在 trait 之下只覆寫 `calendar`；`CampaignLoadFeatureAutoCloseTests.campaignsResponse_注入時區後…`、`CampaignLoadFeatureDatesTests.loadRequested_注入時區後…` 換時區，覆寫 `calendar` 時同時覆寫 `timeZone`；`CampaignWritesFeatureSettleTests` 的自訂時間維持自己的 `withDependencies`、不標 trait。
  - `CampaignIntegrationTests` 等注入後以字面值算預期值的改引用 `TestEnvironment.fixedNow`。
  - 驗證：實作者內容審查；主對話建置並跑 `Campaign` 開頭的全部測試類別，0 失敗；固定環境重寫的 `grep` 同 2.2 於本資料夾沒有輸出。

- [x] 2.4 [after: 1.1] (真依賴：同 2.1) 訂單清單、篩選與類別選擇的測試改用 trait：範圍是 `Features/Orders/` 中檔名以 `OrderList`、`OrderFilter`、`OrderCategory`、`OrderDateSection`、`OrdersLoad`、`OrdersSearch` 開頭的檔與 `Support/OrderListFeatureTestSupport.swift`。盤點的 `@Suite` 型別 (`OrderCategoryPickerFeature{Dismissal, Search, Selection}Tests`、`OrderFilterFeature{Clear, (本體)}Tests`、`OrderListFeature{CategoryPickerApply, CategoryPickerRoot, CategoryPicker, ClearFilters, FilterPending, FilterSheet, Filters}Tests`、`OrdersLoadFeature{Requests, (本體)}Tests`、`OrdersSearchCancellationTests`) 標 `@Suite`，`OrdersLoadStateTests` 等只有部分需要的標在各 `@Test`；`OrderListFeatureDatesTests` 的自訂時間在 trait 之下只覆寫 `date`。驗證：實作者內容審查；主對話建置並跑範圍內檔案對應的全部測試類別，0 失敗；固定環境重寫的 `grep` 同 2.2 於範圍內的檔沒有輸出。

- [x] 2.5 [after: 1.1] (真依賴：同 2.1) 訂單編輯、草稿、合併、寫入與詳情的測試改用 trait：
  - 範圍是 `Features/Orders/` 中檔名以 `OrderEdit`、`OrderDraft`、`OrderMerge`、`OrderWrites`、`OrderDetail` 開頭的檔。
  - 盤點的 `@Suite` 型別 (`OrderEditCampaignOptionsTests`、`OrderEditFeatureCategoriesTests`、`OrderEditPickersFeatureTests`、`OrderWritesFeature{Create, Merge}Tests`) 標 `@Suite`，`OrderEditFeatureCampaignsTests`、`OrderEditFeatureReconciliationTests`、`OrderEditOptionsTests`、`OrderMergeFeatureTests` 等只有部分需要的標在各 `@Test`；`OrderMergeFeatureTests` 的自訂時間在 trait 之下只覆寫 `date`。
  - `OrderEditFeatureDatesTests` 的 4 個測試都只注入自訂時間，不標 trait、維持自己的 `withDependencies`；依 design「部分注入與自訂時間的處理」，它引用 `fixedNow` 的 5 處改成字面值：3 處 `addingTimeInterval(37)` 改 `Date(timeIntervalSince1970: 1_777_507_237)`、`injectedNow` 的 `addingTimeInterval(42)` 改 `1_777_507_242`、`currentDate: TestEnvironment.fixedNow` 改 `1_777_507_200`；改完 `grep -n 'TestEnvironment' apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeatureDatesTests.swift` 沒有輸出。
  - 驗證：實作者內容審查；主對話建置並跑範圍內檔案對應的全部測試類別，0 失敗；固定環境重寫的 `grep` 同 2.2 於範圍內的檔沒有輸出。

- [x] 2.6 [after: 1.1] (真依賴：同 2.1) 訂單容器、呈現與 Service 測試改用 trait：
  - 範圍是 `Features/Orders/` 中 2.4、2.5 以外的檔、`Support/OrdersFeatureTestSupport.swift`、`Support/OrdersPresentationFeatureTestSupport.swift`。
  - 盤點的 13 個 `OrdersFeature*Tests` 與 `OrdersPresentationFeatureDelegateTests` 標 `@Suite`，`OrdersFeatureDetailTests` (21／30)、`OrdersFeatureDateRefreshTests`、`OrdersFeatureFormPrefillTests`、`OrdersFeatureListEntryTests`、`OrdersFeatureMergeCandidatesTests` 等標在各 `@Test`；`OrdersFeatureDetailTests`、`OrdersFeatureFilterPathTests`、`OrdersFeatureMergeTimingTests` 的 `makeStore` 刪掉固定時間與行事曆兩行，其他覆寫保留。
  - 依 design「第二個固定時間保留」：`OrdersFeatureTestSupport.calendar` 刪除；`OrdersFeatureFormPrefillTests.makeStore` 在 trait 之下只覆寫 `date` 為 `OrdersFeatureTestSupport.now` (它注入的 `calendar` 只是別名，刪除)；`OrdersFeatureListRequestsTests.list_清單尚無日期脈絡…` (UTC-7) 同時覆寫 `calendar` 與 `timeZone`。沒有注入的 `OrdersFeatureRequest{Outcome, Presentation, Requirements}Tests` 對 `OrdersFeatureTestSupport.calendar` 的引用改成 `TestEnvironment.fixedCalendar()`，讓刪除別名後能編譯；這仍屬借用，由 06 寫回，`OrdersFeatureTestSupport.now` 的引用不動。
  - 驗證：實作者內容審查；主對話建置並跑範圍內的單元測試類別，0 失敗；`grep -rn 'OrdersFeatureTestSupport\.calendar' apps/ios/BuyLedgerTests` 沒有輸出，固定環境重寫的 `grep` 同 2.2 於範圍內的檔沒有輸出。

- [x] 2.7 [after: 1.1] (真依賴：同 2.1) 其餘資料夾改用 trait：
  - `LookupCatalogFeature{Additions, (本體)}Tests`、`PaymentMethodCorrectionFeature{Confirmation, (本體)}Tests` (經 `PaymentMethodCorrectionFeatureTestSupport.makeStore` 注入)、`MoreFeature{Relays, ToolLoadCancellation}Tests`、`ExchangeRateServiceTests`、`DashboardFeatureDateContextTests`、`Guards/ServiceTestValueStrictnessTests` 標 `@Suite`；`CurrencyMetadataServicePreviewTests`、`DashboardFeatureTests`、`InsightsFeatureTests` 只有部分需要的標在各 `@Test`。
  - `ExchangeRateServiceTests.makeService` 與 `CurrencyMetadataServicePreviewTests` 原本只注入 `date`，改 trait 後單獨實跑；`CurrencyMetadataServiceTestSupport.makeService(now:)` 的自訂時間維持自己的 `withDependencies`；`DashboardFeatureDateContextTests` 的自訂時間在 trait 之下只覆寫 `date`。
  - Dashboard、Insights 注入後以字面值算預期值的改引用 `TestEnvironment.fixedNow`。
  - 驗證：實作者內容審查；主對話建置並跑範圍內資料夾的全部測試類別與 `ServiceTestValueStrictnessTests`，0 失敗；固定環境重寫的 `grep` 同 2.2 於範圍內的檔沒有輸出。

- 第 2 節紀錄 (2026-11-27)：
  - 實作分工：2.1、2.2、2.4 由 t8 (claude-haiku-max-impl) 實作；2.3、2.5、2.6 由 t16 (claude-sonnet-xhigh-impl) 實作；2.7 原排 t8，t16 先做完，主對話改派 t16。主對話逐 task 建置並跑範圍類別：2.1＋2.5 共 292、2.2 共 112、2.3 共 285、2.4 共 231、2.6 共 256、2.7 共 900 (1 略過)，全部 0 失敗；原本只注入一項的 19 個測試另以方法層 selector 單獨跑，全過。
  - 主對話代定：`@Suite(.fixedDateEnvironment)` 放在 `@MainActor` 之下、`struct` 正上方；拿掉注入後只剩一個 `TestStore` 組裝敘述的 helper (`CampaignIntegrationNavigationTests.makeDeepLinkStore`、`OrdersFeatureDetailTests.makeStore`、`OrdersFeatureFilterPathTests.makeStore`、`RootFeatureDeepLinksTests.makeCampaignDeepLinkStore` 的覆寫區塊) 依 kit「受測物件預設在 Given 直接建立」寫回呼叫端。
  - 2.2 與原文差異：`RootFeatureForegroundTests.appLock_跨午夜…` 同時換時間 (`nextDay`) 與 `firstWeekday`，在 trait 之下覆寫 `date` 與 `calendar` 兩項 (原文只寫 `calendar`，換時間是測試情境本身)；5 處別名的 `let calendar` 仍當資料使用 (算 `dateContext` 等)，只刪 `$0.calendar = calendar` 注入行、保留 `let`。
  - 完成後 `$0.calendar = calendar` 剩 5 處，都不是 `fixedCalendar()` 的未修改別名：`RootFeatureForegroundTests`、`CampaignListFeatureDateContextTests` 改 `firstWeekday`；`CampaignLoadFeatureAutoCloseTests`、`CampaignLoadFeatureDatesTests`、`OrdersFeatureListRequestsTests` 換時區並同時覆寫 `timeZone`。

## 3. 收尾

- [x] 3.1 [after: 2.1] (真依賴：`withFixedNow` 只剩 snapshot 使用) 刪除舊入口並縮小 snapshot 的 trait 範圍：
  - `TestEnvironment` 刪除 `withFixedNow(_:)`，成員符合 design Implementation Contract。
  - 依 design「Snapshot 先整型別標 trait，再試著縮小」，對只用 `EmptyReducer` 的候選型別逐一拿掉 trait，連跑兩次都通過才保留拿掉的結果，否則恢復；結果逐型別記進本任務紀錄。
  - 驗證：實作者內容審查；主對話建置並跑 `SnapshotTests/` 全部類別 (不重錄)，0 失敗；`grep -rn 'withFixedNow' apps/ios/BuyLedgerTests` 沒有輸出。
  - 紀錄 (2026-11-27，實作 t8，主對話驗證)：候選依「所有 `Store` 都用 `EmptyReducer` 或沒有 `Store`」選出 8 型別，拿掉 trait 後 iPhone 17 連跑兩次 `SnapshotTests/` 18 類別都是 93 過、0 失敗，8 型別全部保留拿掉的結果：`SnapshotCampaignDetailTests`、`SnapshotCampaignsTests`、`SnapshotCustomersTests`、`SnapshotLookupsTests`、`SnapshotMoreTests`、`SnapshotOrderCategoryGridTests`、`SnapshotOrderMergeTests`、`SnapshotPaymentMethodManagementTests`。其餘 10 型別有真實 reducer (`DashboardFeature`、`InsightsFeature`、`OrdersFeature`、`OrderEditFeature`、`QuoteFeature` 等)，維持 `@Suite`。

- [x] 3.2 [after: 3.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7] (真依賴：文件要描述完成後的現況) 依根目錄 `CLAUDE.md` 的文件同步鐵則同步文件，讓文件只描述 trait 寫法：
  - `apps/ios/CLAUDE.md`「測試的相依」的固定時間一條改寫成 `TestEnvironment.fixDateEnvironment` 經自寫 trait `.fixedDateEnvironment` 注入 (單一測試換時間或時區的覆寫規則見 kit `tca-architecture.md` 測試一節，文件不重述)，理由寫「沒有固定時區時同一時間在不同機器會落在不同日期」；依注入時區格式化的例外保留。
  - `apps/ios/CLAUDE.md` 新增 gotcha：測試 target 不連結 `DependenciesTestSupport`，理由是 Xcode 會把 `Dependencies` 靜態併進測試 bundle、與 App 的動態 framework 重複，trait 與測試碼直接呼叫的 `withDependencies` 都會失效；判斷方式是測試 log 出現 `Class _TtC12Dependencies… is implemented in both`。
  - `.claude/rules/ios-unit-tests.md` 的 Snapshot 測試段落改成 trait 寫法，並補「需要固定環境」的判斷規則 (design「trait 的標註範圍」)，讓新測試照規則決定標在 `@Suite` 或 `@Test`。
  - `apps/ios/README.md` 測試目錄的 `Support/` 說明改成 `TestEnvironment`、`TestErrors`、`FixedDateEnvironmentTrait`，測試說明中的 `withFixedNow` 改成 trait 寫法。
  - 根目錄 `CLAUDE.md` 的 commit 範例是格式範例，保留不改。
  - 驗證：主對話內容審閱，逐列比對 `git status --short`，結論記進本任務紀錄 (「有影響，已同步」或「確認無文件影響」)；design Implementation Contract 第一條的 `grep` 沒有輸出。
  - 紀錄 (2026-11-27，主對話)：結論「有影響，已同步」。逐列比對 `git status --short` 對照根目錄 `CLAUDE.md` 文件同步表：
    - 新的 gotcha (不連結 `DependenciesTestSupport`) → `apps/ios/CLAUDE.md`「測試的相依」新增一條；固定時間一條改成 trait 寫法。
    - 改變既有規則 (`withFixedNow`) → `.claude/rules/ios-unit-tests.md` 的 Snapshot 段落改寫，「依賴與替身」補 trait 標註範圍的判斷規則；`apps/ios/README.md` 的 Troubleshooting 改寫。
    - 目錄結構 (`Support/` 新增 `TestEnvironment`、`FixedDateEnvironmentTrait`、`TestErrors`) → `apps/ios/README.md` 專案結構的 `Support/` 說明。
    - 技術棧與套件連結沒有變動 (不連結 `DependenciesTestSupport`)，README 技術棧不改。
    - 根目錄 `CLAUDE.md` 與 `AGENTS.md` 的 commit 範例提到 `TestDependencies.fixedNow`，是格式範例，保留。
    - `grep -rnE 'TestDependencies|withFixedNow' apps/ios/BuyLedgerTests apps/ios/CLAUDE.md apps/ios/README.md .claude/rules` 沒有輸出。

- [x] 3.3 [after: 3.2, 4.1] (真依賴：審查要涵蓋 4.1 的最終寫法) 審查：t17、t1p 唯讀審查第 1 至 4 節的 diff (t17 審固定環境判斷與文件、t1p 審整檔對齊與對 06 的影響)，並各自做逐檔逐條的 style 閘門；主對話同時審查架構、正確性與測試，並確認沒有做依 design「拆成三個依序的 change」屬 06、07 的項目。驗證：審查結論與處理記進本任務紀錄，必修項目全部修正並經複核沒有必修。
  - 紀錄 (2026-11-27)：審查者 t17 (opus-xhigh-reviewer 終端，固定環境判斷、文件、Contract，style 閘門 84 檔)、t1p (fable-arch-reviewer 終端，整檔對齊、helper 判斷、對 06／07 的影響，style 閘門 63 檔；閱讀檢查交唯讀子代理、逐條開檔核對)；審查前後比對檔案雜湊，審查者沒有改檔。主對話以腳本比對全部 147 個非機械修改檔的刪除與新增行，確認只刪了固定環境注入、空的 `withDependencies:`、`withFixedNow` 包覆、同值字面值與寫回的 helper，沒有誤刪其他覆寫。
    - 第 1 輪：t17 必修 6 (拿掉包覆或改名縮短後可合回一行卻仍拆行 6 處、`makeCampaignDeepLinkStore` 說明過時、`SnapshotOrdersBaselineTests` 檔尾多一個空行)、建議 6；t1p 必修 6 (`makeCampaignDeepLinkStore` 該寫回、`OrdersFeatureFormPrefillTests` 的 `@MainActor` 範圍、`changedFlagScenarios` 缺 `private`、`OrdersFeatureDetailTests` 預期值讀自 store、「四種主檔」名稱不實、29 條摘要複述名稱)、建議 5、待裁決 6。第 1 輪期間使用者決定改用 kit 8.3.0 的 `DependenciesTrait`，新增 4.1 並排在修正之前。
    - 修正：t8 做 t17 必修 1–6 與 t1p 必修 1；t16 做 t1p 必修 2–6、建議 1–5；t17 建議 8 由 4.1 的樣板取代，建議 9、10 併入 4.1，建議 11、12 與 4.1 的文件由主對話改。測試名稱情境／預期段夾英文的 39 個依使用者既有裁決「改到的測試檔現在改名」改成正體中文 (`path` → 路徑、`action` → 動作、`refresh委派` → 刷新委派、`task` → 工作)，`OrdersFeatureWriteOutcomeTests` 等本 change 沒有非機械修改的檔不動；改名後全庫與文件沒有舊名引用 (openspec archive 除外)。
    - 待裁決 (主對話代定)：A 保留 Campaign 整合測試 12 處 Given 資料引用 `fixedNow` (決定「今天／本月」歸屬，與注入時間同值是測試前提，符合 design「必須同值的字面值改引用 fixedNow」)；B 保留兩個自己覆寫三項的參數化測試在 `@Suite` 之下；D 預期 State 由含推導的正式初始化器建立 (`OrderMergeFeature.State(primary:orders:dateContext:)` 等) 要改正式程式碼才能寫成字面值，本 change 不改正式程式碼、Then 已有字面值斷言，不處理；E、F 既有寫法，不處理。
    - 屬 06 的項目只做了 `CampaignIntegrationNavigationTests.receiveReceiptToggle` 由 `private static` 改 instance (整檔對齊時一併做)，06 的 static helper 數字隨之由 41 變 39；07 的項目沒有做。
    - 第 2 輪複核：t17、t1p 都沒有必修；t17 建議 2 項 (文件重述 kit 的句子) 由主對話精簡，t1p 轉交的 `RootFeatureLoadCancellationTests` 名稱夾 `task` 由 t8 改名。每輪修正後主對話跑完整單元測試，都是 2372 過、0 失敗、1 略過。
    - 給 06 的 1.1 重新盤點 (t1p 實測)：日期脈絡建構由約 27 處變 61 處 (三行以上重複 528 → 543 處、133 → 141 檔，增加的都在 `CampaignDateContext`、`InsightsDateContext`、`DashboardDateContext`)；直接被 instance 呼叫的 static helper 41 → 39 (06 tasks 2.3 的 10 個 → 8 個)；`SnapshotCampaignDetailTests`、`SnapshotCampaignsTests`、`SnapshotOrderMergeTests` 沒有 trait 卻引用 `TestEnvironment`，屬借用 (06 的 2.7 要點名)；盤點腳本要認 `.dependencies(TestEnvironment.fixDateEnvironment)` 與剩下的覆寫 (`$0.date` 25、`$0.calendar` 5、`$0.timeZone` 3)，並排除 `Support/DependenciesTrait.swift`；06 的 2.8 宜寫明 `Support/DependenciesTrait.swift` 與 `Support/TestErrors.swift` 不動。

- [x] 3.4 [after: 3.3] 完整回歸：主對話在 iPhone 17 跑完整單元測試 (含 snapshot，不重錄)。驗證：通過、失敗、略過數與 1.1 記下的基準相同，沒有新的 snapshot 差異；design Implementation Contract 的 `grep` 條件全部成立。
  - 紀錄 (2026-11-27，主對話)：1.1 開工前基準為 iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 共 2376 條：2372 過、0 失敗、1 略過、3 預期失敗。3.3 完成後完整回歸同樣 2376 條：2372 過、0 失敗、1 略過、3 預期失敗 (result bundle 的 `devicesAndConfigurations` 確認是同一台)，snapshot 沒有新的 baseline 差異、`__Snapshots__/` 沒有變動。Implementation Contract：`TestDependencies`／`withFixedNow` 0 處；部分重寫 0 處，`$0.calendar = calendar` 5 處都不是別名；`TestEnvironment` 只有 `fixedNow`、`fixedCalendar()`、`fixDateEnvironment(_:)`、`makeUTCCalendar()`，`TestErrors` 只有 `makeUnderlyingError(message:)`；`DependenciesTrait` 與 kit 樣板相同；`import DependenciesTestSupport`、專案檔連結、`fixedDateEnvironment` 都是 0；log 沒有 `Dependencies` 重複類別；正式程式碼、UI 測試 target、AccessibilityIDs 與專案檔沒有改動。

## 4. 對齊 kit 8.3.0

- [x] 4.1 [after: 3.2] (真依賴：改寫 1.1、第 2 節、3.1 與 3.2 完成後的檔與文件) 依 design「自寫 trait，不連結 DependenciesTestSupport」的 kit 8.3.0 寫法，取代 1.1 的 `FixedDateEnvironmentTrait`：
  - `Support/FixedDateEnvironmentTrait.swift` 以 `mv` 改名為 `Support/DependenciesTrait.swift`，內容改成通用的 `struct DependenciesTrait: TestTrait` (Properties 區 `@TaskLocal static var isRoot = true`、`let updateValues: @Sendable (inout DependencyValues) async throws -> Void`；`// MARK: - SuiteTrait` 的 `isRecursive`；`// MARK: - TestScoping` 的 `provideScope` 含根層 `$0 = DependencyValues()` 隔離與 `@concurrent` 參數；`// MARK: - Convenience` 的 `extension Trait where Self == DependenciesTrait` 的 `static func dependencies(_:)`)，每個成員 `///`，檔頭第 2 行 `DependenciesTrait.swift`、第 3 行 `BuyLedgerTests`。
  - 全部測試檔的 `.fixedDateEnvironment` 機械替換成 `.dependencies(TestEnvironment.fixDateEnvironment)`；替換後超過 100 字元的 attribute 依 `formatting.md` 斷行。`Support/TestEnvironment.swift` 中 `fixDateEnvironment` 的 `- Note:` 改成新用法。
  - 文件：3.2 改過的 `apps/ios/CLAUDE.md`「測試的相依」、`.claude/rules/ios-unit-tests.md`、`apps/ios/README.md` 改成 `DependenciesTrait` 與 `.dependencies(TestEnvironment.fixDateEnvironment)` 的寫法；根層隔離的規則見 kit `tca-architecture.md` 測試一節的例外，文件不重述。
  - 驗證：實作者內容審查；主對話建置並跑試點 `InsightsFeatureDateContextTests` 與 `OrderServiceReadsTests`，0 失敗、log 沒有 `Class _TtC12Dependencies… is implemented in both`；變異驗證：暫時拿掉試點的 `@Suite(.dependencies(TestEnvironment.fixDateEnvironment))`，2 條失敗後還原並重跑通過；再跑第 2 節各 task 列過的全部類別與 `SnapshotTests/` 全部類別 (不重錄)，0 失敗；`grep -rnE 'fixedDateEnvironment|FixedDateEnvironmentTrait' apps/ios .claude/rules` 沒有輸出；kit 8.3.0 樣板已發布時逐行對照 `assets/templates/tca/DependenciesTrait.swift`，未發布時在本任務紀錄寫明。
  - 紀錄 (2026-11-27，實作 t16，主對話驗證)：kit 8.3.0 已發布 (`6c71f8b`)，`Support/DependenciesTrait.swift` 與樣板替換佔位符後逐行相同 (`diff` 沒有輸出)；`.fixedDateEnvironment` 機械替換 195 處、1 處依行寬斷行 (`OrderFilterFeatureCategoriesTests` 的 `@Test(arguments:)`)。試點與 `OrderServiceReadsTests` 8 條全過、log 沒有重複類別；變異驗證拿掉試點 trait 後 2 條失敗、還原後通過；iPhone 17 完整單元測試 2372 過、0 失敗、1 略過，與 1.1 基準相同，根層隔離沒有讓任何測試失敗。文件 (`apps/ios/CLAUDE.md`、`.claude/rules/ios-unit-tests.md`、`apps/ios/README.md`) 由主對話改成新寫法，`apps/ios/CLAUDE.md` 只留「本專案屬於 kit 例外」的事實，並存與根層隔離的規則見 kit。
