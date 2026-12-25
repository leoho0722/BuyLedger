## Summary

Phase 4 最後一段：把「訂單」分頁 (13 個 Feature)、主檔目錄的載入與 App 最外層的導覽換掉。訂單依葉節點先行 (合併 → 編輯 → 詳情)，最後一次換掉樞紐 (訂單容器、清單、「更多」、Root、啟動、App 鎖、失敗畫面)；導覽與呈現交給每個視窗一份的 Swift `AppCoordinator` 與各分頁的 Coordinator (沿用 `ios-dev-kit`，使用者決定 (2026-12-22))，啟動判斷以平台中立的準備結果交給 Kotlin `AppSessionStore`。完成後移除 TCA，Phase 4 結束。

## Motivation

`09` 至 `11` 完成後，只剩訂單、主檔目錄與最外層還是 TCA。訂單是寫入最多、畫面最複雜的部分；最外層的 `RootFeature` 持有啟動流程、分頁與跨分頁的導覽。把它們放在最後，是因為所有葉節點都已經是 Kotlin Store，最外層只需要換「誰呈現宿主」。

架構審查 (2026-12-22) 指出原順序先換容器會出現「Kotlin 父層、TCA 子層」、導覽與呈現狀態的歸屬互相矛盾、啟動判斷把只屬 iOS 的舊資料邏輯帶進 Android、照片位元組放進狀態、UI 測試種子仍靠 SwiftData 匯入；這一批依此重排，移除 TCA 之後，Presentation 採用 `ios-dev-kit` 的 MVVM + Coordinator，由 Kotlin Store 取代 ViewModel，Swift 端改以 init 注入並移除 swift-dependencies (使用者決定 (2026-12-22))。

資料安全條件：寫入經 Kotlin 提交佇列，並由 Swift 的寫入協調者寫回 SwiftData (到 `13` 才停止)；每組換 Store 後以該組的寫入操作確認兩邊 checksum 相同；照片只以路徑跨界，顯示前核對雜湊；過期的存檔不寫入，衝突時保留使用者的輸入。回退方式：revert 本 change 的 PR 或裝回前一個 3.0.0 build 或 2.8.0。這個 build 要走完一輪完整代購 (含照片與合併) 且每天比對相同，才開始 `13`。

## Proposed Solution

- 開工前：核對 `ios-dev-kit` 的 Coordinator 規則；規格以需求標題逐份盤點。
- UI 測試的種子經 Kotlin 直接寫進共用資料庫 (`:bridge` 的 Debug 入口)，SwiftData 種子只留給指定 `-BLUITestMigration` 的匯入與切換路徑。
- 依序四組：
  1. 合併。
  2. 編輯、選項與照片 (照片在平台端正規化後以路徑送入，狀態只放參照；存檔自己經 repository)，並加入訂單衝突畫面：表單在寫入成功後才關閉，衝突時列出不同的欄位，使用者可以帶著輸入以最新內容繼續或捨棄 (`09` 交接)。
  3. 詳情。
  4. 樞紐：`OrderListStore`、`AppCoordinator` 與各分頁的 Coordinator、`AppSessionStore` (啟動、App 鎖與失敗畫面) 與 `AppLaunchPreparer`；刪除 `LookupCatalogFeature` 與 Root 的開團投影；資料遷移狀態頁改成薄的 SwiftUI；移除 TCA、共存期間的重新載入與已無呼叫者的 Service 組成，以 App 自有的 modifier 取代 TCA 的焦點綁定；以真的訂單清單重跑按鍵量測並刪除 `09` 的合成 Store；視覺數值掃描收尾；留下的 Swift 程式碼改以 init 注入，由 `App/` 的組裝根組裝。
- 導覽不變式以 `AppCoordinatorTests` 守住，被刪的 TCA 測試逐一對照。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **保留原順序 (先換訂單容器) 並先設計反向宿主**：反向宿主只用兩三個提交就丟，成本高於葉節點先行。
- **全 App 一份 `AppCoordinator`**：兩個視窗會為同一張 sheet 各建一個編輯 Store 卻共用一份呈現狀態。
- **啟動判斷整段放進 Kotlin**：Android 會帶進只屬 iOS 舊資料的判斷；改成平台準備加平台中立的結果。
- **舊 TCA 留到下一個 build 穩定才刪**：兩套並存的維護與守門成本高；回退改靠 revert PR 或裝回前一個 build。
- **衝突時自動合併，或提供直接覆寫**：前者可能存進使用者沒看過的金額組合，後者會蓋掉使用者沒有修改的欄位。
- **保留 swift-dependencies 給剩下的 Swift 程式碼**：離開 TCA 之後要自己以 `withDependencies(from:)` 傳遞覆寫，漏包不容易發現；剩下的物件大多在啟動時組裝一次，init 注入就夠。
- **另立 `AppShell` 與各分頁的 Router**：職責和 `ios-dev-kit` 的 Coordinator 相同，兩個平台又要各記一套名稱。

## Impact

- Affected specs: `ai-order-summary`、`analytics-trend-comparison`、`app-layer-boundaries`、`app-localization`、`app-settings`、`campaign-analytics-surfaces`、`campaign-calendar-reminder`、`campaign-management`、`campaign-write-ordering`、`condition-readability`、`destructive-action-safeguard`、`keyboard-dismissal-paths`、`kmp-shared-module`、`leokit-adoption`、`lookup-management`、`motion-preference-adaptation`、`navigation-path-integrity`、`order-editor-options`、`order-filter-sheet`、`order-photo-attachments`、`order-row-summary`、`order-write-integrity`、`order-write-ordering`、`persistence-failure-recovery`、`shared-ledger-database`、`shared-presentation-store`、`sheet-dismissal-safeguard`、`swift-export-interop`、`test-guard-effectiveness`、`text-input-ergonomics`、`ui-test-element-identity`、`ui-test-launch-harness`
- Affected code:
  - New: 訂單、啟動與導覽相關的 Kotlin Store 與測試、`:capabilities` 的 `AppLaunchPreparer` 與 `PhotoNormalizationSpec`、Swift `AppCoordinator` 與各分頁的 Coordinator、`AppCoordinatorTests`、`MigrationLaunchPreparerTests`、`:bridge` 的 Debug 種子入口與共用的種子設定
  - Modified: `shared/capabilities/`、`shared/data/` (`OrderRepository`)、`shared/presentation/` (含 `Destination` 新增的 case)、`shared/bridge/`、`apps/ios/BuyLedger/App/` (含 UI 測試 harness)、`apps/ios/BuyLedger/Features/` (Orders、App、More、Campaigns、Lookups)、`apps/ios/BuyLedger/Core/Migration/`、`apps/ios/BuyLedger/Shared/`、`apps/ios/BuyLedger.xcodeproj` (移除 TCA 套件與 swift-dependencies)、`apps/ios/BuyLedgerTests/`、`apps/ios/BuyLedgerUITests/`、`.claude/rules/`、`apps/ios/CLAUDE.md`、`apps/ios/README.md`、`README.md`、`shared/CLAUDE.md`
  - Removed: 所有 TCA reducer 與其 TCA 測試、`LedgerChangeClient`、`LedgerChangeFeed`、`LedgerRefreshGate`、`Shared/SharedStore/TCA/`、`09` 的合成訂單清單、Service 的 `Shared…Adapter`、無引用的 `Core/Domain` 型別、`swift-composable-architecture` 與只被它使用的套件、`swift-dependencies`、`DependenciesTrait`
