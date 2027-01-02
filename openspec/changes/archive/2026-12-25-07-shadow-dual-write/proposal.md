## Summary

匯入完成後，App 的每一次訂單、開團與主檔寫入同時經 Kotlin repository 寫進共用資料庫 (SwiftData 仍是唯一的讀取來源)。每次寫入比對兩邊的結果與回傳內容，每天第一次回到前景時比對兩邊的資料集 checksum、逐筆雜湊、控制總額與讀取結果；不符時保留差異紀錄，再以 `06` 的單一清空入口就地清空並重建共用資料庫。2.7.0 同時是 `08` 之後的回退目標，本 change 加入「回退落地程序」：裝置曾以共用資料庫為主要來源時，先以共用資料庫對齊 SwiftData 再恢復影子雙寫。狀態頁顯示影子期統計與公式對帳結果，作為 Phase 3 與 Phase 4 的進場依據。本 change 合併後出 2.7.0。

## Motivation

計畫要求 Phase 3 (共用資料庫成為主要來源) 之前，有至少兩週、涵蓋一次完整代購週期、零不符的影子期。影子期要證明的是：Kotlin repository 在真實使用下，對每一個操作寫出與讀出的結果都與 SwiftData 相同。

做法上，雙寫是「同一個領域操作經 Kotlin repository 再做一次」，不是把 SwiftData 的結果複製過去；這樣不符才代表 Kotlin 的寫入語意有差異，而不是複製程式的錯誤。Swift 的三個資料庫 Service (`OrderService`、`CampaignService`、`LookupService`) 本來就是由閉包組成的 TCA 依賴，可以直接以組合方式加上第二個寫入目標，Feature 不需要改動。

2.7.0 上架後程式碼就凍結，卻是 `08` 到 `12` 期間唯一能回退到 SwiftData 的 build。架構審查 (2026-12-22) 指出：回退時 SwiftData 可能落後於共用資料庫，原設計的 2.7.0 會把共用資料庫清掉重建，回退期間的寫入在再升級時也會被對齊刪掉 (C1、C2)。所以回退落地程序、主要來源標記的寫法與寫入序號都必須在本 change 定案。

資料安全條件：SwiftData 仍是使用者看到的資料；共用資料庫的寫入失敗或不符不會讓使用者的操作失敗，只會被記錄並觸發重建；是主要來源或尚未落地的共用資料庫只會被移開保留，不會被清空；沒有任何情況會以空的一邊清空另一邊。依 `kmp-migration-governance`，2.7.0 發佈前使用者先做一次 Finder 本機備份。回退方式：從 TestFlight 裝回 2.6.0，SwiftData 資料完整。

## Proposed Solution

- 三個資料庫 Service 各新增 `swiftData(...)` (現有實作)、`Shared…Adapter` (呼叫 Kotlin repository) 與把兩者組合起來的 `…Mirror`。有鏡像能力的 build 一律組成鏡像，每次寫入由寫入協調者依當下的許可決定要不要在共用資料庫重做；不在依賴第一次求值時決定。`CurrencyMetadataService` 不鏡像 (含網路與過期判斷，不在 checksum 內)。
- 寫入順序由獨立的寫入協調者以先進先出的佇列保證：SwiftData 完成的順序就是共用資料庫收到的順序；共用資料庫的寫入在背景執行，不延遲使用者操作，卡住時也不擋存檔。每一筆寫入前後以持久化的「寫入意圖序號」、「已套用序號」與「未解決的不符」標記，啟動時有疑點就立刻比對，佇列遺失另以 `queueLost` 計數，與語意不符分開。
- 匯入、重建與比對取快照走同一個寫入佇列；取得快照後的共用資料庫寫入先保留，匯入提交或比對確認相同後依序套用，影子期從一致的狀態開始。
- 每次寫入比對結果分類與回傳內容；每天第一次回到前景 (與狀態頁的「立即比對」) 比對兩邊的 checksum、逐筆雜湊、依幣別的控制總額，以及讀取操作 (`fetchOrders`、`fetchCatalog`、`fetchCampaigns`、`countOrders`、`fetchReminderLinks`) 在兩端的結果與順序。寫入只等 SwiftData 的列快照與讀取探針，共用資料庫的讀取與照片雜湊都在寫入恢復之後。
- 不符時先記下差異的編號與欄位名 (不含值)，再經 `06` 的 `LedgerReset` 就地清空後重匯。SwiftData 沒有任何訂單而共用資料庫有時不重建，由使用者選擇還原或維持空白。
- 回退落地程序：啟動時狀態檔顯示共用資料庫為主要來源時，依序寫冷備份、補回缺少的照片檔、以共用資料庫對齊 SwiftData (`ReverseAlignment` 從 `08` 提前到本 change)、驗證兩邊 checksum、把狀態改回 SwiftData、恢復影子雙寫。共用資料庫不在、打不開、沒有匯入完成標記，或是空的而 SwiftData 不是時，停在阻擋畫面，不落地也不自動重匯；連續兩次沒完成時使用者可以改用 SwiftData 的資料繼續。
- 公式對帳：狀態頁與 `:bridge` 的診斷入口以同一份資料比較 Swift 與 Kotlin 公式層的每筆訂單結果，以及每個有訂單月份的總覽統計 (字串金額)，作為 `kmp-migration-governance` Phase 4 閘門的「公式對帳零不符」依據。
- 狀態頁顯示影子期開始時間、天數、寫入次數、比對次數、不符次數、佇列遺失次數、最後比對時間與結果、公式對帳結果、最近的落地紀錄；Crashlytics 在每次比對後記錄一次不含個人內容的摘要。
- Phase 2 收尾：版號 2.7.0，依 `kmp-migration-governance`「Each phase closes in a fixed order」的順序合併、上傳、標 tag、使用者實機確認後才 archive。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **把 SwiftData 寫完的結果複製到共用資料庫**：實作最簡單，但只能證明複製程式正確，無法證明 Kotlin repository 的寫入語意與 Swift 相同。
- **secondary 與 primary 同步執行、任一失敗就讓操作失敗**：使用者會因共用資料庫的問題而無法記帳；影子期的目的是觀察，不能影響使用。
- **回退時直接以 SwiftData 重建共用資料庫**：原設計。SwiftData 落後時會刪掉只存在於共用資料庫的寫入 (架構審查 C1)。
- **曾為主要來源的共用資料庫每次不符都移開再重建**：落地驗證通過後它不再是唯一的副本；每次移開都多一份含照片的目錄，而且要在執行中更換資料庫連線。
- **只靠記憶體中的寫回佇列保證一致**：App 被終止時佇列遺失，要等隔天比對才發現；改以持久化序號在啟動時偵測。
- **每次寫入後都比對整個資料集的 checksum**：要讀全部照片算雜湊，成本與資料量成正比；改為每次寫入比對結果與回傳內容、每天比對一次完整資料。

## Impact

- Affected specs: `shadow-dual-write` (新)、`migration-diagnostics`、`telemetry-transparency`、`legacy-store-import`、`persistence-failure-recovery`、`ui-test-launch-harness`、`app-lock`、`kmp-migration-governance` (`08` 至 `12` 可以在觀察期間先開發，合併與出 build 仍等條件成立)
- Affected code:
  - Modified: `apps/ios/BuyLedger/Features/Orders/Data/OrderService.swift`、`apps/ios/BuyLedger/Features/Campaigns/Data/CampaignService.swift`、`apps/ios/BuyLedger/Features/Lookups/Data/LookupService.swift`、`apps/ios/BuyLedger/Core/Migration/` (引擎的影子模式、比對、重建、落地、狀態檔序號)、`apps/ios/BuyLedger/App/` (組裝根)、`apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/`、`apps/ios/BuyLedger/Core/Telemetry/TelemetryService.swift`、`apps/ios/BuyLedger/Resources/Localizable.xcstrings`、`shared/bridge/` (repository 與公式對帳的 Swift 可呼叫入口)、`shared/bridge/api/BuyLedgerShared.swift-api.txt`、`shared/migration/` (影子期統計、對齊用的差異計算)、`apps/ios/BuyLedger.xcodeproj/project.xcproj` (版號 2.7.0)、`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`.claude/rules/ios-data-layer.md`
  - New: `apps/ios/BuyLedger/Core/Migration/Mirroring/` (寫入協調者與序號)、`Core/Migration/Comparison/`、`Core/Migration/Alignment/`、`Core/Migration/Launch/`、`Core/Migration/Formula/`、各 Service 旁的 adapter、組合與探針 (`Features/*/Data/`)、對應的單元測試
  - Removed: 無
