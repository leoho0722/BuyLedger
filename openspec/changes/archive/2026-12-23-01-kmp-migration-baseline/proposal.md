## Summary

KMP 遷移的第 0 階段：在動任何資料或建置設定之前，先把遷移的治理規則 (分支、TestFlight build、備份與還原、階段閘門、收尾順序)、Swift 公式的捨入規則與對照 fixture，以及舊 SwiftData store 的唯讀盤點準備好，讓後面 14 個 change 有共同的起點與證據。

## Motivation

計畫文件「BuyLedger 轉換 Kotlin Multiplatform 計畫」(Claude Docs，2026-12-13) 把 3.0.0 的轉換分成 Phase 0 到 6，使用者 2026-12-22 決定拆成 15 個依序編號的 change，git 流程採一條 feature branch 加每個階段一條 phase branch。現在缺四樣東西，後面每個階段都會用到：

- **共同的遷移規則沒有落在 repo 裡**：分支怎麼切、TestFlight build 從哪裡出、哪些 build 安裝前要先備份、備份怎麼還原、回退用的 build 會在 90 天後過期、進入下一階段的條件與階段收尾的順序，現在只寫在 Claude Docs 或還沒寫。接手的 agent 讀不到，也沒有規格可以驗收。
- **Swift 公式的除法沒有明訂捨入，Kotlin 無法逐位對齊**：架構審查 (2026-12-22) 以主機 Swift 實測，`Decimal` 除法是截斷且位數不固定 (`2/3` 得 38 位的 `0.666…666`、`137/1290` 得 39 位)。合併訂單的加權費率會被存起來再乘上基準，Kotlin 依任何固定精度重算都可能讓費用金額差 1 元。使用者 2026-12-22 決定在公式層明訂捨入，Swift 先改、再錄 fixture。
- **Swift 公式沒有可以拿來對照的基準**：Phase 1 要把訂單損益、費用、報價、總覽、分析、開團與客戶彙總的公式搬到 Kotlin，計畫要求「先由現有 Swift 實作產生一份對照 JSON，Kotlin 逐筆比對」。基準要在 Swift 還是唯一實作時錄好，之後 Swift 公式若被改動也要讓測試轉紅。
- **舊資料的實際狀況沒有人看過**：資料表沒有唯一性約束，可能已有重複的訂單編號或主檔名稱；`Decimal` 在 SwiftData 底層 SQLite 怎麼存、費率有沒有超過 4 位小數、照片有多少張多大，也沒有確認。所有舊資料只在使用者一台裝置上，匯入器 (Phase 2) 與影子期比對的設計要先知道這些事實。

另外，計畫寫「每次裝會改變資料流程的 build 前，先用 Xcode 下載一份 App container」。2026-12-22 查證：App 是從 TestFlight 安裝的，沒有開發簽章 (get-task-allow)，Xcode 與 `devicectl` 都存取不到它的 container，這道保險要換成可行的做法。

計畫寫於 2026-12-13，依據的是 2.4.0 與 schema V17；現況是 2.5.0、schema V19 (floor V16)，多了 `FeeItemRecord` 共 9 張表，`OrderRecord` 的費率欄位已換成內嵌的費用清單。本 change 以現況為準。

資料安全條件：本 change 的 production 改動只有公式與輸入費率的捨入、報價與匯率頁的外幣換算、匯率的讀取、月目標進度的算法與排序規則，不改寫任何既有資料；之後新合併的訂單存下最多 4 位小數的費率 (兩筆費率相同或只有一筆有基準金額時沿用原費率，位數不變)，比例只在計算時捨入到小數 10 位、不保存；金額相同的客戶與分析類別改成依名稱排列，日期相同的訂單與開團依編號讀出，月目標百分比以十進位計算後捨去小數 (皆為使用者決定 (2026-12-22))。這些改動隨 2.6.0 出貨 (Phase 0 不出 build)。回退方式：revert 本 change 的公式提交；已裝 2.6.0 時從 TestFlight 裝回 2.5.0 (422)，2.6.0 存下的 4 位小數費率在舊版照常讀取與計算。

## Proposed Solution

- **遷移治理規格與文件**：新增 `kmp-migration-governance` 規格，寫明 feature branch `features/kmp-3.0.0`、各階段 phase branch、每個子 change 一個 PR 合回 feature branch、所有提交都經 PR 進 feature branch、TestFlight build 只從 feature branch 出 (遷移期間 main 不出 build)、版本號規劃、上傳腳本的分支與 build input 檢查、回退用 build 的到期日與續期、需要事先備份的 build、各階段進場條件、階段收尾的固定順序、開 PR 前的獨立審查與代選決定的紀錄；root `README.md` 與 `CLAUDE.md` 只放指向規格的摘要。
- **裝置備份與還原**：在 `apps/ios/README.md` 寫下「安裝會改變資料流程的 build 前」的備份步驟 (未加密的 Finder 本機備份，從備份的 `Manifest.db` 取出 `BuyLedger.store` 驗證可以開啟)，以及還原的做法；Phase 0 實際演練一次：把取出的 store 放進模擬器上 2.5.0 的 container 啟動，確認 App 讀得到資料。
- **Swift 公式在錄製前明訂捨入**：合併訂單的加權費率以百分比捨入到小數兩位 (中點遠離零，與手動輸入費率同規則)；毛利率 (訂單、開團、總覽月合計) 與成長率 (總覽 KPI、分析趨勢) 在公式層捨入到小數 10 位 (中點遠離零)。對應規格 `order-merge`、`order-financial-formula`、`analytics-trend-comparison` 一併修改。
- **費率與外幣換算的三項修正** (使用者決定 (2026-12-23))：合併兩筆相同費率、或只有一筆有計費基準時沿用原費率；主檔表單輸入的費率與訂單同樣捨入到百分比兩位，既有資料不改寫；報價與匯率頁改以「金額 ÷ 匯率」換算，國外刷卡支付金額先相加再除。對應規格 `order-merge`、`lookup-management`、`quote-pricing-formula`。
- **同分項目以名稱排序**：客戶列與分析類別金額相同時，以主檔名稱的排序規則排列，再相同時依字串碼位 (使用者決定 (2026-12-22))；fixture 因此能放同分案例。對應規格 `customer-summary` 與 `order-category-assignment` 一併修改。
- **月目標進度與讀取順序**：總覽的月目標百分比改以十進位計算後捨去小數 (2,900／10,000 顯示 29%，現在因浮點誤差顯示 28%)；訂單與開團的讀取在日期相同時依編號排序，讓 SwiftData、SQLite 與兩個平台的順序相同。對應規格 `analytics-trend-comparison` 修改、`ledger-read-order` 新增。
- **Swift 公式對照 fixture**：在 `shared/fixtures/parity/` 放 10 個主題的 JSON (輸入與期望輸出)，由 `BuyLedgerTests` 的錄製測試以捨入後的 Swift 實作產生；平常執行時同一組測試重算並比對，Swift 公式改動但 fixture 沒更新就失敗。新增 `decimal-arithmetic` 主題記錄公式用到的十進位運算結果，`campaign-auto-close` 主題記錄依結單日自動收單的規則。金額一律是與語系無關的正規化十進位字串。
- **舊 store 唯讀盤點**：新增 `apps/ios/scripts/legacy-store-audit.sh`，只對從備份取出的副本執行，輸出各表筆數、重複的訂單編號與主檔名稱、無法對應列舉的 raw value、`Decimal` 欄位的實際儲存型別與小數位數分布、照片張數與總位元組；不輸出客戶姓名或備註。結論寫進 `apps/ios/README.md` 的遷移小節，供 `06-legacy-store-import` 與 `07-shadow-dual-write` 設計使用。
- **SwiftData schema 凍結在 V19**：遷移期間不再新增 SwiftData 版本，資料形狀的變動一律等到共用資料庫上線後在 SQLDelight 做；寫進 `schema-migration-plan` 規格。
- **`shared/` 正式出現**：fixture 是第一份跨平台內容，`monorepo-layout` 規格與 README 的佈局說明跟著改成 `shared/` 已存在、`apps/android` 仍保留未建立。

本階段不出 TestFlight build；production 改動只有公式捨入、主檔表單輸入費率的捨入、報價與匯率頁的外幣換算、匯率的讀取、月目標進度與排序規則。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **Phase 0 也出一個 TestFlight build，在 App 內掃描重複資料**：掃描邏輯在 Phase 2 的匯入器裡本來就要做，提早放進 App 只多一份會被淘汰的程式碼；對備份副本離線執行就能得到同樣的事實，而且零風險。
- **對照 fixture 放在 `apps/ios/BuyLedgerTests/`**：Kotlin 端也要讀，放在 iOS 測試目錄會讓共用模組依賴平台目錄，違反 `apps/` 與 `shared/` 的分工。
- **Kotlin 逐位模擬 `NSDecimal` 的 128-bit 尾數演算法，公式不改**：成本高，而且把 Foundation 的實作細節變成跨平台規格，Android 也沒有不依賴 Swift 的定義。使用者 2026-12-22 未採用。
- **金額要求完全相等、比例只比對前 N 位**：改動最少，但合併費率會被存起來再乘上基準，費用金額仍會差 1 元，還是要搭配費率捨入。使用者 2026-12-22 未採用。

## Impact

- Affected specs: `kmp-migration-governance` (新)、`financial-formula-parity` (新)、`ledger-read-order` (新)、`schema-migration-plan`、`monorepo-layout`、`order-merge`、`order-financial-formula`、`analytics-trend-comparison`、`customer-summary`、`order-category-assignment`、`lookup-management`、`quote-pricing-formula`、`order-fee-items`、`campaign-analytics-surfaces`
- Affected code:
  - Modified: `README.md`、`CLAUDE.md`、`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`.claude/rules/ios-data-layer.md`、`.claude/rules/ios-unit-tests.md`、`apps/ios/scripts/upload-testflight.sh`、`apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift`、`apps/ios/BuyLedger/Core/Domain/OrderSummary.swift`、`apps/ios/BuyLedger/Core/Domain/OrderFeeEntry.swift`、`apps/ios/BuyLedger/Core/Domain/FxRateSnapshot.swift`、`apps/ios/BuyLedger/Core/Domain/FeeRounding.swift`、`apps/ios/BuyLedger/Core/Domain/LookupNameOrdering.swift`、`apps/ios/BuyLedger/Core/Domain/CustomerTier.swift`、`apps/ios/BuyLedger/Core/Networking/ExchangeRate/ExchangeRateLatestResponse.swift`、`apps/ios/BuyLedger/Features/Quote/Presentation/`、`apps/ios/BuyLedger/Features/FX/Presentation/Root/FxFeature.swift`、`apps/ios/BuyLedger/Features/Lookups/Presentation/`、`apps/ios/BuyLedger/Core/Domain/CampaignSummary.swift`、`apps/ios/BuyLedger/Core/Extensions/Decimal+Extensions.swift`、`apps/ios/BuyLedger/Features/Dashboard/Domain/DashboardStats.swift`、`apps/ios/BuyLedger/Features/Insights/Domain/InsightsStats.swift`、`apps/ios/BuyLedger/Features/Insights/Domain/CampaignProfitRank.swift`、`apps/ios/BuyLedger/Features/Customers/Presentation/Root/CustomerRow.swift`、`apps/ios/BuyLedger/Features/Dashboard/Presentation/Formatting/GoalProgressFormatStyle.swift`、`apps/ios/BuyLedger/Features/Dashboard/Presentation/Root/Views/DashboardHeroCard.swift`、`apps/ios/BuyLedger/Features/Orders/Data/OrderService.swift`、`apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrderDateSection.swift`、`apps/ios/BuyLedger/Features/Campaigns/Data/CampaignService.swift`、`apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignWrites/CampaignWritesFeature.swift`，以及斷言舊除法結果與舊排序的既有單元測試
  - New: `shared/fixtures/parity/` (JSON fixture 與說明)、`apps/ios/BuyLedgerTests/Parity/` (錄製與比對測試)、`apps/ios/scripts/legacy-store-audit.sh`、`apps/ios/BuyLedger/Core/Domain/` 的讀取順序比較函式
  - Removed: 無
