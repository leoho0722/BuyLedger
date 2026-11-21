## Why

ios-dev-kit 在 2026-11-20 發布 7.0.0 (skills-registry commit `62b3eaf`)，定案 BuyLedger 回報的 17 項條文缺口，並有兩處大版本變更讓既有寫法變成違規 (`<Type>+<Feature>.swift` 的區名、`Action` 裡 `notice` 的位置)。兩位審查者依 7.0.0 相對 6.1.0 的差異唯讀盤點全 repo 後，使用者 2026-11-20 決定在 `03-order-quote-fee-entries` 之前拆兩個 change 對齊：本 change 先做已定案的條文；條文 2 (無 case enum 命名空間以成員為單位判斷) 的成員搬遷量大、仍有缺口等 kit 定案，留給 `02-ios-dev-kit-7-namespace-members`。

2026-11-21 kit 再發布 8.0.0 (`08e8de8`)，定案 BuyLedger 送出的 13 個缺口，並讓兩種既有寫法變成違規：帶 `state:` 標籤的 `store.scope`，以及一兩行的共用測試固定資料。本 change 已依 7.0.0 完成 12 項、尚未提交；使用者同日決定：8.0.0 中與本 change 已做條文同類、量小的差異併入本 change 再收尾；命名空間搬遷與 FormatStyle 改寫屬 02，TestDependencies 與測試固定資料的大量改寫屬 `03-ios-dev-kit-8-test-fixtures` (暫名)。

## What Changes

- 正式程式碼：
  - View 以帶 `state:` 標籤的 `$store.scope(state:action:)` 綁定目的地的寫法 (17 檔共 30 處) 改成 `$store.scope(\.destination?.<case>, action: \.destination.<case>)`。
  - 刪除 `CampaignEditFeature.Destination.Action` 手寫的 `Equatable` extension。
  - `guard` 的 `else` 內 `return` 會改變狀態或呼叫 Service 的 4 處改成 `if`／`else`。
  - `Action` 的 case 順序與 `core` 的 `switch` 順序在 `OrdersPresentationFeature`、`RootFeature`、`QuoteRateFeature` 依 7.0.0 調整。
  - `BLUITestConfiguration.current` 改成 computed `static var`。
  - 因 closure 必須展開而在同一函式內重複 3 行以上的 4 組 (`OrderService` 兩段 `FetchDescriptor`、4 個主檔管理 `*Presentations` 的 `onDismiss`、`LookupItemList` 的刪除與編輯按鈕、`FeeBackfill` 兩段依 key 排序) 抽成 private 方法。
  - 擴充非自己型別的單一功能檔 2 個 (`DependencyValues+BLUITestOverrides`、`SharedKey+LookupCatalog`) 改用固定區名。
  - doc comment 摘要依 7.0.0 先精簡，合併後不超過 100 字元的併回一行，摘要中間的空行移除。
- 測試：
  - alert 與 confirmationDialog 固定資料改成 `static func`、instance `private let` 或區域 `let`，搬到宣告該 `Destination.Alert` 的 Feature 的 TestSupport，同一份字面值的重複 `static func` 收成一份。
  - 測試固定資料依 7.0.0 改寫：不依賴其他成員的 computed property 改 `private let`；`static var` 改 instance 成員或 TestSupport 的 `static func`；TestSupport 以自訂工廠建立的 `static let` 改 `static func`。
  - UI 測試的 24 個 Page Object、`ScreenProtocol` 與 `AppNavigator` 把 `@MainActor` 標在型別宣告。
  - 測試 target 擴充非自己型別的 26 個單一功能檔改用固定區名。
  - doc comment 摘要同正式程式碼的處理。
  - `PersistenceRecoveryTests.testRoot` 依條文 6 不再寫成 `static let`；隨審查時把測試型別內只給測試本體用的 `static` 改成 instance，最後寫成 instance `private let`。
- kit 8.0.0 的同類差異 (2026-11-21 加入)：
  - 正式程式碼與測試共 24 處帶 `state:` 標籤的 `store.scope(state:action:)` 改成不帶標籤的 `scope(_:action:)`，涉及的 11 個先前未改的檔整檔對齊。
  - `LedgerOrder+Samples.sampleCampaignOrders` 與 `BLFormattersTests` 的 `shortDateReferenceDate` 以立即執行的 closure 先建立再修改，不算字面值常數，改成 computed property 或區域 `let`。
  - 測試內 View builder 在同一函式重複 3 行以上的 3 組 (`BLReadableScrollContentLayoutTests`) 抽成帶參數的 private 方法；`sampleRow` 改成 `@MainActor private var`。
  - 被作者自行寫成 `static` 的 helper 用到的固定資料，連同 helper 改回 instance；不帶參數、回傳值型別固定資料的 `private func` 改成 instance `private let`、private 唯讀 computed property 或區域 `let`。
  - 開團寫入失敗通知 19 處與訂單編輯捨棄確認 3 處的 alert 區域字面值，改用 TestSupport 的同一個成員。
- 文件：`.claude/rules/ios-navigation.md` 的綁定寫法、`.claude/rules/ios-unit-tests.md` 的 alert 預期值寫法、`.claude/rules/ios-ui-tests.md` 的 Page Object init、`apps/ios/CLAUDE.md` 中 Records 內部 helper 寫成 local function 的描述，改成與 kit 一致。

## Non-Goals

- 條文 2 的成員搬遷 (正式程式碼 68 個成員、測試命名空間) 與相關文件 (`apps/ios/CLAUDE.md` 的輔助 enum 規則與過渡例外清單)：由 `02-ios-dev-kit-7-namespace-members` 處理。
- kit 8.0.0 中不屬本 change 的差異：命名空間以成員為單位的搬遷、`<Feature>Formatters` 改寫成 FormatStyle、`FxRateSnapshot.fallback` (與 `FxRates.toTWD` 的搬遷同段)、`Guards/` 掃描器命名空間的位置，屬 02；TestDependencies 的 5 項、一兩行的共用固定資料寫回使用處 (約 476 處)、三行以上重複固定資料的合併 (166 組 480 處)、固定時間相關的重複 (161 處)，屬 `03-ios-dev-kit-8-test-fixtures` (暫名)。
- 2026-11-21 送 kit 的 7 個判斷不明 (會 throw 的固定資料函式、掃描結果的 `static` 快取、含 `@Shared` 的 State 固定資料、帶參數的一兩行 helper、UI 種子識別碼、只因排版才三行的短值、引用變數的同形建構)：kit 定案前維持現狀。
- 7.0.0 以前就存在的條文違規 (盤點附帶列出的同函式重複、`guard` 的 `else` 內賦值等)：不在本次範圍，但位在本 change 改到的檔案時依 `apps/ios/CLAUDE.md`「改到的檔整檔對齊」一併修正。
- `AppLaunchConfigurator` 與 `BLUITestHarness` 的整理，以及 `carriedNames` 修正：已排在其他 change。

## Impact

- Affected specs: none
- Affected code:
  - New: apps/ios/BuyLedgerTests/Features/Campaigns/CampaignPresentationFeatureTestSupport.swift
  - Modified:
    - apps/ios/BuyLedger/Features/ 下 Lookups、Orders、Campaigns、Quote、FX、Settings、App 的 View 與 Feature (綁定、`Action` 順序、`guard`、重複抽取)
    - apps/ios/BuyLedger/Features/Orders/Data/OrderService.swift
    - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemList.swift
    - apps/ios/BuyLedger/App/Testing/Configuration/BLUITestConfiguration.swift
    - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestOverrides.swift
    - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestLookupOverrides.swift
    - apps/ios/BuyLedger/Features/Lookups/Domain/SharedKey+LookupCatalog.swift
    - doc comment 摘要所在的正式程式碼與測試檔
    - apps/ios/BuyLedgerTests/ 的 TestSupport 與 Campaigns、Orders、Lookups、Settings、App 測試
    - apps/ios/BuyLedgerUITests/Screens/
    - apps/ios/BuyLedgerUITests/Support/
    - apps/ios/BuyLedgerTests/Features/Orders/OrdersPresentationFeatureTestSupport.swift 搬到 apps/ios/BuyLedgerTests/Support/
    - .claude/rules/ios-navigation.md
    - .claude/rules/ios-unit-tests.md
    - .claude/rules/ios-ui-tests.md
    - apps/ios/CLAUDE.md
    - 8.0.0 的 `scope` 改寫：apps/ios/BuyLedger/App/BuyLedgerApp.swift、apps/ios/BuyLedger/Features/App/Presentation/Root/ (RootView、RootNavigationLayout)、apps/ios/BuyLedger/Features/More/Presentation/Root/MoreView.swift、apps/ios/BuyLedger/Features/Orders/Presentation/ (Root/Views、OrderEdit/Views 與 Sections)
    - apps/ios/BuyLedger/Core/Domain/LedgerOrder+Samples.swift
    - 8.0.0 的測試固定資料：apps/ios/BuyLedgerTests/ 的 Core、Features、Guards、Shared、SnapshotTests 測試
  - Removed: (none)
- Compatibility: no capability-level observable behavior changes；畫面、資料與 accessibility identifier 不變，由既有單元測試與兩台 UI 回歸驗證。
