## Summary

Phase 4 第三段：把「更多」分頁下的主檔管理 (類別、付款方式與更正、訂單來源、費用項目，共 10 個 Feature) 與「開團」分頁的清單、詳情、編輯與提醒換成 Kotlin Store 並改用 LeoKit。這是第一批由 Kotlin Store 直接寫入帳本資料的 feature；寫入經 `09` 建立的 Kotlin 提交佇列，SwiftData 反向寫回照常由 Swift 執行。搬畫面之前先處理 `09` 交接的兩件事：開團與主檔的寫入改帶基底，以及畫面關閉後才失敗的寫入要告知使用者。開團分頁的路徑與呈現佇列留在 TCA，到 `12` 換成 Swift 的 `CampaignsCoordinator`。

## Motivation

`09`、`10` 搬的 feature 都不寫帳本資料。主檔與開團的畫面會新增、改名、刪除主檔與開團，並連帶改寫訂單，所以這一批要驗證三件事：

- Kotlin Store 直接寫入時，和 TCA 的「訂單」分頁 (到 `12` 才搬) 經 Service 的寫入共用同一個提交佇列與順序，寫回也照這個順序。本 change 是這個佇列第一次承接 Kotlin Store 的寫入，和佇列本身一起在 `12` 的 build 確認。
- Kotlin 端寫入主檔或開團後，仍是 TCA 的畫面 (訂單清單、訂單編輯的選項) 會重新載入；拿舊內容存檔時會被拒絕，不會把 Kotlin 的變更蓋掉。
- 開團與主檔自己也有同樣的問題：現在的整筆存檔、改名與刪除相信呼叫端傳入的內容與名稱。兩邊都能寫入之後，要先改成和資料庫比對。

架構審查 (2026-12-22) 指出原分組與實際的 TCA 父子關係不符、Root 的開團投影與收款狀態的寫入歸屬沒有決定、依實體類型的重新載入會被去重略過；這一批依此重排。

同時帶出兩個平台能力：行事曆提醒 (EventKit) 與開啟系統設定。

資料安全條件：寫入一律經提交佇列，反向寫回與每天的比對、對齊沿用 `08`、`09`；本 change 不新增寫入操作的種類，既有的開團與主檔操作改帶基底，內容不同時不寫入；開團自動收單在共存期間只在一處執行。回退方式：裝回前一個 3.0.0 build 或 2.8.0，SwiftData 因寫回而完整。

## Proposed Solution

- 資料同步沿用 `09` 的變更序號與重新載入；Root 自行載入開團投影 (只讀)，自動收單只由 Kotlin 的開團清單執行，每次啟動判斷一次，跨日時再判斷。
- 寫入帶基底 (搬畫面之前的獨立提交)：開團的存檔與改名、費用項目、訂單來源與付款方式的更新都在交易內和開啟表單時的內容比對，不同時不寫入並回報衝突；刪除開團時由交易讀出目前的名稱。
- 寫入失敗的告知：畫面在寫入成功後才關閉；使用者先離開而寫入後來失敗時，由 Root 顯示一次通知。
- 平台能力 (`:capabilities`)：`CalendarReminderScheduler`、`SystemSettingsOpener`，Swift 實作在 `Features/Campaigns/Data/`；提醒的協調是共用的 `CampaignReminderReconciler`，由開團清單的 Store 執行，表單與詳情的請求經路由送給它 (父層請求的第一次使用)。
- 依序五組搬移 (每組兩個提交：換 Store、套 LeoKit)，以畫面連同所有子層為一組：
  - A：主檔管理、新增與改名表單 (第一次 Kotlin 寫入，加回歸測試)。
  - B：付款方式管理 (併入更正) 與編輯表單。
  - C：訂單來源與費用項目的管理與編輯表單，之後刪除 TCA 的新增表單。
  - D：開團編輯表單。
  - E：開團清單 (併入載入的自動收單與清單寫入)、詳情 (併入詳情寫入)、提醒的協調；`CampaignFeature` 精簡成路由。
- 寫入歸屬：主檔與開團由 Kotlin Store 寫入；收款狀態切換在 `12` 之前仍交給訂單的 `OrderWritesFeature`。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **Kotlin Store 經平台介面呼叫 Swift Service 寫入**：寫入路徑繞回 Swift 再進 Kotlin，Android 也得實作同樣的介面，且 `12` 搬完訂單後 Swift Service 本來就要移除。
- **主檔與開團一起換 Store、一起套 LeoKit**：一個提交跨 18 個 Feature，審查與回退都困難；依計畫逐組兩步。
- **本 change 就建立 Swift 的 `CampaignsCoordinator`**：Root 仍是 TCA，深連結要從 TCA 呼叫非 TCA 的物件，`12` 又要改一次。
- **只靠重新載入避免過期覆寫**：擋不住已開啟的表單，也擋不住重新載入套用前的存檔。

## Impact

- Affected specs: `shared-presentation-store`、`shared-ledger-database`、`campaign-management` (自動收單的時機、讀不到訂單時仍列出開團)、`campaign-write-ordering` 與 `order-campaign-assignment` (存檔失敗顯示在表單上)、`campaign-analytics-surfaces` (自動收單的時機、點開團找不到時的去處)、`lookup-management` (存檔失敗顯示在表單上、改名後由各畫面重新讀取、還沒讀到時不顯示筆數與空狀態)
- Affected code:
  - Modified: `shared/capabilities/`、`shared/data/` (開團與主檔的寫入函式、寫入介面、提醒連結的查詢來源)、`shared/presentation/`、`shared/bridge/`、`shared/fixtures/parity/repository-scenarios.json`、`apps/ios/BuyLedger/Core/Platform/SharedStoreFaultReporter.swift`、`apps/ios/BuyLedger/App/Testing/` (寫入失敗的注入)、`apps/ios/BuyLedger/Resources/Localizable.xcstrings`、`apps/ios/BuyLedger/Features/Lookups/`、`apps/ios/BuyLedger/Features/Campaigns/` (含 `Data/` 的平台實作、精簡後的 `CampaignFeature`)、`apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift` 與 `RootNavigationOperations.swift`、`apps/ios/BuyLedger/Features/More/Presentation/Root/MoreFeature.swift`、`apps/ios/BuyLedger/App/` (組裝根)、`apps/ios/BuyLedgerTests/` (對應測試與 snapshot 參考圖)、`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`shared/CLAUDE.md`
  - New: 主檔與開團的 Kotlin Store 與測試、`CampaignReminderReconciler`、`CampaignAutoCloseSchedule`、`SharedWriteThenTCAEditTests`、`CampaignRouterTests`
  - Removed: 主檔管理的 10 個 TCA Feature (`LookupAddFormFeature` 在 C 組) 與開團的 `CampaignListFeature`、`CampaignDetailFeature`、`CampaignEditFeature`、`CampaignWritesFeature`、`CampaignReminderFeature` 及其 TCA 測試
