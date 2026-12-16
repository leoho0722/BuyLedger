## Why

ios-dev-kit 8.0.0 起，`tca-architecture.md` 測試一節規定多個測試共用的固定時間、行事曆與時區以 swift-dependencies 的 Swift Testing trait 一次注入，不在各測試的 `withDependencies` 重寫其中一部分，也不另寫包裝 `withDependencies` 的 helper。BuyLedger 的 `TestDependencies.withFixedNow` 與 368 個部分重寫的 `withDependencies` 區塊都屬違規寫法。原暫名 `05-ios-dev-kit-8-test-fixtures` 的範圍經 2026-11-26 唯讀盤點遠超一個 change，使用者同日決定拆成三個依序的 change，本 change 是第一個，先把固定環境定案，後兩個 change 的行數判斷與固定資料合併才有穩定的基準。

## What Changes

- `apps/ios/BuyLedgerTests/Support/TestDependencies.swift` 改名為 `TestEnvironment.swift`，命名空間 `TestDependencies` 改名 `TestEnvironment` (使用者 2026-11-26 決定)，全庫 250 個測試檔的引用一併替換 (2026-11-26 `grep` 實測 1850 處)。
- `TestEnvironment` 的內容：
  - `fixedNow` 維持 `static let`。
  - `fixedCalendar` 由立即執行 closure 建立的 `static let` 改成 `static func fixedCalendar() -> Calendar` (kit `coding-style.md` 字面值常數條件不含立即執行的 closure)。
  - 新增 `static func fixDateEnvironment(_ values: inout DependencyValues)`，一次設定 `date`、`calendar`、`timeZone`，`calendar.timeZone` 與注入的 `timeZone` 是同一個 UTC。
  - 刪除 `withFixedNow(_:)`；`makeUTCCalendar()` 隨借用寫回在 06 刪除。
- `makeUnderlyingError(message:)` 搬到新檔 `apps/ios/BuyLedgerTests/Support/TestErrors.swift` 的無 case enum `TestErrors` (kit 範例)，53 檔 79 處呼叫改名。
- 新檔 `apps/ios/BuyLedgerTests/Support/DependenciesTrait.swift`：依 ios-dev-kit 8.3.0 自寫的通用 Swift Testing trait `DependenciesTrait`，提供與 swift-dependencies 同名同語意的 `.dependencies(_:)` (含根層 `DependencyValues()` 隔離)。測試 target **不連結** `DependenciesTestSupport` (使用者 2026-11-27 決定，理由見 design「自寫 trait，不連結 DependenciesTestSupport」)。
- 固定環境改用 trait (2026-11-26 盤點，腳本實測：139 個測試型別、512 個 `@Test` 需要固定環境)：
  - 型別內全部測試都需要時標 `@Suite(.dependencies(TestEnvironment.fixDateEnvironment))` (盤點 104 型別，扣除不標的 `OrderEditFeatureDatesTests` 為 103)，只有部分需要時標在各 `@Test(.dependencies(TestEnvironment.fixDateEnvironment))` (盤點 35 型別 101 個測試，扣除不標的 `CampaignWritesFeatureSettleTests` 為 34 型別 99 個測試)。
  - 刪掉各區塊重寫 `fixedNow`、`fixedCalendar` 的兩行；區塊只剩這兩行時整個 `withDependencies:` 拿掉，`withFixedNow { }` 的包覆拿掉。
  - 單一測試刻意換成別的時間或時區時，在 trait 之下只覆寫要換的那一項；換時區時 `calendar` 與 `timeZone` 一起覆寫成同一個時區。
- 不標 trait、卻以 `fixedNow` 推算自訂注入時間或當資料的 `OrderEditFeatureDatesTests` 5 處 (3 處 `fixedNow.addingTimeInterval(37)`、1 處 `addingTimeInterval(42)`、1 處 `currentDate: fixedNow`) 改成字面值，同一檔的時間關係在本 change 一次定案。
- 測試注入 `fixedNow` 後又以字面值 `Date(timeIntervalSince1970: 1_777_507_200)` 算預期值的 (盤點估計 46 處)，改引用 `TestEnvironment.fixedNow`。
- `OrdersFeatureTestSupport.now` 保留為第二個固定時間，在 trait 之下覆寫 `date`；它的別名 `calendar` 刪除。
- 文件：`apps/ios/CLAUDE.md`「測試的相依」、`.claude/rules/ios-unit-tests.md` 的 Snapshot 測試段落、`apps/ios/README.md` 的測試目錄與測試說明改寫成 trait 寫法；`apps/ios/CLAUDE.md` 另記「測試 target 不連結 `DependenciesTestSupport`」的 gotcha。
- kit 條文「trait 由 `DependenciesTestSupport` 提供」在本專案不成立，2026-11-27 連同實測證據回報 ios-dev-kit 維護 session；kit 8.3.0 裁決改用 `Support/DependenciesTrait.swift`，使用者同日決定在本 change 內改成這個寫法。

## Non-Goals

- 沒有注入固定環境、只拿 `fixedNow`／`fixedCalendar`／`makeUTCCalendar()` 當資料的測試 (盤點估計 77 檔 257 個測試 455 處) 改寫成使用處的字面值：使用者 2026-11-27 決定移到 `06-ios-dev-kit-8-test-fixtures`，與同檔的固定資料合併一次做完。
- 一兩行固定資料寫回使用處、三行以上重複的合併、宣告層級、`initialState:`、TestSupport 的整理與 `LedgerOrder.sampleOrders` 的固定 id：屬 06。改名與 `fixedCalendar()` 會讓 `CampaignDateContext`、`InsightsDateContext`、`DashboardDateContext` 的 39 處建構攤平後超過 100 字元，合併也由 06 處理。
- Guards 工具型別與 UI 測試種子值：屬 `07-ios-dev-kit-8-guards-and-ui-seeds`。
- TestSupport 成員的簽章不變。
- 只注入自訂時間、不注入行事曆的 `OrderEditFeatureDatesTests` 4 個、`CampaignWritesFeatureSettleTests` 2 個與 `CurrencyMetadataServiceTestSupport.makeService(now:)` 不算同一組固定環境，維持自己的 `withDependencies`。
- 「依注入的時區或曆法格式化」的測試 (`DaySectionTitleFormatStyleTests`、`FullTimestampFormatStyleTests` 等) 直接傳值、不走依賴注入，不受影響。
- 正式程式碼、Preview 與 UI 測試 target 不變；不升級 swift-dependencies；不改專案檔的套件連結。

## Impact

- Affected specs: none
- Affected code:
  - New:
    - apps/ios/BuyLedgerTests/Support/TestEnvironment.swift (由 TestDependencies.swift 改名)
    - apps/ios/BuyLedgerTests/Support/TestErrors.swift
    - apps/ios/BuyLedgerTests/Support/DependenciesTrait.swift
  - Modified:
    - apps/ios/BuyLedgerTests/ 下引用 TestDependencies 或 makeUnderlyingError 的測試檔與 TestSupport (SnapshotTests、Features、Core、App/Testing、Guards/ServiceTestValueStrictnessTests.swift、Support；多數只有 1.1 的機械替換)
    - apps/ios/CLAUDE.md
    - apps/ios/README.md
    - .claude/rules/ios-unit-tests.md
  - Removed:
    - apps/ios/BuyLedgerTests/Support/TestDependencies.swift
- Compatibility: no capability-level observable behavior changes
