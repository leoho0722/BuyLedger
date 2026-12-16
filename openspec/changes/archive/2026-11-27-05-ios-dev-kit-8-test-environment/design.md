## Context

- 現況 (HEAD `d450bee2`)：`apps/ios/BuyLedgerTests/Support/TestDependencies.swift` 提供 `fixedNow`、以立即執行 closure 建立的 `fixedCalendar`、`makeUTCCalendar()`、`makeUnderlyingError(message:)` 與包住 `withDependencies` 的 `withFixedNow(_:)`。19 個檔用 `withFixedNow`；`TestStore(withDependencies:)` 與 `withDependencies` 中有 368 個區塊各自重寫 `$0.date = .constant(...)` 或 `$0.calendar = ...` (359 行 `date`、356 行 `calendar`，`timeZone` 只有 `withFixedNow` 自己設)。
- 依據：ios-dev-kit 8.2.0 `tca-architecture.md` 測試一節 (固定環境用 Swift Testing trait、設定函式放 `Support/` 主題命名空間、trait 標在需要的最小範圍、不重寫其中一部分、不另寫包裝 helper、`calendar.timeZone` 與注入的 `timeZone` 同一個固定時區)；`file-templates.md`「測試固定資料依使用範圍宣告」(測試必須和共用成員同值時引用它)；`coding-style.md` 字面值常數條件 (立即執行的 closure 不算，測試支援寫 `static func`)。
- 盤點：2026-11-26 t17 (固定環境、規則文件) 與 t1p (固定資料) 唯讀盤點，全文在 session scratchpad，要點寫進本文件。數字除標「估計」者外是腳本實測。
- swift-dependencies 已是 1.12.0 (`Package.resolved` 實測)，符合 kit 的 1.10.0 以上；測試 target 預設隔離是 nonisolated、開啟 `SWIFT_APPROACHABLE_CONCURRENCY`，設定函式不用標 `nonisolated`。`BuyLedgerTests` 沒有連結 `DependenciesTestSupport`，本 change 也不連結 (見「自寫 trait，不連結 DependenciesTestSupport」)。
- swift-dependencies 1.12.0 的 `CalendarKey`、`TimeZoneKey` 只定義 `liveValue`，測試情境中未注入就存取會 `reportIssue`「has no test implementation」(t17 規劃審查實讀 checkout 的 `DependencyKey.swift`，更正盤點時「testValue 等於 liveValue」的說法)。所以現在只注入 `date` 也能通過的測試，那條路徑沒有讀 `calendar`／`timeZone`。
- 正式程式碼沒有讀 `\.timeZone` 依賴；`date` 只在 Feature reducer 與 `CurrencyMetadataService`、`ExchangeRateService` 讀，`calendar` 只在 Insights、Root、Dashboard、CampaignList、Campaign、CampaignLoad、Orders、OrderList 的 reducer 讀 (`grep` 實測)。

## Goals / Non-Goals

**Goals:**

- 固定環境只有一個入口 `TestEnvironment.fixDateEnvironment`，經自寫通用 trait 的 `.dependencies(TestEnvironment.fixDateEnvironment)` 注入；各測試不再重寫 `fixedNow`／`fixedCalendar`。
- 必須和注入值同值的預期值引用 `TestEnvironment.fixedNow`。
- `TestEnvironment`、`TestErrors` 各自只放一個主題，成員寫法符合 kit 的 `static` 判斷 (`makeUTCCalendar()` 由 06 刪除)。
- 測試行為不變：完整單元測試 (含 snapshot) 的通過、失敗、略過數與基準相同，snapshot 不重錄。

**Non-Goals:**

- 06、07 的範圍見 proposal Non-Goals。
- 不改正式程式碼、Preview、UI 測試 target，不升級套件。

## Decisions

### 拆成三個依序的 change

使用者 2026-11-26 決定。盤點後的量：固定環境改 trait 512 個測試、借用寫回約 455 處、單元測試固定資料寫回與合併約 900 處、Guards 工具型別拆分、UI 測試種子值 248 處，一個 change 遠超 15 個 task。順序與內容：

1. 本 change：固定環境與 `TestEnvironment`、`TestErrors`。
2. `06-ios-dev-kit-8-test-fixtures`：借用共用常數的寫回、單元測試的固定資料寫回、合併、宣告層級、`initialState:`、TestSupport 整理、`LedgerOrder.sampleOrders` 固定 id。
3. `07-ios-dev-kit-8-guards-and-ui-seeds`：Guards 工具型別、UI 測試種子值。
4. 04 決定另開的跨檔 extension change 順延為 08。

固定環境先做，是因為改名與 `fixedCalendar()` 會改變日期脈絡建構的長度，06 的行數判斷要以改完的寫法計算。考慮過的替代：依資料夾一次套兩邊規則 (同檔只改一次，但超過 20 個 task)。

借用共用常數的寫回原本在本 change，2026-11-27 規劃審查 (t1p) 指出：本 change 寫回 455 處後，06 又要把同一批檔中三行以上的相同值合併回共用成員，同檔改兩次，06 的盤點清單也會變形 (約 150 處)。使用者 2026-11-27 決定移到 06，與固定資料合併一次做完。

### 改名 TestEnvironment，底層錯誤另立 TestErrors

使用者 2026-11-26 決定改名。`TestEnvironment` 是 kit 的範例名；`makeUnderlyingError(message:)` 不屬固定環境、沒有對應受測型別、跨 53 檔使用，依 kit `<TypeUnderTest>TestSupport` 一條放 `Support/` 的主題命名空間 `TestErrors` (kit 範例)。改名是機械替換 (250 檔 1850 處)，放在第一個 task 一次換完再開平行組，避免每組都碰同一批檔。

### fixedCalendar 改成 static func

主對話代定。`fixedCalendar` 先建立西曆再改 `timeZone`，屬 kit 排除的立即執行 closure，不符字面值常數條件，測試支援寫 `static func fixedCalendar() -> Calendar`。`Calendar` 是值型別，每次呼叫重建不影響比較結果。`makeUTCCalendar()` 與它同值 (`.gmt` 與 `TimeZone(secondsFromGMT: 0)` 識別字相同)，3 檔 6 處呼叫全在沒有注入的純值測試，屬借用，隨借用寫回由 06 刪除。

考慮過的替代：預期值都改用區域 calendar、不從 `TestEnvironment` 取 (會讓注入值與預期值失去同一來源)。

### 自寫 trait，不連結 DependenciesTestSupport

使用者 2026-11-27 決定 (1.1 試點實測後)。kit 要求 trait 由 `DependenciesTestSupport` 提供，本專案照做後注入全部失效：

- 實測 (iPhone 17 iOS 26.5，Xcode 27)：`BuyLedgerTests` 連結 `DependenciesTestSupport` 後，Xcode 把 App 與測試共用的 `Dependencies` 建成動態的 `Dependencies_…_PackageProduct.framework`，但只給測試用的 `DependenciesTestSupport` 以靜態連結，它依賴的是 target `Dependencies`，於是 `Dependencies` 的目的碼又被併進測試 bundle。log 出現 `Class _TtC12Dependencies12TestObserver … is implemented in both Dependencies_…_PackageProduct and BuyLedgerTests` 等 4 個類別 (基準沒有)。
  - trait 寫的是測試 bundle 那份的 `DependencyValues` TaskLocal，App 端 reducer 讀 framework 那份：試點 `InsightsFeatureDateContextTests` 2 條報 `@Dependency(\.date)`／`(\.calendar)` has no test implementation。
  - 測試碼直接呼叫的 `withDependencies` 也綁到靜態那份：既有的 `OrderServiceReadsTests` 6 條全部失敗，完整回歸會大量失敗。
- 試過但無效：swift-dependencies Testing.md「Statically linking your tests target to Dependencies」建議的「測試 target 拿掉 `Dependencies` 連結」(重複來自 `DependenciesTestSupport` 的 target 依賴，仍在)；讓 UI 測試 target 也連結 `DependenciesTestSupport` (仍是靜態)。
- 採用 (ios-dev-kit 8.3.0 裁決，使用者 2026-11-27 決定在本 change 內改)：測試 target 不連結 `DependenciesTestSupport`，在 `Support/DependenciesTrait.swift` 自寫通用 trait `struct DependenciesTrait`，提供與函式庫同名同語意的 `.dependencies(_:)`；使用處照 kit 寫 `@Suite(.dependencies(TestEnvironment.fixDateEnvironment))`／`@Test(.dependencies(TestEnvironment.fixDateEnvironment))`，測試檔不 `import DependenciesTestSupport`。
  - 結構依 kit 8.3.0 樣板 `assets/templates/tca/DependenciesTrait.swift` (照抄、不增減；樣板發布前依 kit 回覆的結構撰寫，發布後對照)：本體 `struct DependenciesTrait: TestTrait`，Properties 區 `@TaskLocal static var isRoot = true` 與 `let updateValues: @Sendable (inout DependencyValues) async throws -> Void`；`// MARK: - SuiteTrait` 的 `isRecursive` 回傳 `true`；`// MARK: - TestScoping` 的 `provideScope(for:testCase:performing:)` 以 `withDependencies` 在根層 (`Self.isRoot`) 先 `$0 = DependencyValues()` 再 `try await updateValues(&$0)`，operation 內以 `Self.$isRoot.withValue(false)` 執行 `function()`；`// MARK: - Convenience` 的 `extension Trait where Self == DependenciesTrait` 提供 `static func dependencies(_:)`。
  - 根層隔離比照函式庫：kit 實測沒有隔離時，有狀態的 `testValue` cache 會跨測試共用 (原本的 `withFixedNow` 也是)。改完若有測試失敗，代表原本就有洩漏，記為發現的缺陷並回報，不拿掉隔離。
  - `provideScope` 的 `performing` 參數要明寫 `@concurrent @Sendable () async throws -> Void`：開啟 `SWIFT_APPROACHABLE_CONCURRENCY` 時省略 `@concurrent` 會被推成 `nonisolated(nonsending)`，不符合 `TestScoping` 而編譯失敗 (本專案與 kit 都實測)。
  - `withDependencies` 用的是 App 共用的那份 `Dependencies` (經 `ComposableArchitecture` 轉出)；`isRecursive` 為 `true`，標在 `@Suite` 時每個測試都在注入範圍內。
  - 自寫的與函式庫的 `.dependencies(_:)` 同時可見會 `ambiguous use of 'dependencies'`，兩者不能並存；日後改回函式庫只要刪這個檔、補連結與 import。
- Supersedes：本節先前的主對話代定 (型別 `FixedDateEnvironmentTrait`、存取子 `.fixedDateEnvironment`、不做根層隔離，1.1 已實作) 由 kit 8.3.0 的寫法取代，改寫由 4.1 處理。
- 考慮過的替代：先停等 kit 裁決 (使用者未採用)；繼續找讓 `DependenciesTestSupport` 不重複的連結方式 (結果不確定，使用者未採用)。

### trait 的標註範圍

主對話代定，依 kit「標在需要的最小範圍」：

- 「需要固定環境」的判斷：測試本體含 `withFixedNow`、`$0.date = .constant(...)`、`$0.calendar = ...`，或呼叫會注入它們的 helper (同檔或跨檔，例如 `PaymentMethodCorrectionFeatureTestSupport.makeStore`、`CampaignFeatureTestSupport.makeReloadConsistencyStore`)。
- 型別內全部測試都需要 → 型別標 `@Suite(.dependencies(TestEnvironment.fixDateEnvironment))`；只有部分需要 → 標在那幾個 `@Test(.dependencies(TestEnvironment.fixDateEnvironment))`。設定函式屬於 `Support/` 的 `TestEnvironment`、不屬於測試型別本身，可以標在 `@Suite`。
- `@Suite(...)` 獨立一行，放在既有 `@MainActor` 之下、`struct` 正上方 (kit 沒有規定順序，主對話代定)；已有 `@Suite(...)` 的型別把 trait 加進同一個 attribute；已有 `@Test(arguments:)` 的把 trait 放在 arguments 之前。
- 盤點結果 (實測)：標 `@Suite` 104 型別 411 個測試，逐個 `@Test` 35 型別 101 個測試，清單在 t17 盤點 A2。依「部分注入與自訂時間的處理」，`OrderEditFeatureDatesTests` (4 個) 與 `CampaignWritesFeatureSettleTests` 的 2 個不標，所以預期是 `@Suite` 103 型別、逐個 `@Test` 34 型別 99 個測試。實作時以上面的判斷規則重新確認，數量不同時記錄差異。

### 部分注入與自訂時間的處理

主對話代定 (t17 盤點 Q4)：

- 只注入 `fixedNow`、沒有行事曆的 5 處與 `ExchangeRateServiceTests.makeService` (6 個測試)：kit 明列禁止只寫 `$0.date = .constant(fixedNow)`，改 trait；多注入的 UTC 行事曆風險見 Risks。
- 只注入 `fixedCalendar`、沒有時間的 9 個 Campaign 測試：改 trait。
- 只注入自訂時間、不需要行事曆的 `OrderEditFeatureDatesTests` 4 個、`CampaignWritesFeatureSettleTests` 2 個、`CurrencyMetadataServiceTestSupport.makeService(now:)`：不是同一組固定環境，維持自己的 `withDependencies`、不標 trait，不擴大注入範圍。`OrderEditFeatureDatesTests` 不標 trait、不必和共用常數同值，但有 5 處引用 `fixedNow`：3 處 `fixedNow.addingTimeInterval(37)` 與 1 處 `let injectedNow = fixedNow.addingTimeInterval(42)` 用來推算注入時間，1 處 `OrderEditFeature.State(id: UUID(0), currentDate: fixedNow)` 當資料。06 的借用判準以「有沒有注入」為準，會把這個檔當成有注入而保留引用，所以 5 處都在本 change 改成字面值 (`1_777_507_237`、`1_777_507_242`、`1_777_507_200`，數值不變；t17 規劃審查第 2 輪)。
- 在 trait 之下刻意換時間的 (約 20 處，例如 `RootFeatureForegroundTests` 的午夜、`RootFeatureNewOrderOptionsTests` 的 2026-06-01、`OrdersFeatureFormPrefillTests.makeStore` 的第二個固定時間)：只覆寫 `date`；它們的 `$0.calendar = calendar` 若 `calendar` 只是 `fixedCalendar` 的別名就刪除 (`RootFeatureForegroundTests` 3 處、`RootFeatureNewOrderOptionsTests` 2 處，以 `let calendar = TestDependencies.fixedCalendar` 起頭)。
- 只換行事曆設定、時區仍是 UTC 的 2 處 (`RootFeatureForegroundTests.appLock_跨午夜…`、`CampaignListFeatureDateContextTests.task_已載入時再次執行…`，只改 `firstWeekday`)：在 trait 之下只覆寫 `calendar`。
- 真正換時區的 3 處 (`OrdersFeatureListRequestsTests.list_清單尚無日期脈絡…` 的 UTC-7、`CampaignLoadFeatureAutoCloseTests.campaignsResponse_注入時區後…`、`CampaignLoadFeatureDatesTests.loadRequested_注入時區後…` 的參數化時區)：覆寫 `calendar`，且同時把 `timeZone` 覆寫成 `calendar.timeZone`。

### 借用的常數寫回移到 06

使用者 2026-11-27 決定 (見「拆成三個依序的 change」)。沒有注入固定環境、只把 `fixedNow`／`fixedCalendar`／`makeUTCCalendar()` 當參數或資料的測試與 helper (盤點估計 77 檔 257 個測試 455 處、helper 40 檔，含 XCTest 效能測試)，本 change 只做機械改名，寫回由 06 處理。本 change 只處理注入值本身借用共用常數的 `OrderEditFeatureDatesTests` (見「部分注入與自訂時間的處理」)。

### 必須同值的字面值改引用 fixedNow

主對話代定 (t17 盤點 A5)：測試注入 `fixedNow` 後，以字面值 `Date(timeIntervalSince1970: 1_777_507_200)` 算預期值或組 `now:`、`openDate:`、`date:` 的 (盤點估計 46 處，集中在 Campaign、Dashboard、Insights 的 Feature 測試)，依 kit「測試必須和它用同一個值」改引用 `TestEnvironment.fixedNow`。`BLUITestConfiguration` 兩個測試檔的 3 處比對 App 端的 `defaultReferenceDate`，預期值寫字面值合規，不改。

### 第二個固定時間保留

主對話代定 (t17 盤點 Q5)：`OrdersFeatureTestSupport.now` (`1_780_000_000`) 保留為 TestSupport 的 `static let`；`OrdersFeatureFormPrefillTests.makeStore` 在 trait 之下以 `$0.date = .constant(OrdersFeatureTestSupport.now)` 覆寫。別名 `OrdersFeatureTestSupport.calendar` 引用另一個非字面值，刪除，改用 trait 注入的行事曆；沒有注入的 `OrdersFeatureRequestOutcomeTests` 等 3 個型別對它的引用改成 `TestEnvironment.fixedCalendar()` 過渡，寫回由 06 的 2.6 處理。06 寫回後若 `OrdersFeatureTestSupport.now` 只剩 `OrdersFeatureFormPrefillTests` 使用，由 06 移成該型別的 instance `private let`。統一成 `fixedNow` 會改變預期日期，不採用。

### Snapshot 先整型別標 trait，再試著縮小

主對話代定 (t17 盤點 Q13)：18 個 snapshot 測試型別的每個測試目前都整個包在 `withFixedNow` 內，先全部改標 `@Suite` trait，行為與現況相同。之後只用 `EmptyReducer`、可能不讀時間的型別 (`SnapshotCustomersTests`、`SnapshotMoreTests`、`SnapshotOrderMergeTests`、`SnapshotPaymentMethodManagementTests` 等) 逐一拿掉 trait 實跑：`date`、`calendar`、`timeZone` 未注入時存取都會記錄 issue，畫面讀到就會失敗，所以通過就代表不需要。畫面若在 `.task` 等非同步路徑才讀依賴，issue 可能在 `assertSnapshot` 之後才記錄，所以每個拿掉 trait 的型別連跑兩次都通過才保留。

### 改到的檔整檔對齊的範圍

主對話代定，沿用 01 (`2026-11-21-01-ios-dev-kit-7-alignment` 4.x) 的做法：第 2 節實作時改到的檔整檔對齊 kit (`apps/ios/CLAUDE.md`「改到的檔整檔對齊」)，但屬 06、07 的項目 (借用寫回、一兩行固定資料寫回、三行以上合併、宣告層級、`initialState:`、TestSupport 整理、Guards 工具型別、UI 種子值) 不在本 change 做。1.1 的機械改名不算「改到」，不觸發整檔對齊。

## Implementation Contract

- 完成後 `grep -rnE 'TestDependencies|withFixedNow' apps/ios/BuyLedgerTests apps/ios/CLAUDE.md apps/ios/README.md .claude/rules` 沒有輸出。根目錄 `CLAUDE.md` 的 commit 範例提到 `TestDependencies.fixedNow`，那是格式範例、不是現況描述，保留。
- `grep -rnE '\$0\.date = \.constant\(TestEnvironment\.fixedNow\)|\$0\.calendar = TestEnvironment\.fixedCalendar' apps/ios/BuyLedgerTests` 沒有輸出 (固定環境只經 trait 注入)；`grep -rn '\$0\.calendar = calendar' apps/ios/BuyLedgerTests` 的每一處，`calendar` 都不是 `TestEnvironment.fixedCalendar()` 的別名 (2.2 逐處記錄)。
- `TestEnvironment` 只有 `fixedNow`、`fixedCalendar()`、`fixDateEnvironment(_:)` 與留給 06 刪除的 `makeUTCCalendar()`；`TestErrors` 只有 `makeUnderlyingError(message:)`。
- `DependenciesTrait` 的成員只有 `isRoot`、`updateValues`、`isRecursive`、`provideScope(for:testCase:performing:)`，與 `extension Trait where Self == DependenciesTrait` 的 `static func dependencies(_:)`，結構符合「自寫 trait，不連結 DependenciesTestSupport」所列的 kit 8.3.0 樣板。
- `grep -rn 'import DependenciesTestSupport' apps/ios/BuyLedgerTests` 與 `grep -n 'DependenciesTestSupport' apps/ios/BuyLedger.xcodeproj/project.xcproj` 沒有輸出；`grep -rnE 'fixedDateEnvironment|FixedDateEnvironmentTrait' apps/ios .claude/rules` 沒有輸出。
- 測試 log 沒有 `Class _TtC12Dependencies… is implemented in both` (單元測試只有一份 `Dependencies`)。
- 完整單元測試 (含 snapshot) 在 iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 的通過、失敗、略過數與 1.1 開工前量的基準相同，snapshot 沒有新的 baseline 差異、不重錄。
- 能力層級的可觀察行為不變：正式程式碼、Preview 與 UI 測試 target 都不改。

## Risks / Trade-offs

- [trait 包住整個測試，測試型別的 stored property 是否在注入範圍內建立未實測] → 正式程式碼的 State init 沒有讀 `\.date`／`\.calendar`／`\.timeZone` (`grep` 結論)，讀依賴或含 `@Shared` 的測試固定資料都是 `private func`，對固定環境沒有影響；1.1 的試點型別先建置並實跑確認 trait 生效。
- [只注入 `date` 的 11 個測試改 trait 後多注入 UTC 行事曆] → 未注入時存取 `calendar` 會記錄 issue，所以這些測試現在能通過就代表沒有讀 calendar，結果不會改變；改完後仍單獨實跑確認。
- [只注入 `calendar` 的 9 個 Campaign 測試多注入 `date`，之後誤讀 `date` 不會再失敗] → 接受，kit 要求同一組環境一起注入；這個訊號改由其他沒標 trait 的測試保留。
- [`@Suite` trait 讓之後加進該型別的新測試自動注入] → 3.2 在 `.claude/rules/ios-unit-tests.md` 寫明「需要」的判斷規則，新測試照規則決定標在 `@Suite` 或 `@Test`。
- [Snapshot 的 `withFixedNow` 原本在 `LookupCatalog.withIsolatedStorage` 內層，改 trait 後順序相反] → 兩者覆寫的鍵不重疊 (`defaultInMemoryStorage` 與 `date`／`calendar`／`timeZone`)，結果相同；snapshot 全跑驗證。
- [改名後測試類別名不變，但 `-only-testing` 的類別清單要用實際存在的類別] → 本 change 不改測試型別名；`.github/workflows/ci.yml` 只列 `Snapshot*Tests` 與兩個效能測試，不受影響。
- [kit 8.3.0 尚未發布，正式樣板可能與 kit 回覆描述的結構不同] → 發布後對照 `assets/templates/tca/DependenciesTrait.swift`，有差異時依樣板修正 (本 change 未 archive 前在 4.1 修，之後由 06 處理)。
- [根層隔離讓原本靠跨測試共用 cache 才通過的測試失敗] → 視為原本就有的洩漏，3.4 完整回歸揭露後記錄並修正測試，不拿掉隔離。
- [之後有人照 kit 連結 `DependenciesTestSupport`，注入會再度全部失效] → 3.2 把「不連結」寫進 `apps/ios/CLAUDE.md` 的 gotcha，附 implemented in both 的判斷方式。

## Migration Plan

1. 1.1 量基準、完成改名、`TestErrors`、`fixDateEnvironment` 與自寫 trait，試點一個型別並做變異驗證 (4.1 再依 kit 8.3.0 改成通用 trait)。
2. 第 2 節依資料夾平行改寫 (expand 階段：`withFixedNow` 仍存在，未改的檔照常編譯)。
3. 3.1 刪除 `withFixedNow` (contract)，snapshot trait 縮小。
4. 文件、審查、完整回歸。

回退：本 change 只改測試 target、專案檔的測試 target 連結與文件，`git revert` 即可回到現況。

## Open Questions

- 無。06、07 的需裁決項目在各自的 design 記錄。
