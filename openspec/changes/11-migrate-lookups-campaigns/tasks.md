KMP 遷移第 11 個 change (Phase 4 第三段)，在 `kmp/phase-4-shared-presentation-11` 實作，自 `10` 的 PR 分支頂端切出。

**分工**：實作者為主對話；審查者規則同 `01` tasks 開頭；UI 部分依 `ios-hig-ui-ux` skill 檢查。每個提交各自一道審查閘門。

**提交與 PR**：審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；CI 與審查都通過後，合併進 `features/kmp-3.0.0` 的 PR 由主對話合併，合併進 `main` 的由使用者決定 (`kmp-migration-governance`「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

**task 數超過 15 的理由**：共 20 個。五組各兩個提交 (換 Store、套 LeoKit) 是 `09` 定下的固定節奏，分組依架構審查以「畫面連同所有子層」重排後仍是五組；另有開工閘門、平台能力、寫入帶基底與寫入失敗的處理 (`09` 交接，要在第一個會寫入的 Store 之前完成)、文件、驗收、整體審查與收尾。

**平行組**：task 依序勾選與提交，撰寫可以平行。共用的父層檔案 (`MoreFeature.swift`、`RootFeature.swift`、`CampaignFeature.swift`)、字串目錄、介面清單與守門清單只由主對話改，其餘檔案不重疊：

- 2.2 的 Kotlin 部分與 2.4 (`:domain`) 不必等 `10` 完成；它們只改 `shared/data/` 與 `shared/domain/`。
- A 組先寫共用的新增表單規則；B、C1 (訂單來源)、C2 (費用項目) 之後可以同時寫，各在自己的子套件與畫面目錄。
- D、E 組由同一位實作者寫 (同改 `Features/Campaigns/`)，換 Store 在同一個提交；可以和 A 至 C 組同時進行。

各 task 改的檔案：

- 2.1：`shared/capabilities/`、`shared/presentation/` 的 `CampaignReminderReconciler`、`apps/ios/BuyLedger/Features/Campaigns/Data/` 的平台實作、`App/` 組裝根。
- 2.2：`shared/data/` 的 `CampaignRepository`、`LookupRepository` 與它們的 iosMain 入口、`shared/fixtures/parity/repository-scenarios.json`、`Features/Campaigns/` 與 `Features/Lookups/` 的 Service 和呼叫端、對應的 Swift 與 Kotlin 測試。
- 2.4：`shared/domain/` 的開團規則與 `shared/data/` 讀取開團的排序。
- 2.3：`apps/ios/BuyLedger/Core/Platform/SharedStoreFaultReporter.swift`、`RootFeature.swift`、`Localizable.xcstrings`、`shared/data/` 的寫入介面與提醒連結的查詢來源、`shared/bridge/src/iosDebugMain/`、`App/Testing/`。
- 3.x 至 7.x：各組的 `shared/presentation/` Store、`apps/ios/BuyLedger/Features/Lookups/` 或 `Features/Campaigns/`、父層檔案、snapshot 參考圖、`VisualTokenScanTests` 的允許清單；7.1 另改 `RootFeature.swift` (開團投影)。
- 8.1：`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`shared/CLAUDE.md`。

**每組的固定步驟**：同 `10` tasks 開頭 (換 Store 提交與套 LeoKit 提交，各自審查通過後提交)；另外每組換 Store 後，以該組的寫入操作確認共用資料庫與 SwiftData 的 checksum 相同 (design「Implementation Contract」的寫回項目)。

## 1. 開工閘門

- [x] 1.1 依 design「開工、合併與收尾順序」核對開工條件：`10` 的 PR 已開，CI 與獨立審查都通過；本分支自它的分支頂端切出。`09` 的觀察期、`10` 的合併與實機確認都不擋開工，在 8.4 合併前核對。`09`、`10` 的 PR 之後又有修正時，併入本分支並重跑受影響的測試。驗證：紀錄列出 `10` 的 PR 與切出的提交。
- [x] 1.2 [after: 1.1] (要先知道 `09`、`10` 實際採用的寫法) 核對已定案的審查項目和 `09`、`10` 的 PR 內容一致，不一致時以 `/spectra-ingest` 修改後才進 2.1。結論在 design：主檔表單的持有者與寫入 (「主檔的表單併入管理畫面的 Store」)、還在 Swift 的開團規則與重名檢查 (「還在 Swift 的開團規則」)；以過期的內容存檔已由「開團與主檔的寫入帶基底」處理。採用的理由與替代做法在 `decisions.md`。驗證：design 點名的 `09`、`10` 型別與寫法都存在於本分支；`spectra validate` 通過。

## 2. 平台能力

- [x] 2.1 [after: 1.2] (審查項目先定案) 依 design「行事曆與系統設定放在 `:capabilities`」新增 `CalendarReminderScheduler`、`SystemSettingsOpener` 與 Swift 實作 (`Features/Campaigns/Data/`)，加進 `IosPlatformBindings` 的裝置分組；`:presentation` 新增 `CampaignReminderReconciler`。驗證：Swift 實作的單元測試 (以假的底層 Service) 涵蓋權限狀態、建立、更新、移除、失敗分類與取消；`CampaignReminderReconcilerTest` 涵蓋存檔後建立或更新、刪除後移除；Koin `verify()` 通過；`LayerBoundaryTests` 0 失敗。
- [x] 2.2 [after: 2.1] (同改 `Features/Campaigns/Data/`；要在任何 Kotlin Store 寫入開團與主檔之前完成) 依 design「開團與主檔的寫入帶基底」修改 `CampaignRepository`、`LookupRepository` 的寫入函式、iosMain 入口 與 Swift 轉接層 (Service 的介面與 TCA 的行為不變)，以獨立的提交送審。讓 `shared-ledger-database` 的「Campaigns and lookup items are written on top of the content the caller saw」與修改後的「Repository writes match the Swift services」成立。驗證：每個改過的函式有基底相同、不同、已刪除的測試，衝突時資料庫不變、寫回只推進序號；刪除開團時以資料庫目前的名稱改寫訂單；日期差 1 毫秒的往返測試；`repository-scenarios` 移除 design 列出的六個情境後兩邊 0 失敗；`09` 的寫入函式對照表測試通過；轉接層的測試涵蓋內容被改過時以最新內容當基底、項目已不存在時回報寫入失敗。
- [x] 2.3 [after: 2.2] (寫入介面宣告在 2.2 改過的函式上) 依 design「畫面關閉後的寫入失敗」與「寫入失敗的測試接縫」：`StoreRuntime.lateFailureCount` 與 `Effect.Commit` 的 `lateFailure`、Root 顯示 alert；`CampaignEdits` 與 `LookupEdits`、`:presentation` 不可引用 repository 的檢查、三個啟動參數對應的故障入口、`LedgerQueries` 的 `reminderLinks` 屬性。讓 spec「A write that fails after its screen closed is reported to the user」成立。驗證：Root 測試涵蓋沒有 sheet 時立刻顯示、有 sheet 時等它關閉、連續兩次失敗只顯示一個；`StoreTest` 涵蓋關閉後失敗時次數加一、`LOG_ONLY` 不加、畫面還開著時不加；`checkModuleLayers` 的測試涵蓋違規與合規的原始碼；`zh-Hant` 與 `en` 都有字串；`LayerBoundaryTests` 0 失敗。
- [x] 2.4 [after: 1.2] (審查項目先定案；和 2.2 改的檔案不同) 依 design「還在 Swift 的開團規則」在 `:domain` 新增已結單的判斷、開團的顯示順序、訂單的顯示編號與開團重名檢查，`CampaignRepository.fetchCampaigns` 改用同一條排序。驗證：Kotlin 測試涵蓋每一條規則，重名檢查含新增同名、改成同名、名稱沒變、前後空白與正規等價的名稱；`grep` 確認排序規則在 `shared/` 只有一份。

## 3. A 組：主檔管理

- [x] 3.1 [after: 2.3] (寫入帶基底與關閉後失敗的通知要先就緒) 依 design「以畫面連同所有子層分組，開團分頁的導覽留在 TCA」的 A 組與「主檔的表單併入管理畫面的 Store」換 Store：`LookupManagementStore` (併入新增與改名表單) 與宿主，三個管理畫面共用的新增表單規則寫成純函式，寫入依「寫入歸屬與 Root 流程的改接」的共同規則使用 `Effect.Commit`；依「第一次 Kotlin 寫入的回歸測試」新增 `SharedWriteThenTCAEditTests` 的類別改名兩個案例 (等與不等重新載入)。讓 spec「A change from a shared store reloads the matching TCA state」的類別改名與不等重新載入兩個情境，「A form backed by a shared store closes only after its write has succeeded」對主檔表單成立，以及 `lookup-management` 修改後的「Lookup item management operations are preserved across platforms」、「Lookup data has a single source shared by every consumer」與「Adding a lookup kind is a compile-time obligation」對類別與對帳狀態成立 (付款方式在 4.1、訂單來源與費用項目在 5.1)。驗證：依「每組的固定步驟」；Store 測試涵蓋寫入失敗與衝突時保留輸入、送出後同一輪關閉仍寫入；回歸測試 0 失敗。
- [x] 3.2 [after: 3.1] (同一組畫面，接上共用 Store 之後才套) A 組套 LeoKit。驗證：依「每組的固定步驟」；UI automation 實測新增、改名、刪除類別後訂單編輯的類別選項更新 (截圖紀錄)。

## 4. B 組：付款方式

- [x] 4.1 [after: 3.2] (沿用 A 組的新增表單規則，提交依序) B 組換 Store：`PaymentMethodManagementStore` (併入新增與編輯表單、更正；更正的確認前讀筆數、確認後寫入兩次呼叫分開)；`SharedWriteThenTCAEditTests` 加更正後在 TCA 編輯訂單的兩個案例 (等與不等重新載入)。讓 spec「A change from a shared store reloads the matching TCA state」的更正情境成立。驗證：依「每組的固定步驟」；回歸測試 0 失敗。
- [x] 4.2 [after: 4.1] (同一組畫面，接上共用 Store 之後才套) B 組套 LeoKit。驗證：依「每組的固定步驟」；UI automation 實測付款方式新增、編輯與更正的確認與筆數 (截圖紀錄)。

## 5. C 組：訂單來源與費用項目

- [x] 5.1 [after: 4.2] (前一組通過才提交) C 組換 Store：`OrderSourceManagementStore`、`FeeItemManagementStore` (各併入自己的新增與編輯表單)；刪除 TCA 的 `LookupAddFormFeature` 與 `LookupPresentationQueue` (最後一個使用者已搬走)。費率依 design「主檔表單的費率」處理。讓 `lookup-management` 修改後的「Fee items have their own management screen」與「Order sources carry fees and accepted payment methods」成立。驗證：依「每組的固定步驟」；Kotlin 測試涵蓋 `lookup-management`「Rates saved from the lookup editors keep two percentage decimals」的全部情境，含只改選付款方式與捨入後才落在允許範圍的費率；保存值的規則只有 `:domain` 一個函式 (期望值沿用 `FeeItemEditFormFeatureTests` 與 `OrderSourceEditFormFeatureTests`)；`grep -rnE "LookupAddFormFeature|LookupPresentationQueue" apps/ios/BuyLedger` 沒有結果。
  - spectra-exclude: lookup-management / A new kind does not compile until its differences are supplied | 編譯期的保證：`:data` 與 `:domain` 以列出每個種類的 `when` 對映，少一種時無法編譯，測試執行時觀察不到
  - spectra-exclude: lookup-management / Cascade contains no per-kind branching at the call site | 程式碼結構的規定，由審查確認；改名的結果由 `RepositoryScenariosParity` 逐種類驗證
- [x] 5.2 [after: 5.1] (同一組畫面，接上共用 Store 之後才套) C 組套 LeoKit。驗證：依「每組的固定步驟」；UI automation 實測費用項目改名後訂單費用名稱更新、訂單來源設定 (截圖紀錄)。

## 6. D 組：開團編輯表單

- [x] 6.1 [after: 5.2] (前一組通過才提交) D 組換 Store：`CampaignEditFormStore` 與 destination 宿主；依 design「寫入歸屬與 Root 流程的改接」與「還在 Swift 的開團規則」自己存檔並檢查重名，提醒請求以輸出帶出。提醒由 E 組的清單 Store 執行，所以和 7.1 在同一個提交換過去，7.1 完成時一起勾選。驗證：依「每組的固定步驟」。
- [x] 6.2 [after: 6.1] (同一組畫面，接上共用 Store 之後才套) D 組套 LeoKit。驗證：依「每組的固定步驟」；UI automation 實測開團新增與編輯 (截圖紀錄)。

## 7. E 組：開團清單、詳情與提醒

- [x] 7.1 [after: 6.2] (和 6.1 同一個提交) E 組換 Store：`CampaignListStore` (併入清單寫入與自動收單)、`CampaignDetailStore` (帶參數的工廠，併入詳情寫入)；提醒的協調由 `CampaignListStore` 執行；`CampaignFeature` 精簡成路由並新增 `CampaignRouterTests`；依「資料同步沿用 `09` 的重新載入，Root 自行載入開團投影」把 `CampaignLoadFeature` 移到 Root，拿掉自動收單與 `.delegate(.contentApplied)`，保留 `LedgerRefreshGate`，自動收單只在該節寫明的兩個時機執行，開團已不存在時由詳情送出要求關閉的輸出；`Destination` 加 `CampaignDetail`、`CampaignForm`；依「行事曆與系統設定放在 `:capabilities`」把表單與詳情的提醒請求由路由的 effect 經 `handle.host.send(intent)` 送給清單 Store；依「寫入歸屬與 Root 流程的改接」接上改名、刪除、收款狀態與深連結，刪除 `refreshDateContexts` 對開團的寫入；刪除 `CampaignListFeature`、`CampaignDetailFeature`、`CampaignEditFeature`、`CampaignWritesFeature`、`CampaignReminderFeature` 與其 TCA 測試。讓 spec「Campaigns are closed automatically in one place during coexistence」、修改後的「Automatic transition from ongoing to closed at the close date」與「A shared store and its parent communicate through defined channels」成立。驗證：依「每組的固定步驟」；`CampaignListStoreTest` 涵蓋 design「Implementation Contract」的自動收單各項；重名檢查的測試涵蓋新增同名、改成同名、名稱沒變、前後空白與讀取清單失敗；`CampaignRouterTests` 涵蓋清單的 view 不在畫面上時提醒請求恰好送到一次、開團被另一條路徑刪除時詳情關閉；各 Store 測試涵蓋寫入失敗與衝突時保留輸入；Root 的 `CampaignLoadFeature` 測試斷言沒有寫入。
  - spectra-exclude: campaign-write-ordering / No unread failure carrier remains | 狀態型別內容的規定，由審查確認；每種失敗都有說明文字由「Silent failure is not possible」的測試驗證
- [x] 7.2 [after: 7.1] (同一組畫面，接上共用 Store 之後才套) E 組套 LeoKit。驗證：依「每組的固定步驟」；UI automation 實測開團結算、刪除與訂單歸屬、從總覽點開團進入詳情、詳情內切換收款狀態後訂單分頁同步、建立提醒與權限拒絕時的引導 (截圖紀錄)。

## 8. 文件、驗收與收尾

- [x] 8.1 [after: 7.2] (文件寫最終狀態) 更新 `apps/ios/README.md`、`apps/ios/CLAUDE.md`、`shared/CLAUDE.md` (已搬的模組、平台能力一覽、開團分頁的路由與自動收單的位置)。依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：主對話內容審查；紀錄寫明結論。
- [x] 8.2 [after: 8.1] (驗收在文件完成後的最終狀態上跑) 主對話跑全部 iOS 單元測試、snapshot、受影響的 UI 測試類別 (主檔管理、開團、寫入失敗、Root 導覽與訂單編輯，類別名稱列在紀錄) 與 `cd shared && ./gradlew check`；依 design 的風險處理，以實際資料的副本在模擬器把每個開團與主檔項目原樣存回。驗證：全部 0 失敗且執行數大於 0；原樣存回全部成功 (只記筆數)，副本已刪除。
- [x] 8.3 [after: 8.2] (審查最終的整體 diff) 審查本 change 的整體 diff (分工見本檔開頭)，確認各組之間沒有遺漏的共用程式碼與重複的寫入路徑。驗證：審查結果與取捨寫進紀錄。
- [ ] 8.4 [after: 8.3] (審查後才能合併與出 build) 依 design「開工、合併與收尾順序」：開 PR (實作與版號、build 號改動，描述寫明要先合併 `10` 的 PR) → 核對合併條件：`10` 已合併並封存，它的 build 使用者已實機確認；使用者回報 `09` 的 build 起狀態頁的使用天數、比對次數、不符次數與寫入次數 (至少三天、不符 0，訂單、開團含行事曆提醒、主檔各至少改過一筆)，不符時停止並以 `/spectra-debug` 追查提交佇列；在 App Store Connect 查 2.7.0 與前一個 3.0.0 build 的 TestFlight 到期日，早於本 change 預定出 build 日加 14 天的，依 `kmp-migration-governance`「Every rollback target build stays installable」先重新上傳 → CI 通過後由主對話合併進 feature branch → 使用者做 Finder 本機備份 (這是第一個由 Kotlin Store 直接寫入帳本的 build，依 `kmp-migration-governance`「A device backup precedes every build that changes the data flow」要先備份；步驟見 `apps/ios/README.md`)，主對話確認備份可用 → 從 feature branch 出 3.0.0 的下一個 build，使用者確認後上傳並標 tag → 使用者實機確認主檔與開團 → 在短命分支 archive 並開 PR，由主對話合併。驗證：紀錄寫明每項合併條件的數字與兩個回退目標的到期日；PR 的 CI 通過；紀錄寫明備份日期，以及取出的共用資料庫與舊 store 的訂單筆數；使用者實機確認 (使用者回報)；archive 的 PR 合併。
