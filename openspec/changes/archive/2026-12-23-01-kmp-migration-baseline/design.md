## Context

- **來源**：Claude Docs「BuyLedger 轉換 Kotlin Multiplatform 計畫」(https://claude.ai/artifact/4d5XogLbye3WaPo3fjMK7v，2026-12-13，rev 68)。計畫裡標明「Leo 已確認」的決定 (共用邏輯與原生 UI、Swift Export、Koin、SQLDelight 暫定、自寫 TCA 式 Store、LeoKit、照片改存檔案、備份分四件事、3.0.0 正式上線、Android 可晚於 3.0.0) 是使用者的決定，本系列 change 照用，不重新評估。
- **使用者 2026-12-22 的規劃決定**：git 流程採一條 feature branch 加數條 phase branch；Phase 1、2、4 各拆成依序編號的子 change，總數 15 個；全部寫完整，後段 change 的第一個 task 是核對 Phase 1 驗證結果的閘門。
- **架構審查與使用者決定 (2026-12-22)**：4 個架構審查子代理審過全部 15 個 change，原始報告與修正依據不進 repo，結論已寫進本檔與各 change。與本 change 有關的使用者決定：Swift 公式在公式層明訂捨入 (合併加權費率以百分比捨入到兩位、只顯示的比例捨入到小數 10 位，皆中點遠離零)，Swift 先改再錄 fixture；Android (Phase 5) 排在 `13` archive 並合併之後；冷備份在遷移期間納入裝置備份 (屬 `06`)。第二輪審查 (同日) 後再決定兩項：月目標進度以十進位計算後捨去小數；訂單與開團的讀取，日期相同時依編號排序。兩項都在錄 fixture 前改 Swift。
- **15 個 change 與階段的對應** (前綴是依賴順序，不是階段編號；Android 的 Phase 5 可以晚於 3.0.0，所以編在 Phase 6 之後)：

| 前綴 | change | 階段 | phase branch |
| --- | --- | --- | --- |
| 01 | `01-kmp-migration-baseline` | Phase 0 準備 | `kmp/phase-0-baseline` |
| 02 | `02-kmp-shared-skeleton` | Phase 1 共用骨架 | `kmp/phase-1-shared-foundation` |
| 03 | `03-swift-export-interop-spike` | Phase 1 | 同上 |
| 04 | `04-kmp-domain-parity` | Phase 1 | 同上 |
| 05 | `05-shared-ledger-database` | Phase 2 影子期 | `kmp/phase-2-shadow` |
| 06 | `06-legacy-store-import` | Phase 2 | 同上 |
| 07 | `07-shadow-dual-write` | Phase 2 | 同上 |
| 08 | `08-primary-store-switch` | Phase 3 切換 | `kmp/phase-3-primary-switch` |
| 09 | `09-shared-store-core-and-pilot` | Phase 4 共用表現層 | `kmp/phase-4-shared-presentation` |
| 10 | `10-migrate-leaf-features` | Phase 4 | 同上 |
| 11 | `11-migrate-lookups-campaigns` | Phase 4 | 同上 |
| 12 | `12-migrate-orders-and-app-coordinator` | Phase 4 | 同上 |
| 13 | `13-finalize-ios-3-0-0` | Phase 6 收尾與 3.0.0 | `kmp/phase-6-finalize` |
| 14 | `14-android-app-foundation` | Phase 5 Android | `kmp/phase-5-android` |
| 15 | `15-android-feature-screens` | Phase 5 | 同上 |

- **程式碼現況 (2026-12-22 實查)**：main 為 2.5.0 (422)；SwiftData target V19、floor V16 (V16→V17 lightweight、V17→V18 custom 回填、V18→V19 custom 補完並移除舊欄位)；9 個 `@Model` (`OrderRecord`、`CategoryRecord`、`PaymentMethodRecord`、`CurrencyMetadataRecord`、`OrderSourceRecord`、`ReconciliationStatusRecord`、`CampaignRecord`、`CampaignReminderRecord`、`FeeItemRecord`)。`OrderRecord` 有 7 個 `Decimal` 欄位與內嵌的 `[PersistedFeeEntry]`，`OrderSourceRecord` 內嵌費用值與接受的付款方式。計畫文件寫的 V17、8 張表、9 個 `Decimal` 欄位已過時，本系列以現況為準。
- **公式現在的位置**：訂單層在 `Core/Domain` (`OrderSummary`、`FeeBaseAmounts`、`OrderFeeEntryResolver`、`CampaignSummary`、`LedgerOrder.revenueAttributionOrders(from:)` 與 `isCountedInCategoryBreakdown`)；總覽與分析在 `Features/Dashboard/Domain/DashboardStats`、`Features/Insights/Domain/` (`InsightsStats` 與趨勢、成本結構、類別、熱度圖、開團排名)；報價在 `QuoteFeature.State`；客戶列在 `CustomersFeature` 的 `CustomerRow` 推導。
- **CI**：`.github/workflows/ci.yml` 的 `push` 只觸發 `main`，`pull_request` 不限 base branch，所以 PR 合進 feature branch 時一樣會跑 iOS 單元測試。
- **裝置與發佈**：資料只在使用者一台 iPhone，App 由 TestFlight 安裝，CloudKit `.disabled`。

## Goals / Non-Goals

**Goals:**

- 遷移的分支、build、備份與階段閘門寫成 repo 內可驗收的規格，之後每個 change 照它走。
- 在 Swift 仍是唯一實作時錄好公式的對照 fixture，並讓它在 Swift 公式被改動時失敗。
- 取得舊 store 的實際狀況 (筆數、重複、無法解碼的值、`Decimal` 的儲存型別與小數位數、照片張數與總位元組)，作為匯入器與影子期比對設計的輸入。
- Swift 公式的除法結果在錄製 fixture 前有明訂的捨入，讓 Kotlin 能逐位重現。
- 回退用的 build 不會在需要時已經過期，取出的備份有演練過的還原方式。
- 換掉對 TestFlight 安裝不可行的「Xcode 下載 container」備份步驟。

**Non-Goals:**

- 不建立 Gradle 專案、不加 Kotlin 程式碼 (屬 `02-kmp-shared-skeleton`)。
- 不出 TestFlight build、不動 SwiftData schema。production 改動只有公式捨入、主檔表單輸入費率的捨入、報價與匯率頁的外幣換算、匯率的讀取、月目標進度與排序規則 (見「Swift 公式在錄製前明訂捨入」、「月目標進度以十進位計算後捨去小數」、「同分項目以名稱排序」與「讀取順序在日期相同時依編號」)，隨 Phase 1 的 2.6.0 出貨。
- 不在 App 內做重複資料掃描或診斷畫面 (屬 `06-legacy-store-import`)。
- 不修正盤點找到的重複或異常資料：處置規則由匯入器在 `06` 決定，舊 store 全程唯讀。
- 不更新 Claude Docs 的計畫文件；repo 內規格成為遷移規則的依據後，計畫文件只是決策歷史。

## Decisions

### 分支與 PR 流程

- feature branch 為 `features/kmp-3.0.0`，自 main 切出，沿用 repo 既有的 `features/<name>` 命名；3.0.0 上架時以一個 PR 合回 main，並打 tag `ios-v3.0.0`。
- 每個階段一條 phase branch，以 `kmp/phase-<n>-<名稱>` 命名 (見 Context 的表)，在該階段第一個 change 開工時自 feature branch 最新提交切出。`features/kmp-3.0.0` 與 `kmp/...` 不同前綴，不會撞到 git ref 的目錄衝突 (同一個名稱不能同時是分支與分支目錄)。
- 每個子 change 完成驗收後，從 phase branch 開一個 PR 合回 feature branch；同階段下一個子 change 在同一條 phase branch 接著做，該階段最後一個 change 合併後刪除 phase branch。
- 遷移期間 main 不做功能開發，也不出 TestFlight build；真的要修的問題照常在 main 開 PR，合併後立刻以 PR 把 main 合進 feature branch，進行中的 phase branch 在下一個 PR 前合進 feature branch。
- 每個提交都經 PR 進 feature branch，包括版號提交、archive 提交與 main 的合併；CI 的 `push` 只觸發 `main`，經 PR 才能確保打包用的提交都跑過 CI (架構審查建議，主對話代選；未採用「CI 的 `push` 加上 feature branch」：要改既有 `ci-guardrails` 需求，而 PR 已能涵蓋)。
- 決策來源：git 流程的骨架由使用者指定；分支名稱、PR 粒度與 main 的處理由主對話代定。替代方案「feature branch 每階段都合回 main」未採用：Phase 1 到 3 的 build 帶著尚未完成的雙軌資料層與之後會移除的過渡程式碼，合回 main 會讓 main 的修正 PR 也要面對它們；遷移期間 build 只從 feature branch 出，main 保持 2.5.0 的程式碼作為修正的基礎。

### TestFlight build 只從 feature branch 出

- 每個 TestFlight build 都從 feature branch 合併後的提交出，不從 phase branch 出，讓每個裝到使用者手機上的 build 都能從 feature branch 的歷史重現。
- 版本號：Phase 1 結束 2.6.0、Phase 2 結束 2.7.0、Phase 3 結束 2.8.0、Phase 4 起為 3.0.0 (TestFlight 與正式版同一個 `MARKETING_VERSION`)；同一版內的修正只遞增 build 號。Phase 0 不出自己的 build，它的 production 改動 (公式捨入、月目標進度與排序) 隨 2.6.0 出貨。
- 每個上傳的 build 在 feature branch 上打 tag `ios-v<版本>-b<build 號>`，3.0.0 正式版另打 `ios-v3.0.0`。
- `apps/ios/scripts/upload-testflight.sh` 在遷移期間檢查目前分支是 `features/kmp-3.0.0`，並把 `shared` 加進 `BUILD_INPUTS` (Kotlin 從 `02` 起編進 App)；tag 改成上傳成功後印出要打的 `ios-v<版本>-b<build 號>`，不再對舊格式 `ios-v<版本>` 發出每次都會出現的警告 (架構審查建議，主對話代選；原本建議放在 `02`，提前到本 change 與治理規格一起落地)。
- 回退用的 build 在 TestFlight 上傳 90 天後過期。依賴某個 build 回退的 change 在閘門記錄它的上傳日與到期日；階段開始與閘門評估時檢查，預計觀察期內會過期的，在到期前以同一個 commit、新的 build 號重新上傳 (使用者決定 (2026-12-22)，接受主對話代選的續期方式)。build 號寫在專案檔，所以實際做法是從該 build 的 tag 切短命分支、只改 build 號，以 `upload-testflight.sh --renew=<tag>` 上傳；腳本不檢查分支，改為確認 HEAD 與該 tag 只差 build 號 (主對話代選，見 `decisions.md` D1)；替代方案「以 tag 的原始碼建置開發簽章版覆蓋安裝」會換掉手機上的 App 本體，只當備用。
- 切換到共用資料庫 (`08` 的 2.8.0) 之後，切換前的版本只有 2.7.0 能當回退目標：2.6.0 以下不讀遷移狀態檔，裝回後照常把新資料寫進 SwiftData，畫面看不出異狀；之後再裝 2.7.0 (落地) 或 2.8.0 以上 (每日比對的對齊) 都以共用資料庫為準，那段期間的寫入會被刪除。`08` 收尾時把 2.6.0 以下的 TestFlight build 在 App Store Connect 設為過期，讓手機上選不到；設定的位置在 `08` 執行時確認 (依第二輪架構審查，資料安全 I1)。
- 決策來源：主對話代定。理由：版本號要能從 TestFlight 清單一眼看出裝的是哪個階段；用 minor 版號區分階段，不必在 App 內另做階段標示。

### 裝置備份改用 Finder 本機備份

- 計畫的「用 Xcode 的 Devices and Simulators 下載 App container」需要開發簽章 (get-task-allow)；TestFlight 安裝的 App 沒有，Xcode 與 `devicectl` 都存取不到 container。
- 改為：安裝「會改變資料流程的 build」前 (Phase 2、Phase 3、Phase 6 的第一個 build，以及之後任何改動匯入、雙寫、寫入方式或寫回的 build)，先用 Finder 對 iPhone 做一份**未加密**的本機備份，再依備份的 `Manifest.db` 找出 `AppDomain-com.leoho.BuyLedger` 底下的 `Library/Application Support/BuyLedger.store` (含 `-wal`、`-shm`)，複製到 Mac 上 repo 以外的目錄，用 `sqlite3` 以唯讀開啟確認訂單筆數不為 0 (`Z_PRIMARYKEY` 記的是用過的最大編號，不是筆數，不能用來判斷)。
- 切換到共用資料庫 (`08`) 之後，帳本的主要資料在 `BuyLedger-shared/` (資料庫、`-wal`、`-shm` 與 `OrderPhotos/`)，只取 `BuyLedger.store` 會驗到一份可能落後的副本。切換後的備份檢查因此同時取出 `BuyLedger-shared/` 與 `BuyLedger-migration-state.json`，確認共用資料庫能以唯讀開啟、訂單筆數不為 0，且狀態檔的主要來源是共用資料庫；`08` 收尾就做第一次 (依第二輪架構審查，資料安全 Minor 8)。
- 未加密是為了能直接以 `Manifest.db` 取檔；備份含客戶姓名與照片，只存在使用者自己的 Mac，不進 repo、不上傳。
- 備用做法：以 Xcode 安裝同 bundle id 的開發版接管資料容器再下載 container。這會替換手機上的 App 本體，只在 Finder 備份失敗時使用。
- 還原：取出的 store 本身無法寫回 TestFlight 安裝的 App。可行的還原只有兩條，都寫進 `apps/ios/README.md`：整機以 Finder 備份還原 (所有 App 的資料一起回到備份當天)，或先以開發簽章、同 bundle id 的 build 接管 container 再替換 store 檔。Phase 0 演練一次「取出的 store 能被 App 讀取」：把它放進模擬器上 2.5.0 (由 `ios-v2.5.0` tag 建置) 的 container 啟動，確認沒有出現資料庫失敗畫面且訂單清單有資料。這也建立了「真實資料的副本在模擬器上試跑」的管道，`06` 的匯入與 `08` 的切換可以先在模擬器上對副本試跑 (架構審查建議，主對話代選)。
- 2.6.0 不列入要先備份的 build (使用者決定 (2026-12-22))：2.6.0 沒有改 schema，只有之後新合併的訂單、新輸入的主檔費率與新的報價精度不同，裝回 2.5.x 仍照常讀取。
- 決策來源：主對話代定 (計畫的做法經查證不可行)。

### 對照 fixture 的位置與格式

- 放在 `shared/fixtures/parity/`，每個公式主題一個 JSON 檔，共 10 個：`order-summary`、`fee-entry-resolution`、`quote-pricing`、`dashboard-stats`、`insights-stats`、`campaign-summary`、`customer-rows`、`revenue-attribution`、`campaign-auto-close`、`decimal-arithmetic` (副檔名 `.json`)。目錄另有 `README.md` 說明格式與錄製方式。
  - `campaign-auto-close` 以 `Campaign.evaluatingAutoClose(asOf:calendar:)` 計算 (結單日當天仍進行中、隔天 00:00 轉已收單)。`CampaignSummary` 不看結單日也不看狀態，這個案例掛在 `campaign-summary` 下會沒有東西可算 (依架構審查建議，獨立成主題是主對話代選；未採用「在 `campaign-summary` 的案例另開一段輸入輸出」：兩個函式的輸入完全不同，混在同一個主題會讓 Kotlin 端的移植清單看不出它)。
  - `decimal-arithmetic` 錄 Swift 公式用到的基本運算結果：除法後捨入到小數 10 位 (`2/3`、`1/6`、`137/1290` 與它們的負數)、百分比捨入到兩位、正負金額以每種捨入方式取整。Kotlin 的 `LedgerDecimal` 每個函式因此都有 Swift 錄下的期望值，不靠 Kotlin 自己斷言 (依架構審查建議與使用者決定，見「Swift 公式在錄製前明訂捨入」)。
- 位數上限 (依第二輪架構審查 I4，上限的數字主對話代選)：案例輸入的金額、費率與匯率小數最多 5 位 (要放得下 3.666% 的 `0.03666`)、整數最多 12 位，它們的和與乘積因此遠小於 38 位有效數字，Swift 的加、減、乘不會截斷，Kotlin 的精確運算與它逐位相同。「長小數加大整數」的案例 (例如 `999999999999 + 0.0001` = `999999999999.0001`、`999999999999.9999 × 0.0367` = `36699999999.99999633`) 驗的是不丟位，用來抓誤用 `Double` 或替加減乘設精度的寫法。除法的分子分母也在上限內，商由公式捨入。
  - 盤點若發現超過 38 位的舊長小數費率，Swift 的加乘會往零截斷 (實測 `12 × (1/3) + 100000` 得 `100003.9999…`)，與精確運算不同；這類值不進 fixture，由使用者在盤點後決定是否改寫既有資料，那個決定是 `07` 公式對照零不符的前提。
- 檔案形狀：`{ "formatVersion": 1, "subject": "<主題>", "cases": [ { "name": "<案例名>", "input": { … }, "expected": { … } } ] }`。以字典產生的輸出 (例如熱度圖的格子) 寫入 JSON 前依鍵排序，重錄才不會產生無意義的 diff。
- 訂單以 `ParityOrder` 形狀出現在 `input`：欄位名與 `LedgerOrder` 相同 (camelCase)，列舉用現有 raw value 字串，日期用 `dateEpochMillis` (整數毫秒)。備註以短的 ASCII 字串出現，照片以幾個 byte 的代號 (Base64 字串) 出現，讓合併時備註的四種串接分支與照片順序有基準 (依架構審查建議)。
- `Date` 轉 epoch 毫秒一律**捨去到整毫秒** (向下取整)，寫法固定為 `(timeIntervalSince1970 * 1_000).rounded(.down)`，fixture、之後的匯出器、adapter 與 checksum 共用同一個轉換函式。這個寫法來回轉換 220 萬筆都不漂移；以 `timeIntervalSinceReferenceDate` 再加偏移量計算則有 24% 差 1 毫秒 (第二輪審查實測)，所以轉換函式帶來回測試。主對話代選；未採用四捨五入：兩種規則來回都不漂移，捨去對正負值的行為單純。
- 需要「現在時間」或日曆的主題，`input` 帶 `nowEpochMillis`、`timeZone` (IANA 名稱) 與 `firstWeekday`。`firstWeekday` 對 10 個主題的結果都沒有作用：總覽與分析不以週分組，熱度圖 (`InsightsHeatmap.make`) 固定以週一為起點；真正用到它的是訂單篩選的 `OrderDatePeriod.thisWeek`，屬 `12`。欄位仍保留，並以一組只差 `firstWeekday` 的熱度圖案例鎖住「不受影響」(依架構審查建議)。
- 曆法：fixture 只錄西曆 (gregorian)，Kotlin 端也以西曆計算。Swift 的 Dashboard 與 Insights 以 `@Dependency(\.calendar)` 取得裝置曆法，裝置設成民國曆、佛曆或其他曆法時，走勢標籤的年份與「本月」的範圍會不同。遷移後總覽與分析固定以西曆計算 (使用者決定 (2026-12-22))：民國曆、和曆、佛曆的月份邊界與西曆相同，只有裝置設成農曆、伊斯蘭曆等曆法時月份邊界會改變。本 change 不改 Swift 的曆法來源，行為改變在 `10` 把總覽與分析換成 Kotlin Store 時發生。
- 金額與費率一律用**正規化十進位字串**：一般記數法、`.` 為小數點、負數前綴 `-`、不用指數與千分位、去掉小數尾端的 0 與孤立的小數點、零與負零都寫 `0`。這個格式也是 Phase 2 共用資料庫存金額的格式，在這裡先定義一次。
- 解析字串時整個字串必須符合 `-?` 加數字、可帶一個 `.` 與其後的數字，否則視為失敗，不回傳部分結果：Foundation 的 `Decimal(string:)` 會接受開頭能解析的部分 (第二輪審查實測 `"1,5"` 得 1、`"12abc"` 得 12、`"-"` 得 0)，直接用它會把壞資料讀成別的金額。測試支援先檢查格式再交給 `Decimal(string:locale:)` (固定 `en_US_POSIX`)。
- 比例 (毛利率、成長率) 是 Swift 公式捨入到小數 10 位之後的值 (見「Swift 公式在錄製前明訂捨入」)，以正規化字串輸出；不存在的值 (例如上期為 0 時的成長率) 寫 JSON `null`；`OrderSummary` 在零營收時的毛利率是 `0` (現行實作的值)，照錄不改。
- Swift 端以 `Double` 計算的顯示用比例 (`CampaignSummary` 的 `receivedRatio`／`deliveryRatio`、`DashboardStats` 的 `sparkline` 與月目標進度 `goalProgress`、`InsightsCategory` 與 `CampaignProfitRank` 的 `ratio`，用於長條寬度與走勢圖) 不是金額，畫面文字也不由它們推得 (月目標的百分比另錄整數 `goalPercent`)，以 JSON number 記錄；Kotlin 端的比對容許誤差由 `04-kmp-domain-parity` 規定。
- 名稱與排序 (依架構審查建議修正原本的敘述：原文寫四處都經 `localizedStandardCompare`，與程式碼不符)：
  - 經 `localizedStandardCompare` 排序的只有 `LookupNameOrdering` 與 `CampaignSummary` 的客戶分布，結果隨行程語系改變。fixture 名稱一律用 ASCII 英數與空白，數字自然排序的案例 (`Item 2` 排在 `Item 10` 之前) 放在 `campaign-summary`；同一案例內不得有只差大小寫的名稱，因為 `localizedStandardCompare` 把 `item` 排在 `Item` 之前而不是視為相等。中文名稱的排序不進 fixture，由各平台的排序實作負責 (見 `04-kmp-domain-parity`)。
  - 客戶列 (`CustomerRow.aggregate`) 與分析類別 (`InsightsStats.categoryBreakdown`) 現在以字典分組後只依金額排序，同分項目的順序每個行程都可能不同 (審查實測)。改為同分時以名稱排序 (見「同分項目以名稱排序」)，在錄製前改 Swift；這兩個主題的 fixture 因此要含同分案例，驗證第二排序鍵。
  - 總覽的近期訂單依日期降冪、日期相同時依編號 (見「讀取順序在日期相同時依編號」)，`dashboard-stats` 含同日期案例。開團獲利排名在獲利相同時依名稱、再依編號 (使用者決定 (2026-12-23))，`insights-stats` 含同分案例。
  - 涵蓋頭尾有空白與純空白的名稱：開團分布以去頭尾空白後的客戶名分組，類別彙總略過去空白後為空的類別。
- 決策來源：主對話代定 (計畫只說「對照 JSON」)；第 9、10 個主題、備註與照片的代號、毫秒取整、大小寫與同分規則依架構審查建議 (I4、I5、I11、M6、C1)，寫法由主對話代選。替代方案「放在 `apps/ios/BuyLedgerTests/`」未採用，理由見 proposal。

### 錄製與比對共用同一組測試

- `apps/ios/BuyLedgerTests/Parity/` 的 `ParityFixtureTests` 每個主題一個測試：平常模式讀取 `shared/fixtures/parity/` 的 JSON，以現行 Swift 實作重算每個案例並逐欄比對；錄製模式改為把結果寫回同一個檔案。
- 錄製模式只在明確開啟時生效 (環境變數 `BL_RECORD_PARITY_FIXTURES=1`，經 `TEST_RUNNER_` 前綴或測試計畫傳入，以 apply 時實測可行的方式為準)，CI 永遠是比對模式。
- 案例的輸入由測試內的建構函式產生 (字面值)，錄製只負責寫出 `expected`；比對模式也檢查 JSON 裡的 `input` 與建構函式產生的輸入一致，避免有人只改 JSON。
- 讀寫 repo 檔案的方式沿用守門測試讀原始碼的作法 (以測試原始檔路徑推出 repo 根目錄)，所以只在模擬器跑。
- 決策來源：主對話代定。

### 舊 store 盤點離線執行

- `apps/ios/scripts/legacy-store-audit.sh <store 路徑>` 只以 `sqlite3 -readonly` 開啟**備份取出的副本**；路徑含 `/Containers/Data/Application/` (模擬器或 App 正在使用的 container) 時拒絕執行並以非 0 結束，避免對使用中的 store 產生 `-wal` 檢查點等副作用。
- 輸出：每張 SwiftData 表 (`Z<實體名>`) 的筆數；重複的 `ZID` (訂單、開團) 筆數與重複次數；主檔 `ZNAME` 完全相同與只差大小寫的組數 (只輸出組數與名稱長度，不輸出名稱)；`ZSTATUS` 類欄位無法對應現行列舉 raw value 的筆數；`OrderRecord` 各 `Decimal` 欄位在 SQLite 的 `typeof()` 分布；內嵌陣列欄位 (`ZITEMS`、`ZFEEENTRIES` 等) 的儲存型別。
- 另加三項 (依架構審查建議)：
  - 照片張數與總位元組、單張最大位元組：`07` 每天比對時要讀出照片算雜湊，暫停寫入的時間以此估算。
  - `feeEntries` 的費率值 (`value`) 小數位數分布，並分兩級計數 (分級依第二輪架構審查 Minor，主對話代選)：
    - 5 到 14 位：主檔表單過去輸入的百分比只除以 100、不捨入 (例如 3.666% 存成 `0.03666`)，本 change 之後新輸入的不再出現，既有的不改寫；它們是有限小數，兩端加減乘都精確，只記錄筆數。
    - 15 位以上：過去的合併除法留下的長小數。本 change 的捨入只影響之後的合併，不回頭改寫既有資料；這些值參與加乘時可能超過 38 位，兩端結果不同。不為 0 時要不要改寫既有資料由使用者決定 (使用者決定 (2026-12-22)：盤點後再問)。
  - 7 個 `Decimal` 金額欄位的小數位數分布。
  - 內嵌陣列以 SQLite 函式讀不到內容時 (例如存成 binary plist)，先以 `.schema` 與 `typeof()` 確認格式，讀不到的項目在輸出中標明「無法離線計算」，改由 `06` 的 App 內掃描補上，不在腳本內引入其他語言。
- 不輸出客戶姓名、備註、照片內容或任何訂單內容。結論 (數量與分布，不含內容) 寫進 `apps/ios/README.md` 的遷移小節，`05`、`06` 的閘門讀它；只寫在 tasks 紀錄的話，archive 後要到封存目錄找 (依架構審查建議 M9)。
- 腳本用 shell 與系統 `sqlite3`，不引入其他語言的執行環境。
- 決策來源：主對話代定。替代方案「App 內掃描」未採用，理由見 proposal。

### Swift 公式在錄製前明訂捨入

- 問題 (架構審查 C1，實測)：Swift `Decimal` 的除法結果是 38 到 39 位有效數字的截斷值，位數隨運算元改變 (`2/3` 為 38 位、`137/1290` 為 39 位)，Kotlin 用任何單一 `DecimalMode` 都重現不了。合併訂單的加權費率 `110/3000` 在 Swift 是 `0.0366…666`，乘回基準 3000 得 `109.99…998`，`roundDown` 後費用是 109 元，比合併前的 110 元少 1 元。
- 改法 (使用者決定 (2026-12-22)，方向 (a)：在公式層明訂捨入)：
  - 合併訂單的加權費率：先換成百分比、捨入到小數兩位 (中點遠離零)，再除以 100，然後才限制在 [0, 1]。沿用手動輸入費率的 `OrderFeeEntry.replacingValue(withPercentage:)`，`LedgerOrder.mergedValue` 改成以加權值乘 100 呼叫它。合併後的費率最多 4 位小數，乘以金額是有限小數，兩端加減乘都精確。兩筆費率相同，或只有一筆的基準金額不是 0 時，直接沿用那個費率，不加權也不捨入 (使用者決定 (2026-12-23))：否則主檔留下的 3.666% 與 3.666% 合併會變成 3.67%。加權值只在換成百分比時捨入一次；先捨入到 10 位再換百分比會進位兩次：P 10,000,001 × 3.66% 與 S 9,999,999 × 3.67% 的加權值是 `0.036649999995`，直接捨入得 `0.0366`，經 10 位再捨入得 `0.0367` (主對話以 Swift 實測)，這組數字放進測試。
  - 只顯示不保存的比例捨入到小數 10 位 (中點遠離零)：毛利率 (`OrderSummary.margin`、`CampaignSummary.margin`、`DashboardStats` 月合計的 `margin`)、成長率 (`DashboardStats.ratio(current:previous:)`、`InsightsStats.trendRatio`)。報價的預估毛利率由 `OrderSummary.margin` 乘 100 得到，跟著捨入；`DashboardStats.marginDelta` 是兩個已捨入毛利率的差，不另外捨入。
  - 捨入以 `Decimal+Extensions` 新增的一個函式 (小數 10 位、`.plain`) 提供，上列各處共用；零營收的毛利率維持 `0`，上期為 0 的成長率維持 `nil`。
  - 報價建議售價不改：最後進位到 10 元，Swift 的截斷不影響結果，fixture 比對最終值 (使用者決定 (2026-12-22))。
  - 報價的外幣換算改成「金額 ÷ 匯率」(使用者決定 (2026-12-23)，取代 2026-12-22 的「匯率換算不改」)：原本先算匯率倒數再相乘，換算結果剛好是整數新台幣時得到略小的截斷值，以國外刷卡支付金額計算且尾數捨去的費用會少 1 元 (475 日圓以 4.75 換算，1% 費用得 0 元)。匯率也從回應的文字直接解成 `Decimal`，不經過 `Double`：`4.7123` 經過 `Double` 會變成 `4.712299999999998976`，除得盡的金額同樣差一點點。
    - 國外刷卡支付金額先以外幣相加再除一次 (主對話代選，數學上是同一條公式)：商品與當地運費各除一次再相加，兩個截斷值的和仍可能略小於整數。實測 8 種匯率、2,160 組「合計剛好是整百元」的拆法，分開除有 1,380 組少 1 元，相加後再除 0 組。
    - 費用取整前先捨入到小數 10 位 (使用者決定 (2026-12-23)，架構審查發現)：換算除不盡時基準金額是截斷值，費用的精確值剛好是整數仍會少 1 元。15,708 日圓以 4.7124 換算、1.5% 捨去，應為 50 元，原本得 49 元 (在 iOS 27.2 模擬器重現)；4.5000 到 5.0000 的 5,001 個日圓匯率中有 1,667 個會遇到。寫在 `FeeRounding.rounded(_:)`，訂單與報價共用；不取整的費用不受影響。未採用「換算後的金額先捨入到 10 位」：無條件進位的費用可能反過來多 1 元。
    - 匯率頁 (「更多 → 匯率」) 的換算金額也改用同一個函式 (使用者決定 (2026-12-23)，第三次審查發現)：1 台幣 = 4.4 日圓時，33 日圓原本得 `7.4999…`、顯示 7，現在得 7.5、顯示 8，和報價頁相同。
    - `FxRateSnapshot.twdRate` 只用來顯示單價與判斷匯率是否可用，金額不再乘上它。
  - 比對最終值的錄法：外幣除以匯率的商 (商品與當地運費折合新台幣、小計、成本、獲利) 是 38 位截斷值，Kotlin 重現不了每一位。`quote-pricing` 的 `expected` 因此把這些金額捨入到小數 4 位 (中點遠離零，與匯率頁顯示的位數相同) 再寫入，比對時兩端都先捨入再比；建議售價與毛利率照錄。這是測試的比對形式，不改 production (使用者決定 (2026-12-22)，接受主對話代選的 4 位；未採用「只錄建議售價與毛利率」：成本與獲利會完全沒有基準)。
  - 主檔表單 (「更多 → 費用項目」與「訂單來源」) 輸入的百分比與訂單上的輸入同樣捨入到小數兩位再除以 100 (使用者決定 (2026-12-23))：原本 3.666 存成 3.666%、畫面卻顯示 3.67。既有資料不改寫：沒有改動的費率在儲存時維持原值，也不算未儲存的變更。捨入寫成 `Decimal+Extensions` 的一個函式，訂單與兩個表單共用。
- 對現行規格的影響：`order-merge` 的「Merged draft prefill rules」以 MODIFIED 改寫費率一句與範例表；`order-fee-items` 的「A fee entry's amount follows its calculation, base and rounding」以 MODIFIED 加上取整前的捨入；`order-financial-formula`、`analytics-trend-comparison`、`lookup-management` 與 `quote-pricing-formula` 各新增一條需求。
- 對使用者可見的改變：之後的合併，比例費用的金額與手動輸入同樣費率 (3.67%) 時一致。上例費用變成 `3000 × 0.0367 = 110.1`，以捨去計為 110 元 (原本 109)，以進位計為 111 元 (原本 110)；合併後的費用不保證等於合併前兩筆的合計，這是加權後的費率只保留 4 位小數的結果，已在使用者決定的範圍內；兩筆費率相同或只有一筆有基準金額時沿用原費率，費用就等於合計。畫面顯示的百分比只到小數一位，比例的 10 位捨入看不出差別。既有訂單不改寫。
- 放在本 change 是主對話代選 (使用者決定「Swift 先改、再錄 fixture」，fixture 在本 change 錄製)。未採用：另開一個 change 先改公式，會讓 Phase 0 多一次 PR 與 archive，而公式改動只有數行並與 fixture 同時驗證。未採用的公式方向 (使用者未選)：(b) Kotlin 逐位模擬 `NSDecimal` 演算法，成本高且把 Foundation 的實作細節變成跨平台規格；(c) 金額相等、比例只比前 N 位，合併費率的 1 元差仍然存在。

### 同分項目以名稱排序

- 問題 (架構審查 I4，實測)：`CustomerRow.aggregate` 與 `InsightsStats.categoryBreakdown` 以字典分組後只依金額排序，金額相同的項目每個行程、每次重新載入的順序都可能不同，iOS 與 Android 也可能不同，fixture 鎖不住。
- 改法 (使用者決定 (2026-12-22))：金額相同時以名稱排序。
  - 客戶列：依消費總額降冪；相同時依 `LookupNameOrdering.areInIncreasingOrder` 比較客戶名。
  - 分析類別：依累計獲利降冪；相同時依 `LookupNameOrdering.areInIncreasingOrder` 比較類別名 (去頭尾空白後的名稱，與分組用的相同)。
  - 開團毛利排行：依毛利降冪；相同時依同一個函式比較開團名稱，名稱也相同時依編號的 UTF-8 位元組 (使用者決定 (2026-12-23)，原本只靠 `sorted` 的穩定性)。
  - 名稱比較仍分不出先後 (`localizedStandardCompare` 回傳相同) 時，以名稱字串的 Unicode 純量值 (`unicodeScalars`) 逐一比較，讓順序在任何輸入下都固定 (主對話代選；未採用「維持比較結果相同時的原順序」：分組來自字典，原順序本身就不固定)。
  - 在錄製 fixture 前改 Swift，與公式捨入同一組提交 (task 2.3)。`customer-rows` 與 `insights-stats` 的 fixture 放入同分案例 (含數字自然排序的名稱，例如 `Item 2` 與 `Item 10` 同分)，驗證第二排序鍵。名稱仍限 ASCII 英數與空白、同一案例不得有只差大小寫的名稱 (見「對照 fixture 的位置與格式」)。
- Kotlin 端 (`04`)：`CustomerRows` 與類別彙總以注入的 `NameCollator` 比較同分項目，比較結果為 0 時同樣逐 code point 比較 (不用 `String.compareTo`，它比的是 UTF-16 code unit，emoji 等代理對字元的順序不同)；`09` 起的驗收比對同分項目的順序。
- 對現行規格的影響：`customer-summary` 的「Customers screen aggregates orders into per-customer summaries」以 MODIFIED 加入同分規則與情境；分析類別的排序目前沒有規格條文，在 `order-category-assignment` 新增一條需求。
- 對使用者可見的改變：金額相同的客戶與類別改成固定依名稱排列，原本每次載入可能不同。

### 月目標進度以十進位計算後捨去小數

- 問題 (第二輪架構審查 I6，主對話以 Swift 實測)：總覽 hero 卡的百分比是 `Int(value * 100)`，`value` 由 `NSDecimalNumber.doubleValue` 轉成 `Double`。獲利 2,900、目標 10,000 顯示 28%，5,700 顯示 57%；同一個比例在另一端正確捨入成 `Double` 時可能差 1，`1e-12` 的容許誤差測不出畫面不同。
- 改法 (使用者決定 (2026-12-22)：精確計算後捨去小數)：`DashboardStats` 新增整數 `goalPercent`，以 `profit × 100 / goal` 的十進位值往零捨去到整數，再夾在 0 到 100；未設定目標 (0) 時為 0。先乘再除，比例剛好是整數百分比時除得盡，截斷不會少 1。2,900 對 10,000 顯示 29%，999 對 1,000 顯示 99%，獲利為負顯示 0%。
- `GoalProgressFormatStyle` 的輸入由 `CGFloat` 改為整數百分比，不再自己乘 100；`goalProgress` (`CGFloat`) 只留給長條寬度。
- fixture 記 `goalPercent` (整數，完全相等比對) 與 `goalProgress` (JSON number)。
- 對現行規格的影響：`app-settings` 與 `progress-indicator` 只提到目標進度何時顯示與長條樣式，沒有規格寫明百分比怎麼算，在 `analytics-trend-comparison` 新增一條需求 (該規格已涵蓋總覽的月目標進度與基準日期)。
- 對使用者可見的改變：少數百分比比現在多 1 (原本被浮點誤差少算)，其餘不變。
- 決策來源：計算方式是使用者決定 (2026-12-22)；欄位名稱、先乘再除與放置的規格由主對話代選。未採用「四捨五入到整數」：99.9% 會顯示 100%，看起來像已達標 (使用者未選)。

### 讀取順序在日期相同時依編號

- 問題 (第二輪架構審查 I5)：`OrderService.fetchOrders` 只依 `date` 降冪、`CampaignService.fetchCampaigns` 只依 `openDate` 降冪。開團日期只選到日，同一天的開團容易同值；日期相同時 SwiftData 與 SQLite 的順序都沒有保證，`05` 的情境比對與 `07` 每天的讀取探針會把順序不同記成不符，卡住 Phase 3 的閘門，`08` 切換後同日期項目的顯示順序也會改變。
- 改法 (使用者決定 (2026-12-22)：都依編號排序)：日期相同時依 `id` 升冪，以 UTF-8 位元組順序比較。
  - 讀取加第二個 `SortDescriptor(\.id, comparator: .lexical)`。字串的 `SortDescriptor` 預設用 `.localizedStandard`，會把 `ORD-2` 排在 `ORD-10` 之前並隨語系改變，所以要明確指定；若測試顯示 SwiftData 轉成 SQL 後不是位元組順序，改在讀出後以下面的比較函式排序。
  - App 內另有三處把同一份資料重新依日期排序：`OrderDateSection.group` 的同日訂單、`DashboardStats.recentOrders` 與 `CampaignWritesFeature` 儲存後的清單。它們改用同一個比較函式 (放在 `Core/Domain`)，新增或編輯後的順序才與重新載入後相同 (主對話代選；未採用只改兩個讀取：新訂單插在清單最前面，同日期的項目會在下次載入時換位置)。
  - Kotlin 的查詢用同一規則 (`05`)：SQLite 以 `BINARY` collation 比較 UTF-8 文字，與位元組順序相同；`05` 的 `repository-scenarios` 放同日期案例。
- 開團清單畫面的排序不變：`campaign-management` 已規定開團日期相同時依名稱排列，由 `CampaignListFeature` 在分組時套用。
- 對現行規格的影響：訂單與開團的讀取順序目前沒有任何規格條文 (`campaign-management` 只管清單畫面，`customer-summary` 只管客戶列)，新增 `ledger-read-order` 規格。
- 決策來源：規則是使用者決定 (2026-12-22)；比較函式的寫法、記憶體內三處一併套用與新規格的位置由主對話代選。

### SwiftData schema 凍結在 V19

- 從本 change 合併起到 3.0.0 之後移除 SwiftData 為止，不再新增 `VersionedSchema`、不改任何保留版本的形狀。匯入器 (`06`) 只對應 V19，雙寫 (`07`) 與反向寫回 (`08`) 都假設 V19 不變。
- 遷移期間若需要新欄位或新表，等 `08-primary-store-switch` 之後只在共用資料庫 (SQLDelight 的 `.sqm`) 新增；SQLite 為主之前出現的資料形狀需求，先記成待辦，不做。
- 決策來源：主對話代定。理由：匯入、雙寫與寫回三處都要對應 SwiftData 的形狀，形狀一變三處都要改，且每改一次就多一個要驗證的遷移路徑。

### 階段閘門與收尾順序

- 閘門補強 (寫進 `kmp-migration-governance` 的「Each phase starts only after its entry gate is met」，標題不變、改內文)：
  - Phase 4：互通結論要涵蓋 sink 回呼與二進位內容的傳遞 (架構審查 I1、I2，`09` 至 `11` 的非同步平台介面與 `06` 起的照片都依賴它們)，以及宣告在 `:bridge` 以外模組的介面與型別能否由 Swift 實作與使用 (第二輪架構審查 C1，`09` 至 `13` 依賴它)；公式對照 (以裝置上的實際資料分別用 Swift 與 Kotlin 公式計算) 零不符 (架構審查 I7，`07` 在遷移狀態頁實作並在 `:bridge` 加診斷入口，`04` 相應放寬「不提供 Swift 呼叫公式的 API」的 Non-Goal)；Phase 4 採用的 LeoKit 版本已發佈並符合計畫的深色與 Dynamic Type 要求 (架構審查 M13)。
  - Phase 6：除了原本的「切換後至少兩個 build、兩週沒有回退」，含最後一個 Phase 4 change (`12`) 的 build 要走完一輪完整代購 (開團、接單、對帳，含照片與合併)，期間每天的比對都相同 (架構審查 I-19)。不設天數門檻 (使用者決定 (2026-12-22))。
  - Phase 5：在 `13-finalize-ios-3-0-0` 合併並 archive 之後開始 (使用者決定 (2026-12-22))，Android 綁定的共用介面不再隨 TCA 與共用 Store 共存而變動；Phase 5 不卡 Phase 6。
- 收尾固定順序 (架構審查 I10)：以 build 收尾的 change 依序做：PR 同時帶實作與版號、build 號的變更 → 合併進 feature branch → 從 feature branch 打包並標 tag → 使用者在有正式資料的手機上確認 → 最後才 archive (從 feature branch 切出短命分支，以自己的 PR 合併)。已發佈 build 的修正走 `kmp/phase-<n>-fix-<m>`，只遞增 build 號。原本 `04`、`07`、`08` 的 tasks 是先 archive、合併並刪除 phase branch，再改版號與實機確認，Spectra 的 archive 前提與實機確認失敗時的承接都不成立。Phase 0 沒有 build，本 change 不走打包與實機確認兩步。
- 回退目標的 90 天期限 (架構審查 I9、`05`–`08` 審查 I17)：寫成獨立需求「Every rollback target build stays installable」，續期方式與「切換前的版本只剩 2.7.0 能回退」的規則見「TestFlight build 只從 feature branch 出」。
- 發版腳本 (架構審查 I8)：寫成獨立需求「The upload script enforces where a build comes from」，由本 change 修改腳本。
- 決策來源：閘門與順序的內容依架構審查建議，寫法與放置位置由主對話代選；Phase 5 的時點是使用者決定 (2026-12-22)。既有需求「Migration work flows through one feature branch and per-phase branches」不改：`13` 以 MODIFIED 改寫它，fix 分支與 archive 分支以新需求補充，不與它衝突。

### 開 PR 前的獨立審查與代選決定的紀錄

- 使用者決定 (2026-12-22)：開發、測試、驗證盡量全自動，只在真正需要使用者決定時才問；代選的每一項都記錄項目、理由與替代或更佳做法；每個 phase 發 PR 前都要以 `/code-review` 由獨立子代理審查，與架構有關時另由 `fable-arch-reviewer` 獨立審查。
- 寫成兩條獨立需求，後續 change 不必各自改 tasks 就受它約束：「Every pull request of a phase branch is reviewed independently before it opens」與「Decisions made on the user's behalf are recorded for later review」。
- 「與架構有關」的判斷條件 (主對話代選)：新增或改動模組與依賴方向、跨模組或跨平台共用的介面與型別、資料與畫面狀態的流向或歸屬、兩個平台都會讀的檔案格式。條件明確，不靠每次臨場判斷；符合任一項就審。未採用「每個 PR 都跑架構審查」：只改文字或測試的 PR 沒有可審的架構。
- 代選決定集中寫在各 change 目錄的 `decisions.md` (主對話代選)：一個檔案就能逐項 review，也會隨 change 封存。未採用「散寫在 `tasks.md` 各 task 底下」：項目多時要逐條翻找；規劃階段已寫在本檔各節「決策來源」的項目不搬過去，`decisions.md` 只在開頭指回本檔。
- 仍保留給使用者的事項：財務公式、會改動或刪除既有資料的處置、新的外部服務與帳號、無法自動化的裝置操作、上傳 TestFlight 與把 build 設為過期，以及合併 PR。審查與測試通過後的提交、推送與開 PR 由主對話直接進行 (使用者決定 (2026-12-23))。

### 規格是遷移規則在 repo 內的依據

- `kmp-migration-governance` 規格寫規則，root `README.md` 的「KMP 遷移 (3.0.0)」小節寫給人看的摘要並指向規格，root `CLAUDE.md` 只加兩條硬規則 (遷移期間的分支與 build 來源；開 PR 前的獨立審查與代選決定的紀錄)。
- Claude Docs 的計畫文件保留為決策歷史，本 change 不回頭修改它。

## Implementation Contract

- **遷移治理**：`kmp-migration-governance` 規格涵蓋分支命名、PR 粒度、TestFlight build 來源與 tag、版本號、需要事先備份的 build 與還原演練、各階段進場條件、發版腳本的檢查、回退目標的期限、階段收尾順序、開 PR 前的獨立審查與代選決定的紀錄。驗收：規格通過 `spectra validate`；root `README.md` 的摘要與規格一致，`CLAUDE.md` 的新條目只有兩條。
- **Swift 公式捨入**：`Decimal+Extensions` 新增比例捨入函式 (小數 10 位、`.plain`)，`OrderSummary`、`CampaignSummary`、`DashboardStats` 的毛利率與 `DashboardStats.ratio`、`InsightsStats.trendRatio` 都經它；`LedgerOrder.mergedValue` 的比例費用改經 `OrderFeeEntry.replacingValue(withPercentage:)`。驗收：新增的測試斷言毛利 137／營收 1290 得 `0.1062015504`、上期 300 本期 100 的成長率得 `-0.6666666667`、P 1000 × 5% 與 S 2000 × 3% 合併得費率 `0.0367`；P 10,000,001 × 3.66% 與 S 9,999,999 × 3.67% 合併得費率 `0.0366`；既有的合併與公式測試依新規則更新期望值後 0 失敗，每一處改動的期望值在紀錄列出新舊值。
- **月目標進度**：`DashboardStats.goalPercent` 對獲利 2,900／目標 10,000 為 `29`、5,700／10,000 為 `57`、999／1,000 為 `99`、超過目標為 `100`、負獲利與未設定目標為 `0`；hero 卡文字由它組成，`GoalProgressFormatStyle` 不再接收小數。
- **讀取順序**：同一日期、編號為 `b`、`A`、`a10`、`a2` 的四筆訂單，`fetchOrders` 回傳的順序為 `A`、`a10`、`a2`、`b`，開團的 `fetchCampaigns` 相同；`OrderDateSection`、`recentOrders` 與儲存開團後的清單得到相同的順序。
- **輸入費率的捨入**：費用項目表單與訂單來源表單輸入 3.666% 時保存 `0.0367`；既有的 `0.03666` 沒有改動，或只改選付款方式時維持原值，也不算未儲存的變更。
- **報價換算**：475 日圓以 4.75 換算剛好是 100 元、捨去的 1% 費用是 1 元；15,708 日圓以 4.7124 換算、捨去的 1.5% 費用是 50 元；API 回應的 `4.7123` 讀成 `Decimal` 後等於 `4.7123`。
- **開團毛利排行**：毛利相同的 `Item 10`、`Item 2` 依序為 `Item 2`、`Item 10`；名稱也相同時依編號。
- **同分以名稱排序**：`CustomerRow.aggregate` 與 `InsightsStats.categoryBreakdown` 在金額相同時依 `LookupNameOrdering.areInIncreasingOrder`，再相同時依 Unicode 純量值。驗收：新增的測試以兩個消費總額相同的客戶 `Bob`、`Amy` 斷言順序為 `Amy`、`Bob`，以兩個獲利相同的類別 `Item 10`、`Item 2` 斷言順序為 `Item 2`、`Item 10`；同一組輸入重算 20 次順序不變。
- **備份流程**：`apps/ios/README.md` 新增「KMP 遷移期間的裝置備份」小節，寫明 Finder 未加密備份、`Manifest.db` 查詢 (`SELECT fileID, relativePath FROM Files WHERE domain = 'AppDomain-com.leoho.BuyLedger' AND relativePath LIKE 'Library/Application Support/BuyLedger.store%'`)、取檔位置 (`<備份>/<fileID 前 2 碼>/<fileID>`)、驗證指令、保存位置規則與兩條還原路徑。驗收：主對話照小節在使用者授權下實際做一次，記錄是否取得可開啟的副本；取出的副本放進模擬器上以 `ios-v2.5.0` 建置的 2.5.0 (422) 後，App 開啟沒有資料庫失敗畫面且訂單清單有資料。小節另寫明切換 (`08`) 之後要多取 `BuyLedger-shared/` 與狀態檔，第一次實際執行由 `08` 收尾負責。
- **對照 fixture**：10 個 JSON 檔符合上面的形狀；`ParityFixtureTests` 在比對模式下全部通過；暫時改動任一公式 (例如 `OrderSummary` 的成本加總) 會讓對應測試失敗，還原後以檔案雜湊確認一致。案例涵蓋 spec「Fixture cases cover the boundaries of every subject」列出的每一項；`customer-rows` 與 `insights-stats` 含同分案例，順序依名稱 (見「同分項目以名稱排序」)。
- **嚴格解析**：正規化字串的解析對 `1,5`、`12abc`、`-`、`.5`、`1e3`、前後帶空白與空字串都失敗，對 `100.00`、`-0.5`、`0` 成功。
- **正規化十進位字串與時間**：Swift 端提供只給測試與之後匯入器使用的轉換 (`Decimal` → 字串；`Date` → 捨去到整毫秒的 epoch 毫秒)，在 `en_US_POSIX`、`zh_Hant_TW`、`de_DE` 三種 `Locale` 下對同一組值輸出完全相同的字串；例子：`100.00` → `100`、`-0.50` → `-0.5`、`0.000` → `0`、`1234567.891` → `1234567.891`。
- **盤點腳本**：`legacy-store-audit.sh` 對 `SchemaMigrationTests` 產生的 V19 測試 store 副本執行成功並輸出上述各項 (含照片張數與位元組、費率與金額的小數位數；離線讀不到的項目標明「無法離線計算」)；對 App container 路徑執行時拒絕並以非 0 結束；輸出不含任何客戶姓名或備註 (以含已知姓名的測試 store 執行後 grep 驗證)。結論寫進 `apps/ios/README.md` 的遷移小節。
- **發版腳本**：`upload-testflight.sh` 在目前分支不是 `features/kmp-3.0.0` 時拒絕打包，`BUILD_INPUTS` 含 `shared`，上傳成功後印出要打的 `ios-v<版本>-b<build 號>`。驗收：在 phase branch 上暫時改動 `shared/fixtures/parity/README.md` 後執行，腳本在打包前以非 0 結束並列出該路徑；還原後在 phase branch 上執行，以分支檢查的訊息結束；兩次都沒有產生 archive。上傳時 build 號沒有大於所有本機的 `ios-v*-b*` tag 時同樣拒絕。
- **schema 凍結**：`schema-migration-plan` 規格加入凍結需求；`.claude/rules/ios-data-layer.md` 的「Schema 與遷移」加一條指向它的硬規則。
- **佈局**：`monorepo-layout` 規格與 README 佈局說明改為 `shared/` 已存在 (目前只有 `fixtures/`)、`apps/android` 仍是保留目錄。
- **範圍外**：Gradle、Kotlin、App 內掃描、修正舊資料 (含長小數費率)、TestFlight build。

## Risks / Trade-offs

- [Finder 未加密備份含個資，存在 Mac 上] → 只存在使用者自己的 Mac、不進 repo；`apps/ios/README.md` 寫明保存位置與遷移結束後的刪除時點 (3.0.0 上架並觀察兩週後)。
- [Swift 公式若在遷移期間被修正，fixture 要重錄] → 比對測試會失敗並指出主題；重錄後 Kotlin 端 (`04` 之後) 也要跟著過，兩份實作的改動放在同一個 PR。
- [公式捨入改變之後合併的費用金額] → 只影響新的合併，既有訂單不改寫；改變的金額與手動輸入同樣費率時相同，例子寫進 `order-merge` 規格。2.6.0 不改 schema，不列入安裝前要備份的 build (使用者決定 (2026-12-22))。
- [盤點發現 15 位以上的長小數費率] → 本 change 不改寫既有資料；筆數不為 0 時由使用者決定處理方式，結論交給 `06` 與 `07` 的閘門 (影子期的 checksum 可能因它報不符)。
- [同分改依名稱排序會改變現行的顯示順序] → 只影響金額相同的客戶與類別，改成固定順序；`customer-summary` 與 `order-category-assignment` 的規格寫明，fixture 以同分案例驗證。
- [同日期項目的順序改變] → 只影響日期完全相同的訂單與開團，改成固定依編號排列；開團清單畫面仍依名稱排列，不受影響。
- [月目標百分比多 1 讓快照或既有測試不同] → task 2.4 逐一核對，只接受與新規則相符的差異。
- [錄製模式的開關方式依 `mobilebuildmcp` 是否傳遞環境變數而定] → task 3.1 先實測傳遞方式，記錄可用的指令；不可行時改用只在本機存在的旗標檔 (`shared/fixtures/parity/.record`，列入 `.gitignore`)。
- [盤點只看到備份當下的資料] → 匯入器仍要在 App 內自己掃描一次 (`06`)；離線盤點只用來決定處置規則，不取代執行期掃描。
- [其餘 14 個 change 暫存在本機的 `.git/spectra-app/`，不在任何 commit 內] → task 1.1 開工時先複製一份到使用者指定、repo 以外且有備份的位置 (架構審查 M9)；feature branch 上逐一取回後才進版控。

## Migration Plan

本 change 的 production 改動只有公式捨入、主檔表單輸入費率的捨入、報價與匯率頁的外幣換算、匯率的讀取、月目標進度與排序規則，不動資料與 schema，隨 Phase 1 的 2.6.0 出貨，本身沒有部署步驟。分支建立 (task 1.1) 是後續所有 change 的前提。回退：Phase 0 沒有 build；2.6.0 出問題時依 `02`、`04` 的回退方式裝回 2.5.0 (422)，這些改動不影響既有資料。

## Open Questions

以下由使用者決定，決定前依括號內的暫定做法：

- 盤點若發現 15 位以上小數的費率，要不要改寫既有資料？(盤點後再問，使用者決定 (2026-12-22)；決定前不改寫)。目前只盤點了開發機；平常記帳的 iPhone 15 Plus 最晚在 `06` 開工前盤點，到時再問。

盤點結果若出現計畫沒預期的異常 (例如 `Decimal` 存成字串以外的型別、重複的開團編號)，在 README 的遷移小節記錄後交給 `06-legacy-store-import` 開工前的閘門處理。
