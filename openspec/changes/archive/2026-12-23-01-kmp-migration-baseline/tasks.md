KMP 遷移 15 個 change 的第一個 (Phase 0)，對應表見 design「Context」。本 change 的 production 改動只有 Swift 公式的捨入、主檔表單輸入費率的捨入、報價與匯率頁的外幣換算、匯率的讀取、月目標進度與排序規則 (design「Swift 公式在錄製前明訂捨入」、「月目標進度以十進位計算後捨去小數」、「同分項目以名稱排序」、「讀取順序在日期相同時依編號」)，不出 TestFlight build，改動隨 Phase 1 的 2.6.0 出貨。

**task 數超過 15 個的理由**：共 33 個。審查後由使用者決定的三項公式修正 (2026-12-23) 加入 2.6 至 2.9，第二次審查的發現加入 2.10 至 2.12 與 5.7，第三次審查的發現加入 2.13。架構審查 (2026-12-22) 後加入公式捨入 (2 個)、同分排序、月目標進度與讀取順序 (各 1 個，使用者決定)、還原演練、發版腳本與 `decimal-arithmetic`、`campaign-auto-close` 兩個主題；它們都要在 Phase 1 之前完成 (公式與排序必須在錄 fixture 之前改完，發版腳本必須在第一個 Kotlin build 之前)，另拆 change 只會多一次 PR 與 archive，所以不拆。

**分工** (依全域規則由主對話實作；審查者在開工時依當下環境挑選)：

- 實作者：主對話。
- 審查者：在 Herdr 內 (`HC_TERMINAL_ID` 有值) 先 `hc ls`，有標示為審查用的終端就派它；不在 Herdr 或沒有審查終端時，派 `opus-xhigh-reviewer` 子代理執行 `/code-review` 並逐檔逐條做 style 閘門、`fable-arch-reviewer` 子代理審架構 (本 change 訂出兩個平台都會讀的 fixture 格式，符合架構審查條件)。主對話同時自行審查，紀錄寫明審查者來源。
- 代選決定：全部寫進本目錄的 `decisions.md` (項目、決定、理由、替代或更佳做法、證據)，不散在各 task。
- 平行組 (改的檔案不重疊，可以平行；守門測試執行時會讀原始碼，主對話跑測試期間不改檔)：
  - 組 A：2.1 (`Core/Domain/LedgerOrder.swift` 與合併相關測試)、2.2 (`Core/Extensions/Decimal+Extensions.swift`、`OrderSummary.swift`、`CampaignSummary.swift`、`DashboardStats.swift`、`InsightsStats.swift` 與其測試)，兩者之間不重疊；2.3 (`Features/Customers/Presentation/Root/CustomerRow.swift`、`InsightsStats.swift` 與其測試) 與 2.2 同改 `InsightsStats.swift`，排在 2.2 之後；2.4 與 2.5 都改 `DashboardStats.swift`，依序排在 2.2 之後，2.5 另改 `OrderService.swift`、`CampaignService.swift`、`OrderDateSection.swift`、`CampaignWritesFeature.swift` 與新的比較函式檔。2.3 與 2.4 不重疊，可以平行。
  - 組 B：3.x (`apps/ios/BuyLedgerTests/Parity/` 與 `shared/fixtures/parity/`)；3.1 可與組 A 平行，3.2 起要等組 A。
  - 組 C：4.1 (`apps/ios/scripts/legacy-store-audit.sh`)。
  - 組 D：5.1、5.4 (`README.md`、`CLAUDE.md`、`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`.claude/rules/ios-data-layer.md`)；4.2 也寫 `apps/ios/README.md`，排在 5.1 之後。
  - 組 E：5.5 (`apps/ios/scripts/upload-testflight.sh`)。
- 測試命名：單元測試依 `<方法>_<情境>_<預期>`，Given／When／Then，預期值寫字面值。

## 1. 開工與分支

- [x] 1.1 依 design「分支與 PR 流程」建立遷移分支，讓 spec「Migration work flows through one feature branch and per-phase branches」從第一個 change 起成立：先把 `.git/spectra-app/` 內暫存的 15 個 change 複製一份到使用者指定、repo 以外且有備份的位置 (design Risks 的暫存風險)；確認 main 乾淨且包含本 change 的提交前提 (`git status --short` 為空、`git log -1` 記錄 commit)；在使用者明確授權後，以 `git checkout -b features/kmp-3.0.0` 自 main 切出 feature branch，再以 `git checkout -b kmp/phase-0-baseline` 自 feature branch 切出 phase branch，之後以 `spectra unpark 01-kmp-migration-baseline` 取回本 change。驗證：備份位置的檔案數與 `.git/spectra-app/changes/` 相同；`git branch --show-current` 為 `kmp/phase-0-baseline`，`git merge-base features/kmp-3.0.0 main` 等於切出時的 main commit，`spectra list` 列出本 change。

## 2. Swift 公式的捨入

- [x] 2.1 [after: 1.1] (要在 phase branch 上改) 依 design「Swift 公式在錄製前明訂捨入」改 `LedgerOrder.mergedValue`：比例費用的加權值乘 100 後經 `OrderFeeEntry.replacingValue(withPercentage:)` 捨入，再 `clampedToValidRange()`，讓 spec「Merged draft prefill rules」(MODIFIED) 成立。先以 `grep -rn "mergedValue\|merged(with" apps/ios/BuyLedgerTests` 找出斷言舊合併費率的測試 (至少 `LedgerOrderMergeTests`、`OrderServiceMergeTests`)，依新規則更新期望值。驗證：新增測試斷言 P 1000 × 0.05 與 S 2000 × 0.03 合併得費率 `0.0367`、以 `roundDown` 算出的費用為 110，以及規格範例表的 `0.0467`、`0.0067`、`0.018`，另斷言 P 10,000,001 × 0.0366 與 S 9,999,999 × 0.0367 合併得 `0.0366` (先捨入到 10 位再換百分比的寫法會得到 `0.0367`)；只跑合併相關類別 0 失敗且執行數大於 0；紀錄列出每個改動期望值的新舊值。
- [x] 2.2 [after: 1.1] (要在 phase branch 上改) 在 `Decimal+Extensions` 新增比例捨入 (小數 10 位、`.plain`)，套用到 `OrderSummary.margin`、`CampaignSummary.margin`、`DashboardStats` 月合計的 `margin`、`DashboardStats.ratio(current:previous:)` 與 `InsightsStats.trendRatio`，讓 spec「Margin ratios are rounded to ten decimal places」與「Period-over-period ratios are rounded to ten decimal places」成立；零營收的毛利率維持 `0`、上期為 0 的成長率維持 `nil`。驗證：新增測試斷言獲利 137、營收 1290 的毛利率為 `0.1062015504`，上期 300、本期 100 的成長率為 `-0.6666666667`，報價的預估毛利率由捨入後的毛利率乘 100；`OrderCalculationTests`、`CampaignSummaryTests`、`DashboardStatsComparisonTests`、`InsightsStatsTests`、`QuoteFeaturePricingTests`、`OrderMarginFormatStyleTests` 0 失敗；紀錄列出改動的期望值。
- [x] 2.3 [after: 2.2] (與 2.2 同改 `InsightsStats.swift`) 依 design「同分項目以名稱排序」改 `CustomerRow.aggregate` 與 `InsightsStats.categoryBreakdown`：金額相同時依 `LookupNameOrdering.areInIncreasingOrder` 比較名稱，仍相同時依名稱的 Unicode 純量值，讓 spec「Customers screen aggregates orders into per-customer summaries」(MODIFIED) 與「The category breakdown is ranked by profit with ties ordered by name」成立。驗證：新增測試斷言消費總額相同的 `Bob`、`Amy` 與較高的 `Cara` 依序為 `Cara`、`Amy`、`Bob`，獲利相同的類別 `Item 10`、`Item 2` 與較高的 `snacks` 依序為 `snacks`、`Item 2`、`Item 10`，同一組輸入重算 20 次順序不變；`CustomerRowTests` 與 `InsightsStatsTests` 0 失敗且執行數大於 0。
- [x] 2.4 [after: 2.2] (與 2.2 同改 `DashboardStats.swift`) 依 design「月目標進度以十進位計算後捨去小數」在 `DashboardStats` 新增整數 `goalPercent`，`GoalProgressFormatStyle` 的輸入改為整數百分比，`DashboardHeroCard` 的文字改用它，`goalProgress` 只留給長條寬度，讓 spec「The monthly goal percentage is computed exactly and truncated」成立。驗證：`DashboardStatsProgressTests` 新增規格範例表的六列與 2,900／10,000 → 29；`GoalProgressFormatStyleTests` 改以整數輸入，「進度接近一、截斷不進位」的案例移到 `DashboardStatsProgressTests` 以 999／1,000 斷言 99；兩個類別與 `DashboardFeatureScreenStateTests` 0 失敗且執行數大於 0；含 hero 卡的快照測試 0 失敗，有差異時逐張核對只有百分比改變且符合新規則，才重錄並在紀錄列出。
- [x] 2.5 [after: 2.4] (與 2.4 同改 `DashboardStats.swift`) 依 design「讀取順序在日期相同時依編號」在 `OrderService.fetchOrders` 與 `CampaignService.fetchCampaigns` 加第二排序鍵 (`SortDescriptor(\.id, comparator: .lexical)`)，在 `Core/Domain` 加共用的比較函式並用在 `OrderDateSection.group`、`DashboardStats.recentOrders` 與 `CampaignWritesFeature` 儲存後的排序，讓 spec「Orders and campaigns with equal dates are read in identifier order」成立；`CampaignListFeature` 依名稱排列同日期開團的規則不動。驗證：以真的 SwiftData 容器新增測試，同一日期、編號 `b`、`A`、`a10`、`a2` 的訂單讀出順序為 `A`、`a10`、`a2`、`b`，開團同樣 (SwiftData 轉出的 SQL 不是位元組順序時依 design 改在讀出後排序)；記憶體內三處各有一個同日期的測試；`OrderServiceMergeTests`、`CampaignServiceTests`、`CampaignWritesFeatureSaveTests`、`CampaignListFeatureDateSectionOrderingTests`、`OrderListFeatureDatesTests`、`DashboardStatsProgressTests` 0 失敗且執行數大於 0。
- [x] 2.6 [after: 2.1] (與 2.1 同改 `LedgerOrder.swift`) 依 design「Swift 公式在錄製前明訂捨入」改 `LedgerOrder.mergedValue`：兩筆費率相同，或只有一筆的基準金額不是 0 時沿用該費率，不加權也不捨入，讓 spec「Merged draft prefill rules」的情境「Merging two orders with the same rate keeps the fee」成立。驗證：`LedgerOrderMergeTests` 先失敗再通過：3.666% 與 3.666% (收款 12,000 與 8,000) 合併得 `0.03666`、費用 `733.2`；只有主訂單或只有副訂單有基準金額時沿用該筆的 `0.03666`；`OrderServiceMergeTests` 0 失敗。
- [x] 2.7 [after: 2.6] (與 2.6 共用百分比捨入函式) 依同一節讓費用項目表單與訂單來源表單的費率捨入到百分比兩位，既有且未改動的費率維持原值，讓 spec「Rates saved from the lookup editors keep two percentage decimals」成立。驗證：`FeeItemEditFormFeatureTests` 與 `OrderSourceEditFormFeatureTests` 先失敗再通過規格的四個情境；兩個管理 Feature 的測試 0 失敗。
- [x] 2.8 [after: 2.2] (與 2.2 同改 `OrderSummary.swift`) 依同一節把報價的外幣換算改成金額除以匯率，國外刷卡支付金額先相加再除一次，讓 spec「Quote amounts are converted by one division」成立。驗證：`FxRateSnapshotTests` 與 `QuoteFeaturePricingTests` 先失敗再通過規格的三個情境；`QuoteFeatureTests`、`OrderCalculationTests` 0 失敗。
- [x] 2.9 [after: 2.6, 2.7, 2.8] (公式改完才重錄) 對照檔新增同費率合併、整數換算與「相加才是整數」的案例並重錄，位數上限改為小數 5 位，更新 `shared/fixtures/parity/README.md`。驗證：重錄前後逐欄比對，只有 `quote-pricing` 的「捨去」案例與新增的案例改變，其餘主題的既有案例不變；`ParityFixtureTests` 與 `ParityInputRulesTests` 0 失敗。
- [x] 2.10 [after: 2.7, 2.8] (與 2.7 同改訂單來源表單；2.8 的換算要用精確的匯率) 依 design「Swift 公式在錄製前明訂捨入」讓匯率從回應的文字直接解成 `Decimal`，訂單來源只改選付款方式時底下的費率維持原值，讓 spec「Quote amounts are converted by one division」與「Rates saved from the lookup editors keep two percentage decimals」的新增情境成立。驗證：`ExchangeRateServiceTests` 與 `OrderSourceEditFormFeatureTests` 先失敗再通過：回應的 `4.7123` 讀成 `4.7123`；改選付款方式後既有的 `0.03666` 不變；`OrderSourceManagementFeatureTests`、`FeeItemEditFormFeatureTests` 0 失敗。
- [x] 2.11 [after: 2.10] (報價的期望值要以精確的匯率計算) 依同一節讓費用取整前先捨入到小數 10 位，讓 spec「A fee entry's amount follows its calculation, base and rounding」(MODIFIED) 成立。驗證：`OrderFeeEntryAmountTests` 與 `QuoteFeaturePricingTests` 先失敗再通過：15,708 日圓以 4.7124 換算、1.5% 捨去的費用為 50 元；對照檔新增同一案例並重錄，既有案例不變；`ParityFixtureTests` 0 失敗。
- [x] 2.12 [after: 2.3] (與 2.3 同改 `InsightsStats.swift`) 依 design「同分項目以名稱排序」讓分析分頁的開團毛利排行在毛利相同時依名稱、再依編號排列，讓 spec「Insights shows a per-campaign profit ranking」(MODIFIED) 成立。驗證：`InsightsStatsBreakdownTests` 先失敗再通過：毛利相同的 `Item 2` 排在 `Item 10` 之前，名稱也相同時編號依位元組順序；對照檔新增同分案例並重錄，既有案例不變。
- [x] 2.13 [after: 2.8] (用 2.8 的換算函式) 依 design「Swift 公式在錄製前明訂捨入」讓匯率頁的換算金額使用報價的換算函式，讓 spec「Quote amounts are converted by one division」的情境「The exchange rate screen converts like the quote」成立。驗證：`FxFeatureTests` 先失敗再通過：33 日圓以 4.4 換算為 7.5；來源是新台幣而沒有快照時等於輸入金額；`FxRateSnapshotTests` 0 失敗。

## 3. 公式對照 fixture

- [x] 3.1 [after: 1.1] (要在 phase branch 上改) 依 design「對照 fixture 的位置與格式」在 `apps/ios/BuyLedgerTests/Parity/` 建立測試支援：正規化十進位字串轉換與嚴格解析 (先檢查整個字串的格式，不符就失敗)、`Date` 捨去到整毫秒的 epoch 轉換 (寫法固定為 `(timeIntervalSince1970 * 1_000).rounded(.down)`)、含備註與照片代號的 `ParityOrder` 與 `LedgerOrder` 互轉、fixture 檔讀寫 (字典輸出依鍵排序)、以及錄製模式開關 (依 design「錄製與比對共用同一組測試」，先實測 `BL_RECORD_PARITY_FIXTURES` 經 `TEST_RUNNER_` 前綴或測試計畫能否傳進測試行程，不行就改用列入 `.gitignore` 的 `shared/fixtures/parity/.record` 旗標檔，把採用的方式寫進 3.6 的 README)。讓 spec「Fixtures express decimal values as canonical decimal strings」成立。驗證：`CanonicalDecimalTests` 以 spec 的範例表在 `en_US_POSIX`、`zh_Hant_TW`、`de_DE` 三個 `Locale` 下斷言輸出相同，並斷言 `1700000000123.9` 毫秒的 `Date` 轉成 `1700000000123`、從 `1700000000000` 起連續 10,000 個毫秒值來回轉換後不變、`1,5`、`12abc`、`-`、`.5`、`1e3`、前後帶空白與空字串解析失敗；`ParityOrderTests` 斷言 `LedgerOrder` 經 `ParityOrder` 來回轉換後逐欄相等 (含備註與照片)；只跑這些類別 0 失敗且執行數大於 0。
- [x] 3.2 [after: 2.1, 2.2, 2.3, 3.1] (2.1、2.2、2.3：fixture 要以捨入與同分排序後的公式錄製；3.1：用到測試支援；2.4、2.5 只影響 3.3 的主題) 錄製 `order-summary`、`fee-entry-resolution`、`revenue-attribution`、`campaign-summary` 與 `decimal-arithmetic`：以 `Core/Domain` 的 `OrderSummary`、`FeeBaseAmounts`、`OrderFeeEntryResolver`、`LedgerOrder.revenueAttributionOrders(from:)`、`isCountedInCategoryBreakdown`、`CampaignSummary` 與 2.2 的捨入函式計算。案例涵蓋 spec「Fixture cases cover the boundaries of every subject」列出的多幣別、零營收、不能整除的毛利率、無卡折抵上限、費用計算方式與基準與捨入的每種組合 (先列舉 `FeeCalculation`、`FeeRateBase`、`FeeRounding` 的 case 再組合)、合併比例費用後以每種捨入方式算 `OrderSummary`、4 位小數與 12 位整數的相加與相乘 (驗證不丟位)、合併結果與來源 (含備註四種分支與照片順序)、被取消的合併結果、頭尾空白與純空白的客戶名，以及 `campaign-summary` 的 `Item 2` 與 `Item 10` 排序；`decimal-arithmetic` 涵蓋 `2/3`、`1/6`、`137/1290` 與負數、spec「Quotients that distinguish the scale and the tie rule」的五組、`999999999999 + 0.0001` 與 `999999999999.9999 × 0.0367`、百分比捨入到兩位、正負金額的每種取整。測試支援檢查每個案例的輸入在 design 的位數上限內 (小數 4 位、整數 12 位)，超過就失敗。所有名稱只用 ASCII 英數與空白，同一案例內沒有只差大小寫的名稱。讓 spec「Parity fixtures are recorded from the current Swift implementation」對這五個主題成立 (3.3、3.4 補齊其餘主題)。驗證：錄製模式執行後產生五個 JSON 檔；比對模式的五個測試 0 失敗；`decimal-arithmetic` 的 `2/3` 為 `0.6666666667`、`7/3` 為 `2.3333333333`、`1/30` 為 `0.0333333333`、`-1/20000000000` 為 `-0.0000000001`、`12345678905/100000000000` 為 `0.1234567891`；逐檔檢視 `expected` 的金額都是正規化字串、零營收的毛利率為 `0`。
- [x] 3.3 [after: 2.4, 2.5, 3.2] (2.4、2.5：`dashboard-stats` 要以新的月目標與近期訂單順序錄製；3.2：同一組檔案，依序) 錄製 `dashboard-stats` 與 `insights-stats`：以 `DashboardStats` 與 `Features/Insights/Domain/` 的 `InsightsStats` (含趨勢、成本結構、類別、熱度圖、開團排名) 計算，輸入帶 `nowEpochMillis`、`timeZone` 與 `firstWeekday`，案例涵蓋 `Asia/Taipei` 與 `America/Los_Angeles` 兩個時區的跨月邊界、從月底往回推整月 (3 月 31 日)、在 `America/Los_Angeles` 跨過日光節約切換的 30 天區間、上月營收為 0、月目標百分比 (2,900／10,000、999／1,000、負獲利)、同日期的近期訂單、只差 `firstWeekday` 的熱度圖、頭尾空白與純空白的類別名；類別案例含獲利相同的 `Item 2` 與 `Item 10`，`expected` 依名稱排序；開團排名的案例沒有獲利相同的開團。驗證：比對模式兩個測試 0 失敗；月初 00:00 前後各一毫秒的兩個案例，`expected` 的本月與上月歸屬不同；上月營收為 0 的案例成長率為 `null`；2,900／10,000 的案例 `goalPercent` 為 `29`；只差 `firstWeekday` 的兩個案例熱度圖相同。
- [x] 3.4 [after: 3.3] (同一組檔案，依序) 錄製 `quote-pricing`、`customer-rows` 與 `campaign-auto-close`：報價經 `QuoteFeature.State` 的計算屬性 (依 design「Swift 公式在錄製前明訂捨入」，以匯率倒數換出的金額捨入到小數 4 位再寫入)、客戶列經 `CustomersFeature` 的 `CustomerRow` 推導 (只在測試內建立 State，不改 production)、自動收單經 `Campaign.evaluatingAutoClose(asOf:calendar:)`。`campaign-auto-close` 涵蓋結單日當天仍進行中、隔天 00:00 轉已收單 (兩個時區)；`customer-rows` 涵蓋全部訂單取消的客人，以及消費總額相同的 `Amy` 與 `Bob`。驗證：比對模式三個測試 0 失敗；全部取消的客人仍出現在 `expected` 且金額為 `0`；同分的兩位客人在 `expected` 依名稱排序 (`Amy` 在 `Bob` 之前)。
- [x] 3.5 [after: 3.4] (同一組檔案，依序) 讓 spec「The Swift implementation is verified against the committed fixtures」成立：比對模式同時檢查 JSON 的 `input` 與測試建構函式產生的輸入一致，失敗訊息指出主題、案例名與第一個不同的欄位。驗證 (變異驗證)：暫時把 `OrderSummary` 的成本加總少加一項，`order-summary` 對照測試失敗並指出案例與欄位；暫時拿掉 2.2 的捨入，`decimal-arithmetic` 與 `order-summary` 失敗；還原後以 `shasum` 確認檔案與改動前一致；手改 `order-summary.json` 某個案例的 `input` 金額，測試在比對輸出前失敗，還原後轉綠。
- [x] 3.6 [after: 3.5] (README 寫的是最終的指令與主題) 撰寫 `shared/fixtures/parity/README.md`：10 個主題、檔案形狀、正規化十進位字串 (含嚴格解析) 與毫秒取整規則、位數上限、名稱與同分規則、錄製與比對的執行指令 (3.1 實測可用的那一種)、Swift 公式改動時必須同一個 PR 重錄、Kotlin 端在 `04-kmp-domain-parity` 之後也讀同一份檔案。驗證：主對話內容審查，README 列出的指令實際執行一次成功。

## 4. 舊 store 盤點

- [x] 4.1 [after: 1.1] (要在 phase branch 上改) 依 design「舊 store 盤點離線執行」撰寫 `apps/ios/scripts/legacy-store-audit.sh`，讓 spec「The legacy store audit reads only a backup copy and reports no personal content」成立：以 `sqlite3 -readonly` 開啟參數給的 store，路徑含 `/Containers/Data/Application/` 時拒絕；輸出 9 個實體的筆數、`ZID` 重複數、主檔名稱完全相同與只差大小寫的組數、列舉 raw value 對不到現行 case 的筆數 (`OrderStatus`、`CampaignStatus`、`PaymentReceiptStatus`、費用的 `calculation`／`rateBase`／`rounding`／`origin`)、`OrderRecord` 的 7 個 `Decimal` 欄位與內嵌陣列欄位的 `typeof()` 分布、7 個金額欄位與費率值的小數位數分布 (費率 5 到 14 位與 15 位以上的筆數分開計)、照片張數、總位元組與單張最大位元組。先以 `sqlite3 <store> '.schema'` 讀實際欄位名，不憑推測寫死；內嵌陣列的內容以 SQLite 函式讀不到時，該項輸出「無法離線計算」。驗證：把 `SchemaMigrationTests` 建立的 V19 測試 store 複製到 scratchpad 後執行，輸出各項且以 0 結束；對含 `/Containers/Data/Application/` 的路徑執行時以非 0 結束且沒有開啟檔案；以含已知客戶姓名與備註的測試 store 執行後 `grep` 輸出找不到該姓名與備註。
- [x] 4.2 [after: 4.1, 5.1, 5.2] (4.1：用到腳本；5.1：同改 `apps/ios/README.md`；5.2：用到取出的副本) 主對話對 5.2 取出的副本執行盤點，把結論 (各表筆數、重複與異常的數量、`Decimal` 欄位的儲存型別與小數位數、照片張數與位元組，不含任何內容) 寫進 `apps/ios/README.md` 的遷移小節，並標出會影響 `06-legacy-store-import` 與 `07-shadow-dual-write` 的發現 (例如有重複的訂單編號、`Decimal` 不是 TEXT 或 BLOB、照片總量)。費率 5 到 14 位的筆數只記錄 (主檔表單手動輸入，兩端都精確)；15 位以上的筆數不為 0 時，列出筆數並問使用者是否改寫既有資料，回覆記錄為使用者決定；本 change 不改寫。驗證：README 列出每一項；腳本執行前後副本的 `shasum` 相同。

## 5. 備份、還原、發版腳本與遷移文件

- [x] 5.1 [after: 1.1] (要在 phase branch 上改) 依 design「裝置備份改用 Finder 本機備份」在 `apps/ios/README.md` 新增「KMP 遷移期間的裝置備份」小節，讓 spec「A device backup precedes every build that changes the data flow」有可照做的步驟：何時要做 (Phase 2、3、6 的第一個 build 與改動匯入、雙寫、寫回的 build；2.6.0 不需要)、Finder 未加密備份、`Manifest.db` 查詢與取檔路徑、`sqlite3 -readonly` 驗證 `Z_PRIMARYKEY`、切換 (`08`) 之後另取 `BuyLedger-shared/` 與 `BuyLedger-migration-state.json` 並驗證共用資料庫的訂單筆數與主要來源、存放位置 (repo 以外、不上傳)、遷移結束後的刪除時點、兩條還原路徑 (整機以 Finder 備份還原；以開發簽章、同 bundle id 的 build 接管 container 後替換 store)、在模擬器上以副本試跑的步驟，以及 Xcode 下載 container 對 TestFlight 安裝不可行的原因。驗證：主對話內容審查，小節的 SQL 與路徑在 5.2、5.3 實際照做。
- [x] 5.2 [after: 5.1] (照小節的步驟做) 使用者在 Mac 上用 Finder 對裝有 BuyLedger (TestFlight 版) 的 iPhone 做一份未加密本機備份；主對話依 5.1 的步驟從備份取出 `BuyLedger.store` 與 `-wal`、`-shm` 到 scratchpad，以 `sqlite3 -readonly` 開啟。驗證：`legacy-store-audit.sh` 以 0 結束且 `OrderRecord` 的筆數不為 0，紀錄寫明備份日期、取出的檔案大小與是否成功；失敗時記錄原因並改走 design 的備用做法前先問使用者。
- [x] 5.3 [after: 5.2] (用到取出的副本) 演練還原，讓 spec 的情境「Rehearsing the restore」成立：以 `git worktree add` 在 scratchpad 取出 `ios-v2.5.0` tag (不切換目前分支)，在 iPhone 17 模擬器建置並安裝 2.5.0 (422)，結束 App 後把 5.2 取出的副本 (先複製一份，原副本不動) 放進該模擬器的 App container 的 `Library/Application Support/`，再啟動。驗證：App 開啟沒有出現資料庫失敗畫面，訂單清單有資料 (以 `mobilebuildmcp` 的 `snapshot-ui` 確認，不截圖保存個資)；原副本的 `shasum` 不變；演練後刪除該模擬器上的 App 與副本，紀錄寫明步驟是否需要修正 5.1 的小節。
- [x] 5.4 [after: 1.1] (要在 phase branch 上改) 撰寫遷移規則的文件，讓 design「TestFlight build 只從 feature branch 出」、「SwiftData schema 凍結在 V19」、「階段閘門與收尾順序」與「規格是遷移規則在 repo 內的依據」落地：root `README.md` 新增「KMP 遷移 (3.0.0)」小節 (15 個 change 與階段對應、分支、版本號、收尾順序、切換後切換前的版本只有 2.7.0 能回退、指向 `kmp-migration-governance` 規格)，並把專案結構說明改成 `shared/` 已存在 (目前只有 `fixtures/`)、`apps/android` 仍保留未建立，讓 spec「Reserved future directories are documented, not stubbed」成立；root `CLAUDE.md` 加兩條硬規則 (遷移期間功能開發只進 `features/kmp-3.0.0`，TestFlight build 只從 feature branch 出；phase branch 開 PR 前由獨立子代理執行 `/code-review`，與架構有關時另由 `fable-arch-reviewer` 審查，代選決定寫進該 change 的 `decisions.md`)，讓 spec「Every pull request of a phase branch is reviewed independently before it opens」與「Decisions made on the user's behalf are recorded for later review」對後續 change 生效；`.claude/rules/ios-data-layer.md`「Schema 與遷移」加一條：遷移期間不新增 SwiftData 版本 (讓 spec「The SwiftData schema stays frozen at V19 during the shared-database migration」有對應的協作規則)，「跨檔不變式」的成長率條目補上比值捨入到小數 10 位；`apps/ios/CLAUDE.md` 的發版條目補上遷移期間腳本只在 `features/kmp-3.0.0` 執行，「已裁定的產品決策」不變 (3.0.0 仍沒有 App 內匯出)。驗證：主對話內容審查；`grep -n "kmp-migration-governance" README.md` 有結果；`ls shared` 只有 `fixtures`。
- [x] 5.5 [after: 3.6] (驗證要暫時改動 `shared/fixtures/parity/README.md`) 依 design「TestFlight build 只從 feature branch 出」改 `apps/ios/scripts/upload-testflight.sh`，讓 spec「The upload script enforces where a build comes from」成立：遷移期間目前分支不是 `features/kmp-3.0.0` 時拒絕打包；`BUILD_INPUTS` 加入 `shared`；拿掉對 `ios-v<版本>` tag 的警告，改成上傳成功後印出要打的 `ios-v<版本>-b<build 號>`。腳本先檢查 build input 再檢查分支，兩項檢查都能在 phase branch 上驗證。驗證 (都在 `kmp/phase-0-baseline` 上，不實際上傳)：先暫時改動 `shared/fixtures/parity/README.md`，腳本在打包前以非 0 結束並列出該路徑；還原後再執行，以分支檢查的訊息非 0 結束；兩次都沒有產生 archive；`shellcheck` 沒有新的警告 (沒有安裝時以 `bash -n` 檢查語法並記錄)。
- [x] 5.6 [after: 5.4] (以文件與規格的最終內容核對) 讓 spec「Distributed builds come only from the feature branch」、「Each phase starts only after its entry gate is met」、「Each phase closes in a fixed order」與「Every migration change states the data-safety condition of its phase」在後續 change 可被照做：逐一檢查 `02` 至 `15` 的 proposal 都寫了資料安全條件與回退方式、第一個 task 都是閘門核對、以 build 收尾的 change 依固定順序排 task、以 build 回退的 change 在閘門記錄回退目標的上傳日與到期日、`08` 的收尾有「把 2.6.0 以下的 build 設為過期」與「備份檢查含共用資料庫與狀態檔」兩步 (讓 spec「Every rollback target build stays installable」可被照做) (這些 change 已隨本系列規劃建立，parked 狀態下以 `spectra list --parked` 查得，讀檔時從 parked 位置讀)。驗證：紀錄列出 14 個 change 的檢查結果；缺漏的以 `/spectra-ingest` 補上後再勾選。
- [x] 5.7 [after: 5.5] (與 5.5 同改發版腳本) 依 design「TestFlight build 只從 feature branch 出」讓發版腳本在上傳前確認 build 號大於所有 build tag，讓 spec「The upload script enforces where a build comes from」的新增情境成立，`apps/ios/README.md` 寫明先取得遠端的 tag。驗證：在暫存的 clone 以替身的建置工具執行，等於或小於最大號時在封存前以非 0 結束並指出下一個可用的號碼，較大的號碼、沒有 tag 與 `--export-only` 通過檢查；`shellcheck` 沒有新的警告。

## 6. 驗收與合併

- [x] 6.1 [after: 2.11, 2.12, 2.13, 3.6, 4.2, 5.3, 5.6, 5.7] (全部實作完成後才驗收) 主對話跑本 change 影響的測試：2.1 至 2.13 列出的類別、`ParityFixtureTests`、`CanonicalDecimalTests`、`ParityOrderTests`，以及讀測試原始碼的 `TestSuiteIntegrityTests`。驗證：`mobilebuildmcp simulator test` 以類別層 `-only-testing` 執行 0 失敗且執行數大於 0；`SchemaShapeGuardTests` 0 失敗 (確認沒有動到 schema)。
- [x] 6.2 [after: 6.1] (審查跑過測試的版本) 審查：依本檔開頭的分工派出審查者 (獨立子代理執行 `/code-review`，另一個獨立的 `fable-arch-reviewer` 審架構) 並由主對話同時審查，範圍是本 change 的全部 diff (公式捨入、月目標進度、排序規則、測試支援、fixture、兩支腳本、文件)。驗證：審查結果與主對話的取捨寫進紀錄，必修項目修正後重跑 6.1 受影響的類別。
- [x] 6.3 [after: 6.2] (以審查後的 diff 檢查) 依 root `CLAUDE.md`「文件同步」對照 `git status --short` 逐列檢查，結論寫成「有影響，已同步」或「確認無文件影響」。驗證：紀錄逐列列出檔案與結論。
- [ ] 6.4 [after: 6.3] (文件同步後才提交；審查通過後直接進行，使用者決定 (2026-12-23)) 提交、archive 本 change (`02` 的 1.1 以它已 archive 為前提)，並開 PR (`kmp/phase-0-baseline` → `features/kmp-3.0.0`)，PR 描述列出公式捨入改了哪些期望值、盤點結論與 fixture 主題；Phase 0 沒有 build，不走收尾順序的打包與實機確認兩步。合併後刪除 `kmp/phase-0-baseline` (Phase 0 只有本 change)。驗證：PR 的 CI (iOS Unit Tests) 通過；`git branch -r` 不再有 `origin/kmp/phase-0-baseline`。

## 執行紀錄

代選的決定寫在 `decisions.md`，這裡只記驗證結果與改動的期望值。

- **1.1 (2026-12-22)**：備份 127 個 change 檔案，與暫存區相同；`features/kmp-3.0.0` 與 `kmp/phase-0-baseline` 都自 `main` 的 `5a2216d7` 切出，只在本機，未推送。
- **2.1 至 2.5 (2026-12-22)**：先寫測試，13 個類別 96 通過、23 失敗，失敗原因都是預期的舊行為；改完後 22 個類別 199 通過、0 失敗 (iPhone 17，iOS 27.2)。快照 9 個類別 50 通過、1 失敗，失敗的是既有的 `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊`，在 `main` 上同樣失敗 (issue #19)，含 hero 卡的快照沒有差異，沒有重錄任何基準圖。
  - 改動的期望值 (舊 → 新)：
    - 合併費率 70／1500：未捨入的長小數 → `0.0467`；10／1500：未捨入的長小數 → `0.0067`。
    - `OrderCalculationTests` 毛利率：範圍 `0.20123898` 至 `0.20123899` → 固定值 `0.2012389831`；另一筆 `0.41747572815533980582524271844660194174` → `0.4174757282`。
    - `GoalProgressFormatStyleTests` 的輸入 0.5、1.0 → 50、100；截斷案例移到 `DashboardStatsProgressTests` (999／1,000 → 99)。
    - `QuoteFeaturePricingTests` 新增預估毛利率 `30.13903743`。
- **2.6 至 2.9 (2026-12-23)**：先寫測試，五個類別 97 通過、8 失敗，失敗原因都是預期的舊行為；改完後 105 通過、0 失敗。受影響的 iOS 類別 563 通過、1 失敗，失敗的是用舊上限當例子的 `ParityFixtureLibraryTests`，改用 6 位小數後通過；加上守門測試與主檔快照再跑一次，165 通過、0 失敗。
  - 改動的期望值 (舊 → 新)：對照檔 `fee rounded down on a whole converted amount` 的費用 0 → 1、建議售價 100 → 110、獲利 0 → 9、毛利率 0 → 8.18181818、成本 100 → 101。
  - 重錄前後逐欄比對：既有案例只有上面這一個改變；新增三個案例 (`order-summary` 兩個、`quote-pricing` 一個)，一個案例改名；其他八個主題不變。
  - 畫面：`FeeItemEditUITests` 6 通過、0 失敗 (iPhone 17，iOS 27.2)，含新增的一個：輸入 `3.666` 儲存後重新開啟顯示 `3.67`，沒有改動時取消直接關閉。
- **2.10 至 2.12 (2026-12-23)**：第二次審查的發現，都先寫測試。
  - 2.10：97 通過、2 失敗 (匯率的誤差在 iOS 27.2 模擬器重現；改選付款方式後費率被捨入)；改完後九個類別 140 通過、0 失敗。
  - 2.11、2.12：26 通過、4 失敗，失敗原因都是預期的舊行為；改完後連同對照測試四個類別 40 通過、0 失敗。
  - 重錄前後逐欄比對：只有 `quote-pricing` 與 `insights-stats` 各多一個案例，既有案例沒有改變，合計 194 個。
- **2.13 (2026-12-23)**：第三次審查的發現，使用者決定現在一起改。先寫測試：13 通過、1 失敗 (得到 `7.4999…`)；改完後連同相關類別 49 通過、0 失敗。
  - 同一次審查指出 2.12 的一個漏洞：名稱只差 Unicode 形式時直接改比編號。先寫測試重現 (15 通過、1 失敗)，修正後一併在上面的 49 個之內。
- **3.1 (2026-12-22)**：工具測試 18 通過、0 失敗；放五個錯誤後 14 個失敗，還原後雜湊相同。行程語系設為 `de_DE`、`en_US`、`zh_Hant_TW` 各跑一次，各 13 通過。`BL_RECORD_PARITY_FIXTURES` 經 `testRunnerEnv` 實測能傳進測試行程，沒有用旗標檔。
- **3.2 (2026-12-22)**：錄製後比對五個主題 0 失敗，共 117 個案例 (`decimal-arithmetic` 59、`order-summary` 32、`revenue-attribution` 9、`fee-entry-resolution` 9、`campaign-summary` 8)。逐檔檢視：任務列出的五個除法值相符，金額都是正規化字串，零營收的毛利率為 `0`。
  - 輸入的小數上限後來由 4 位放寬到 5 位 (2.9)。
- **3.3 (2026-12-22)**：錄製後以比對模式執行 7 個主題，0 失敗、檔案沒有被改寫；`dashboard-stats` 21 個案例、`insights-stats` 18 個。逐項核對：4 月 1 日前後一毫秒的訂單分別歸到 3 月與 4 月 (兩個時區都是)；上月營收為 0 時成長率為 `null`；2,900／10,000 得 29、999／1,000 得 99、虧損得 0；只差每週起點的兩個熱力圖案例相同；同日期的近期訂單依編號排列；`Item 2` 在 `Item 10` 之前。
- **3.4 (2026-12-22)**：錄製後以比對模式執行 10 個主題，0 失敗、檔案沒有被改寫；`quote-pricing` 14 個案例、`customer-rows` 8 個、`campaign-auto-close` 11 個，十個主題合計 189 個。JPY 1,200 元以 4.75 換算得 `252.6316`；全部取消的客人仍在、金額 `0`；同分的 `Amy` 在 `Bob` 之前；兩個時區的結單日當天都維持進行中、隔天 00:00 轉已收單。
  - task 描述的「匯率倒數」後來改成金額除以匯率 (2.8)；案例總數以 2.10 至 2.12 的紀錄為準。
- **3.5 (2026-12-22)**：三次變異都如預期失敗並指出主題、案例與欄位。總成本漏加費用：`order-summary` 等 4 個主題失敗；拿掉小數 10 位捨入：`decimal-arithmetic`、`order-summary` 等 6 個主題失敗；手改 `order-summary.json` 的一筆商品成本：該主題在比對結果之前以輸入不同失敗。還原後三個檔案的雜湊與改動前相同，10 個主題全過。
- **3.6 (2026-12-22)**：README 的比對與重錄指令各原樣執行一次，都是 10 通過、0 失敗；重錄後十個檔案的雜湊與重錄前相同。
- **4.1 (2026-12-22)**：以含已知內容的 V19 測試 store 執行，每一項和放進去的資料相符 (1 個重複編號、1 組同名與 1 組只差大小寫的類別、對不到列舉的收款狀態與費用各 1 筆、費率 5 到 14 位與 15 位以上各 1 筆、照片 3 張共 71,050 位元組)，以 0 結束；三個檔案的雜湊不變，暫存目錄已刪除；輸出找不到客戶姓名、備註、商品與主檔名稱。App container 路徑 (含以符號連結指向) 以非 0 結束。另測：只有 `-wal` 沒有 `-shm`、不是 SQLite、缺資料表、照片或費用損壞，都如預期回報。
  - `LegacyStoreAuditScriptTests` 確認腳本的列舉清單和 Swift 相同；先拿掉一個值確認測試會失敗。
  - spectra-exclude: kmp-migration-governance / Auditing an extracted copy | 腳本在 Mac 的 shell 執行，單元測試在模擬器內無法啟動外部程式；以測試 store 手動執行確認，紀錄如上
  - spectra-exclude: kmp-migration-governance / Fee rates from the lookup form and from an old merge | 同上；測試 store 各放一筆 `0.03666` 與 38 位小數的費率，輸出各 1 筆
  - spectra-exclude: kmp-migration-governance / Pointed at a live container | 同上；直接路徑與符號連結都以非 0 結束
  - spectra-exclude: kmp-migration-governance / Report excludes personal content | 同上；以已知的姓名與備註搜尋輸出，沒有任何結果
- **5.1 (2026-12-22)**：`apps/ios/README.md` 新增「KMP 遷移期間的裝置備份」。小節的取出、確認與切換後的查詢都以假備份在 zsh 與 bash 各執行一次，取出的檔案雜湊與來源相同；真的備份在 5.2、5.3 確認。
- **5.3 的預演 (2026-12-23，合成資料，5.3 仍待真的備份)**：2.5.0 (422) 在 iPhone 17 模擬器開啟換上的資料庫，沒有失敗畫面，訂單清單有兩筆；損毀的檔案會出現失敗畫面。小節第 5 步補了三點說明，見 `decisions.md` D4。
- **5.2 (2026-12-23)**：使用者以 Finder 完成 iPhone 12 的未加密備份 (01:25)。照小節取出 `BuyLedger.store` (200,704 位元組)，備份內沒有 `-wal` 與 `-shm`。取檔指令原本會失敗，已修正 (`decisions.md` D7)。裝置上是 build 421、資料庫是 V18，腳本如預期拒絕；以 2.5.0 升級複本後盤點以 0 結束，`OrderRecord` 2 筆 (D6)。
- **5.3 (2026-12-23)**：2.5.0 (422) 從 tag 建置並裝到 iPhone 17 模擬器，照小節第 5 步換上取出的複本。App 沒有出現失敗畫面，訂單清單列出 2 筆；取出檔案的雜湊不變。之後 App、複本、worktree 與建置輸出都已刪除，沒有截圖。
- **4.2 (2026-12-23)**：盤點結論寫進 `apps/ios/README.md` 的「目前的盤點結論」。開發機的測試資料沒有重複、空白或對不到選項的資料，也沒有 15 位以上的費率。這台 iPhone 12 是開發機 (使用者確認 (2026-12-23))，是否要改寫既有資料，等平常記帳的 iPhone 15 Plus 盤點後再問，最晚在 `06` 開工前 (`decisions.md` D6)。原始取出的檔案在盤點前後雜湊相同；升級後的複本沒有另外比對雜湊，腳本不改動來源這一點以 4.1 的驗證為準。
  - 影響 `08`：3.2 與 design 的效能驗收寫「盤點筆數的兩倍」，開發機只有 2 筆，要以正式資料的筆數為準，並另以合成資料補足到至少 1,000 筆。`08` 還在暫存、不在這次同意修改的範圍，開工時先修正。
- **5.4 (2026-12-22)**：root `README.md`、root `CLAUDE.md`、`apps/ios/CLAUDE.md`、`.claude/rules/ios-data-layer.md` 已更新；`README.md` 找得到 `kmp-migration-governance`；`shared` 只有 `fixtures`。
- **5.5 (2026-12-22)**：腳本的 13 種情況在暫存的 clone 測過，沒有任何一次產生 archive；在目前的 repo 執行，以未提交的變更非 0 結束並列出 `shared/`。`shellcheck` 沒有新的警告。分支檢查在真正的 phase branch 上的執行排在 6.4 提交之後。上傳後印出 tag 的那一行沒有執行過 (見 `decisions.md` D2)。
- **5.6 (2026-12-23)**：從暫存位置逐一讀過 `02` 至 `15` 的 proposal 與 tasks，缺漏在使用者同意後補上 (2026-12-23)，六個 change 重新檢查後放回暫存。
  - 14 個都符合：proposal 寫了資料安全條件與回退方式；第一個 task 是前提或閘門核對。
  - 以 build 收尾的 `04`、`07` 至 `15` 都依固定順序排 (PR 帶版號 → 合併 → 出 build 並標 tag → 實機確認 → archive)；不出 build 的 `02`、`03`、`05`、`06` 有寫明。
  - 以 build 回退的 `04`、`05`、`07` 至 `13` 都在第一個 task 記錄回退目標的到期日。
  - `08` 的 4.7 把 2.6.0 以下設為過期，4.8 的備份檢查含共用資料庫、照片與狀態檔。
  - 補上的內容：
    - `04`：費用與訂單值變換改在 3.4，訂單摘要與收入歸屬改在 3.5，因為後兩者的案例要用前者；對照檔切成每段不超過 30,000 位元組的字串常數；帶上今天的三項公式修正；1.1 請使用者決定開團同分的順序。
    - `09`：LeoKit 改釘 `v0.2.0`；新增 7.3，開 PR 前對整體 diff 執行 `/code-review` 與架構審查。
    - `10`：同樣新增 7.3 的整體審查。
    - `11`：出 build 前先做裝置備份；主檔表單的費率規則與測試。
    - `13`：改寫的兩條治理需求帶上續期的例外與「本機分支和遠端相同」，5.2 補上對應的驗證。
    - `09`、`12`、`13`：回退用的 build 改以 `ios-v2.7.0-b<build>` 指稱。
    - 六個 change：審查與測試通過後直接提交、推送與開 PR，合併由使用者進行。
  - `spectra validate` 六個都通過；`spectra analyze` 只有「引用的規格還沒封存」這類警告，和修改前相同，要等前面的 change 封存才會消失。
  - 其餘八個暫存的 change 沒有修改；它們的 task 若寫「使用者確認後提交」，以治理規格為準。
  - 更正 (2026-12-23)：架構審查在 `07`、`08`、`09`、`11`、`13` 又找到和治理規格不一致的文字，上面的「都符合」沒有涵蓋這些。`09`、`11`、`13` 與 `04` 已修正；`07`、`08` 不在同意修改的範圍，見 `decisions.md` R11。
- **5.7 (2026-12-23)**：在暫存的 clone (含本機的 bare 遠端) 以替身的建置工具執行，沒有任何一次封存或上傳。
  - 最大的 tag 是 `ios-v2.7.0-b441` 時，441 與 440 都在封存前以非 0 結束，訊息指出改為 442；442 與 1000 通過檢查，停在上傳前的確認。沒有 tag 時 441 通過；`--export-only` 不檢查。
  - 第三次審查後改為先取得遠端的 tag 再比較：只存在遠端的 442 會擋下 442；取不到遠端的 tag，或本機與遠端的同名 tag 指向不同提交時，以非 0 結束。
  - 格式不符的 tag (`ios-v2.7.0`、`ios-v9.9.9-b999-note`) 不列入比較；`shellcheck` 沒有新的警告。
  - spectra-exclude: kmp-migration-governance / A build number that a renewal already used | 腳本在 Mac 的 shell 執行，單元測試在模擬器內無法啟動外部程式；在暫存的 clone 手動執行確認，紀錄如上
- **6.1 (2026-12-23)**：在 iPhone 17 模擬器 (iOS 27.2) 跑完整的 iOS 單元測試，涵蓋任務列出的全部類別：2,620 通過、1 失敗、1 略過。
  - 失敗的是既有的 `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊` (issue #19，見 `decisions.md` F6)，不屬於本 change 的類別；`SchemaShapeGuardTests` 與 `TestSuiteIntegrityTests` 都通過。
  - 第一次執行多一個失敗：2.10 新增的測試關閉了 `TestStore` 的窮舉檢查，被守門測試擋下。測試改成完整比對後通過。
  - UI 測試只跑過 `FeeItemEditUITests` (2.6 至 2.9 的紀錄)；之後的改動不影響畫面操作，沒有再跑。
- **6.2 (2026-12-22 至 2026-12-23)**：審查者都沒有參與實作，範圍是本 change 的全部 diff。逐項取捨見 `decisions.md` 的「審查」。
  - 第一輪 (2026-12-22) 的兩位審查者如下列。公式再修正後，2026-12-23 又各審一次 (R9、R11)；依這兩次的發現修正後，`opus-xhigh-reviewer` 再審一次完整 diff (R13)，沒有必修。
  - 第三次之後只改了 R13 表列的幾行與匯率頁的換算 (R14)，由主對話檢視並以 6.1 的第二次完整測試確認。
  - `opus-xhigh-reviewer` 執行 `/code-review high`：公式計算沒有錯誤；腳本 7 項、文件 3 項、style 14 項。除了 B1 (合併兩筆相同費率) 是公式規則、等使用者決定，其餘都已修正。
  - `fable-arch-reviewer`：沒有 Critical，結論是可以開 PR；Important 6 項、Minor 12 項。屬於本 change 的已修正，屬於後續 change 的併入 5.6，要使用者決定的列在 `decisions.md`。
  - 修正後的發版腳本在暫存的 clone (含本機的 bare 遠端) 測 17 種情況：3 種通過檢查 (停在下一步的缺設定檔)，14 種在打包前以非 0 結束。git 設了 `diff.external` 時，續期檢查的結果不變。
  - 第三次審查後，盤點腳本先判斷舊格式再檢查資料表，訊息改為在模擬器升級複本。以合成 store 測試：正常的 86 行、以 0 結束；V18 與更舊的格式都說明是舊格式；缺資料表的 V19 說明缺少哪一個。
  - 修正後的盤點腳本：缺欄位、檔案損毀、不是 SQLite、符號連結、唯讀的來源、V18 的 store、NFC 與 NFD 混用、空白編號都如預期；輸出仍找不到任何姓名、備註與名稱。
  - 重構後的 10 個對照檔雜湊不變；之後改開團排行的比例，只有 `insights-stats.json` 的三個 `ratio` 由 `-0.25`、`-50`、`-300` 變成 `0` (把這三個值換回去，雜湊和原本相同)。
- **6.3 (2026-12-23)**：對照 `git status --short` 的全部檔案，以下是最後一次核對的結論。
  - 規則與文件 (有影響，已同步)：root `CLAUDE.md`、root `README.md`、`apps/ios/CLAUDE.md`、`apps/ios/README.md`、`.claude/rules/ios-data-layer.md`、`.claude/rules/ios-unit-tests.md`、`shared/fixtures/parity/README.md`。
  - `Core/Domain/`、`Core/Extensions/`、`Features/` 的公式與排序改動 (有影響，已同步)：對照檔 README 寫明計算順序、捨入與排序；`.claude/rules/ios-data-layer.md` 寫明對照測試失敗不可直接重錄。
  - `CustomerTier` 加 `CaseIterable`、`GoalProgressFormatStyle` 與 `DashboardHeroCard` 改收整數百分比 (確認無文件影響)：沒有文件描述這兩個介面。
  - `BuyLedgerTests/Parity/` 與 `shared/fixtures/parity/` (有影響，已同步)：root 與 `apps/ios` 的 `README.md` 專案結構、對照檔 README 的比對與重錄指令、單元測試規則的目錄說明。
  - 其餘測試檔 (確認無文件影響)：只新增案例或改期望值。
  - `ExchangeRateLatestResponse`、`FxFeature`、`QuoteRateFeature` (確認無文件影響)：API、key 與設定都沒有改變；換算規則寫在規格與對照檔 README。
  - `upload-testflight.sh` 與 `legacy-store-audit.sh` (有影響，已同步)：root `README.md` 的目錄說明，以及`apps/ios/README.md` 的發版與裝置備份小節。
  - `.github/workflows/ci.yml` 沒有改動也不需要改 (確認)：PR 沒有路徑過濾，只改 `shared/` 的 PR 也會跑 iOS 單元測試。
- **6.4 (2026-12-23)**：提交、archive 與開 PR 由主對話進行，封存時還沒勾選：PR 的 CI 結果、合併與刪除分支發生在封存之後，合併由使用者進行。`02` 開工核對前提時確認完成並補勾。
- **情境對照 (2026-12-22)**：既有測試涵蓋的情境補上標記；以下是流程、文件與人工步驟，沒有自動測試。
  - spectra-exclude: financial-formula-parity / Reviewing fixture coverage | 檢視對照檔是否涵蓋清單的審查動作，沒有程式輸出可斷言；3.2 至 3.4 已逐檔對照清單檢視
  - spectra-exclude: kmp-migration-governance / A change of a phase is completed | 分支與 PR 的流程，由人與 GitHub 執行，App 的測試觀察不到；6.4 的 PR 目標即為證據
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts | 同上；`02` 以後的 change 開工時才會發生
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts / phase branch names | 分支名稱的對照表，和 root `README.md` 的表格一致，沒有程式讀取它
  - spectra-exclude: kmp-migration-governance / A fix is needed on main during the migration | 分支合併的流程，遷移期間 `main` 有修正時才會發生
  - spectra-exclude: kmp-migration-governance / Shipping the build of a phase | 發版流程，由 `07` 出 2.7.0 時以 tag 為證據
  - spectra-exclude: kmp-migration-governance / Phase 0 completes | 本 change 不出 build，沒有可觀察的程式輸出
  - spectra-exclude: kmp-migration-governance / A fix is needed while a behavior is incomplete | 發版流程，`06` 合併後到 `07` 合併前才會發生，由發版的人遵守，沒有程式輸出
  - spectra-exclude: kmp-migration-governance / A fix merged into main during the migration | 發版流程，由發版腳本的分支檢查擋下從 `main` 打包
  - spectra-exclude: kmp-migration-governance / Installing the 2.6.0 build | 人工備份的時機，由 `04` 的 4.7 寫明不需要備份
  - spectra-exclude: kmp-migration-governance / Installing the first shadow-phase build | 人工備份的時機，由 `07` 的 6.6 執行並記錄
  - spectra-exclude: kmp-migration-governance / Checking a backup after the switch | 從 Finder 備份取檔的人工步驟，由 `08` 的 4.8 執行並記錄
  - spectra-exclude: kmp-migration-governance / A build that does not change the data flow | 人工備份的時機，沒有程式輸出
  - spectra-exclude: kmp-migration-governance / Rehearsing the restore | 在模擬器上以真實資料的副本演練一次，由 5.3 執行並記錄；真實資料不能放進自動測試
  - spectra-exclude: kmp-migration-governance / Opening Phase 3 too early | 階段閘門由 `08` 的第一個 task 核對
  - spectra-exclude: kmp-migration-governance / Starting Android before the iOS release change | 階段閘門由 `14` 的第一個 task 核對
  - spectra-exclude: kmp-migration-governance / A finding contradicts a later design | 由依賴該結論的 change 在第一個 task 核對
  - spectra-exclude: kmp-migration-governance / Reviewing a migration proposal | 文件審查；5.6 已逐一檢查 `02` 至 `15`
  - spectra-exclude: kmp-migration-governance / Uploading from a phase branch | 腳本在 Mac 的 shell 執行，模擬器內的測試無法啟動；在暫存的 clone 手動執行確認 (5.5)
  - spectra-exclude: kmp-migration-governance / Uncommitted shared code | 同上 (5.5)
  - spectra-exclude: kmp-migration-governance / Local commits that have not been merged through a pull request | 同上，本機超前與落後遠端兩種都以非 0 結束 (6.2 的紀錄)
  - spectra-exclude: kmp-migration-governance / A query fails | 腳本在 Mac 的 shell 執行；以改掉三個欄位名稱的測試 store 手動執行，相關項目標示無法離線計算、其他項目照常輸出、以非 0 結束 (6.2 的紀錄)
  - spectra-exclude: kmp-migration-governance / Renewing a rollback target | 同上，確認通過續期檢查；上傳後印出 tag 的部分沒有執行 (`decisions.md` D2)
  - spectra-exclude: kmp-migration-governance / Renewing with other changes | 同上 (5.5)
  - spectra-exclude: kmp-migration-governance / A rollback target is about to expire | App Store Connect 上的人工操作，由各階段的閘門 task 執行
  - spectra-exclude: kmp-migration-governance / Closing the switch to the shared database | App Store Connect 上的人工操作，由 `08` 的 4.7 執行
  - spectra-exclude: kmp-migration-governance / The device check of a phase build fails | 發版與修正流程，實機確認失敗時才會發生
  - spectra-exclude: kmp-migration-governance / A diff that changes a shared interface | 審查流程，由 6.2 執行並記錄
  - spectra-exclude: kmp-migration-governance / A diff without architectural impact | 審查流程，之後的修正分支才會用到
  - spectra-exclude: kmp-migration-governance / Reviewing the decisions of a change | 文件審查；`decisions.md` 即為證據
  - spectra-exclude: kmp-migration-governance / A decision that changes a financial formula | 工作流程；`decisions.md` X10 是實際的例子
  - spectra-exclude: monorepo-layout / Reading the layout contract | 文件內容，由 5.4 審查
  - spectra-exclude: monorepo-layout / No placeholder directories on disk | 目錄內容，5.4 以 `ls shared` 確認只有 `fixtures`
  - spectra-exclude: schema-migration-plan / A new field is requested before the primary-store switch | 協作規則，寫在 `.claude/rules/ios-data-layer.md`；版本數與形狀由 `SchemaMigrationTests`、`SchemaShapeGuardTests` 守住
