## Why

訂單費用目前寫死為刷卡、平台、金流三種「收款 × 比例」，每張訂單都要手動重填，也記不了包材費這類固定金額成本。三種費用的來源其實各不相同：刷卡費是國外採購刷卡產生的，平台費由銷售平台決定，金流費由平台採用的金流業者決定。本 change 是自訂費用項目拆分的第二段 (前置為 `01-fee-prep-refactor`)，先建立費用項目、訂單來源設定與訂單的費用快照，並把既有資料遷移過去；訂單與報價改用它們留給 `03-order-quote-fee-entries`。

## What Changes

- 新增「費用項目」主檔：使用者自訂名稱、算法 (固定金額或比例)、比例基準 (國外刷卡支付金額或收款)、尾數處理 (無條件進位、四捨五入、無條件捨去、不處理)、預設值，以及「新訂單自動帶入」開關；有自己的管理畫面。
- 訂單來源主檔可以設定平台費等費用，以及它接受的付款方式和每個「訂單來源 + 付款方式」組合的金流費；訂單來源的動作改為「編輯」。
- 訂單來源與費用項目改名時就地更新；撞到既有名稱時詢問是否合併。費用項目的改名、合併與刪除連動訂單來源設定與訂單上的費用快照。
- 訂單新增一張費用清單 (`feeEntries`)，每一項都是帶入當下的完整快照；主檔之後的變更不回溯既有訂單。本 change 只建立與保存這張清單，訂單公式仍沿用舊費率欄位，到 `03-order-quote-fee-entries` 才改用它。
- 新增費用金額計算、帶入與切換規則、名稱排序與同名費用合成的純函式，給後續的訂單、報價、合併與成本圖表共用。
- SwiftData schema 升到 V18：從既有訂單自動建立三個費用項目與所有出現過的組合 (費率取該組合最近一張訂單；訂單用過但已刪除的訂單來源與付款方式會重建記錄)，並把三個費率轉成訂單的費用清單；舊欄位保留到 `04-remove-legacy-fee-fields` 的 V19 才移除。
- UI 測試種子資料加入費用項目與訂單來源設定，主檔管理的新行為以 UI Automation 實測。

## Capabilities

### New Capabilities

- `order-fee-items`: 費用項目的定義與金額計算、訂單的費用快照、主檔改名與刪除對設定與訂單的影響

### Modified Capabilities

- `lookup-management`: 新增費用項目主檔與管理畫面、訂單來源的費用與付款方式設定、帶設定主檔的改名與合併、主檔目錄涵蓋費用項目
- `app-layer-boundaries`: 主檔服務的資料範圍加入費用項目與訂單來源設定
- `schema-migration-plan`: 既有費率遷移到費用清單與主檔，以及以新形式承接被取代欄位的規則
- `ui-test-launch-harness`: UI 測試種子資料加入費用項目與訂單來源設定

## Impact

- Affected specs: `order-fee-items` (新增)；`lookup-management`、`app-layer-boundaries`、`schema-migration-plan`、`ui-test-launch-harness` (修改)
- Affected code:
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift，以及 apps/ios/BuyLedger/Core/Domain/ 新增的費用型別與純函式
  - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift、apps/ios/BuyLedger/Core/Persistence/Database/PersistenceContainer.swift、新增的 apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfill.swift、apps/ios/BuyLedger/Core/Persistence/Records/OrderRecord.swift、apps/ios/BuyLedger/Core/Persistence/Records/OrderSourceRecord.swift，以及新增的費用項目 record 與持久層 Codable 型別
  - apps/ios/BuyLedger/Features/Orders/Data/OrderService.swift (`propertiesToFetch`)、apps/ios/BuyLedger/Features/Orders/Presentation/Root/ (`OrdersRootRequest.swift`、`OrdersFeature.swift`)、apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/
  - apps/ios/BuyLedger/Features/Lookups/ (主檔目錄、服務、費用項目與訂單來源的管理 Feature 與編輯表單)、apps/ios/BuyLedger/Features/More/、apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift
  - apps/ios/BuyLedger/App/Testing/Seed/、apps/ios/BuyLedgerAccessibilityIDs/、apps/ios/BuyLedger/Resources/ 的 `Localizable.xcstrings`
  - apps/ios/BuyLedgerTests/ (含 apps/ios/BuyLedgerTests/Core/Persistence/PersistedValueShapeTests.swift、SchemaShapeGuardTests.swift、SchemaMigrationTests.swift 與 apps/ios/BuyLedgerTests/Fixtures/LedgerOrder+Fixture.swift) 與 apps/ios/BuyLedgerUITests/ (主檔管理的 Page Object 與新增的 UI 測試)
  - .claude/rules/ios-data-layer.md (需回填資料時的 stage 種類、內嵌型別與落盤 enum 清單、主檔改名的原子操作)、apps/ios/README.md
- 資料：更新後主檔自動出現三個費用項目與組合，既有訂單多了費用清單；獲利數字在本 change 不變，到 `03-order-quote-fee-entries` 改用新公式時才變。
