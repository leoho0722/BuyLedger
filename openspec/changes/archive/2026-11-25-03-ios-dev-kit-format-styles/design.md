## Context

- ios-dev-kit 8.2.0 (2026-11-25) 的相關條文：
  - `coding-style.md`「命名空間以成員為單位判斷」的「不適用」：給畫面顯示的格式化 helper 不看呼叫端數量，一律改寫成 `FormatStyle`。
  - K1：挑選或組合文案的 helper 不算格式化，照成員規則判斷；搬進 State 時回傳 `LocalizedStringResource`。
  - K2：系統樣式在使用處寫完整的鏈；同一組設定被至少兩個能依賴 Core 的型別使用時，可在 `Core/Extensions/` 加便利存取子；需要額外邏輯時寫成自訂樣式。
  - K3：BuyLedger 的 `Shared/` 屬 Core 層級，需要 `AppLanguage` 的通用樣式放 Core 層級的 Formatters。
  - J1：`#Preview` 不算呼叫型別。
  - `project-structure.md`「Formatters」的三種放置：只用 Core 看得到的型別且名稱不帶業務名詞放 `Core/Formatters/`；用到 Feature 型別或離不開業務名詞放該 Feature 的 `Presentation/Formatting/`。
- 現況 (HEAD `29473efc`，實測)：
  - 9 個 `*Formatters` 與 `CurrencyDisplayName` 共 65 個宣告，正式程式碼 43 個檔、120 處呼叫，不含 Formatters 檔之間互相委派的 34 處。
  - 測試 target 有 27 個檔引用它們 (實測)：引用 9 個 `*Formatters` 與 `CurrencyDisplayName` 的 23 檔 (含 `Guards/DesignSystemSourceScan/` 的 2 檔)，加上引用 `CampaignDateSectionBuilder` 的 3 檔與 `PercentUpToOneFractionDigitFormatStyleTests`。都沒有 `spectra-scenario` 標註，UI 測試 target 沒有引用。
  - `Core/Formatters/` 只有 `PercentUpToOneFractionDigitFormatStyle`，它只包了系統樣式。
- 盤點與審查：t17 依 kit 8.2.0 逐檔盤點正式程式碼與文件 (2026-11-25)；第 1 輪規劃審查由 t17 (正確性) 與 t1p (架構與測試) 進行，修正併入本文件與 tasks。
- 輸出基準：每個被改寫成員的現行實作 (`29473efc`) 就是逐字比對的基準。`palette-analytics-style-compliance` 的「格式化移到 DashboardFormatters 與 InsightsFormatters」輸出規則表，以及 `order-edit-style-compliance` 的「日期區段標題與完整時間收到共用層並依注入時區」時區規則，仍是要保留的行為。

## Goals / Non-Goals

**Goals:**

- 9 個 `*Formatters`、`CampaignDateSectionBuilder` 與 `PercentUpToOneFractionDigitFormatStyle` 刪除。
- 畫面顯示的格式化全部改用系統樣式、便利存取子或自訂 `FormatStyle`。
- 挑選或組合文案的成員與非格式化成員依成員規則放到擁有者。
- 所有畫面文字、朗讀文字、佔位符號與 String Catalog key 逐字不變。

**Non-Goals:**

- 見 proposal 的 Non-Goals，不重複。

## Decisions

### 挑選或組合文案的成員依 K1 搬到擁有者

**Supersedes**: string-catalog-warning-cleanup / 百分比改由 FormatStyle 依 App 語言格式化

- **使用者 2026-11-25 同意推翻**決策 1a：該決策是 2026-11-07 核准的個案例外，讓手續費輸入說明與目標毛利上限提示留在 `OrderFormatters`、`QuoteFormatters`，理由是放在可單元測試的位置。kit 8.2.0 K1 把「把上限數值內插進提示句」列為挑選或組合文案，要照成員規則搬家。
- 原決策中仍成立、本 change 照舊保留的內容：
  - 兩筆 key `orders.edit.message.feeRateInputNotice`、`quote.calculator.message.targetMarginLimitNotice` 與翻譯值不變。
  - 百分比用最多一位小數 (`0`、`1`、`0.015` 顯示為 `0%`、`100%`、`1.5%`)，數字 1.5 用 `.number.precision(.fractionLength(0...1))`。
  - 不用 `Text("key \(value, format: .percent)")`。
- 去處 (回傳 `LocalizedStringResource`，帶 `locale` 參數的照舊帶)：

| 現行成員 | 去處 | 唯一或主要呼叫端 |
| --- | --- | --- |
| `OrderFormatters.feeRateInputMessage` | `OrderEditFeature.State` 的方法 | `OrderEditFeesSection` |
| `QuoteFormatters.targetMarginLimitMessage` | `QuoteFeature.State` 的方法，`QuoteView` 取值後傳給 `QuoteStatusBanner` | `QuoteView`、`QuoteStatusBanner` |
| `OrderFormatters.paymentMethodFilterTitle`、`categoryFilterTitle` | `OrderListFeature.State` 的方法 | `OrdersRegularListColumn` |
| `DashboardFormatters.sparklineSummary` | `DashboardFeature.State` 的方法，`DashboardView` 傳給 `DashboardHeroCard` | `DashboardHeroCard` |
| `FxFormatters.conversionLabel`、`rateSourceSubtitle` | `FxFeature.State` 的方法，`FxView` 傳給 `FxRatesList` | `FxView`、`FxRatesList` |
| `CustomerFormatters.topCountLabel` | `CustomersFeature.State` 的 computed property | `CustomersView` |
| `AppLockFormatters.protectionDescription` | `SettingsFeature.State` 的 computed property (State 已有 `biometryType`) | `SettingsView` |
| `AppLockFormatters.unlockTitle` | `BiometricAuthService.BiometryKind` 的屬性，型別改 `LocalizedStringResource` | `AppLockView`、`SettingsView` |

- 解鎖標題寫在 `BiometryKind`：它有 App 鎖定與設定兩個 Feature 使用，依 `apps/ios/CLAUDE.md`「自己型別的顯示文字寫在該型別的主檔」，同時消除設定頁引用 App Feature 的 Presentation helper。保護說明只有設定頁用，搬進設定 State。主對話代定。
- 目標毛利提示有報價主畫面與提示橫幅兩個呼叫型別 (同一個 Feature)。改由 State 提供、主畫面傳給橫幅，橫幅不再自行組文案。主對話代定。

### 幣別名稱改成格式樣式，查表留在 CurrencyDisplayName

**Supersedes**: shared-designsystem-style-compliance / 幣別顯示名稱的單一入口放 Shared/Localization 並收 ISO 代碼字串

- 原決策的理由是「幣別名稱是本地化查表，不是數值格式化規則」。kit 8.2.0 的定義下，「依語言把代碼呈現成名稱」是格式化 helper，要改寫成 `FormatStyle`。**使用者 2026-11-25 採納主對話建議**：
  - 新增 `CurrencyNameFormatStyle` 放 `Core/Formatters/`，輸入 ISO 代碼 `String`，存 `locale`。輸出規則照舊：正體中文顯示本地化名稱，查不到或為空字串時顯示代碼；英文一律顯示代碼。查表用 `AppLanguage(locale: locale).locale` (現行 `text` 以 `language.locale` 查表，不是傳入的 `locale`)，測試以 `zh_TW` 傳入時才與現行逐字相同。
  - Foundation 查表 `localizedName(code:locale:)` 留在 `CurrencyDisplayName`，由 private 改成 internal，供樣式與選擇器共用。
  - `optionLabeling(locale:)` 保留在原檔 (有 4 個 Feature 型別使用)，標題改用新樣式；`searchKeywords` 只剩同檔一處使用、本體一行，依 kit「函式拆分」刪除，選擇器直接呼叫 `localizedName` (4.3 審查 t17 必修 9)；`text(code:language:)` 刪除。
- 原決策仍成立的部分：輸入收 ISO 代碼 `String` 不收 `CurrencyCode`；Foundation 查表只有一處，`DesignSystemSourceScanTests` 的允許清單仍指向 `Shared/Localization/CurrencyDisplayName.swift`。
- 理由：
  - 選擇器的搜尋關鍵字一律要目前語系的本地化名稱，不套用「英文顯示代碼」的規則。查表若搬進樣式檔，選擇器只能自己再呼叫一次 Foundation (守門要放行兩個檔)，或從樣式取非格式化的成員。
  - 查表有樣式與選擇器兩個呼叫型別，依成員規則留在命名空間。
  - `Core/Formatters` 引用 `Shared/Localization` 合乎 K3。
- 替代方案：查表一起搬進樣式檔。允許清單、`ios-design-system.md` 與 `ios-accessibility-localization.md` 的單一入口描述都要改，選擇器仍需另一條查表路徑，不採用。

### 以 FormatStyle 取代格式化命名空間

**Supersedes**: shared-helper-dedup / 共用格式化入口

- 原決策以無 case 的 `BLFormatters` 放跨畫面共用規則，理由是「不把規則放進 `Decimal` extension，讓呼叫端表達呈現用途」。kit 8.2.0 改為系統樣式就地寫、共用設定以 `FormatStyle` 便利存取子表達，呼叫端同樣看得出呈現用途 (`.twd(locale:)`)，也不擴充 `Decimal` 本身。
- 原決策仍成立的部分：`locale` 由參數傳入，不讀全域設定；`nil` 金額顯示 `—`。
- `campaigns-style-compliance` 的「目錄、格式化與命名沿用現行登記」中「格式化維持 `CampaignFormatters` 靜態函式」一點同樣被取代；該決策其他各點不受影響，所以不整條標示取代。

### Dashboard 與 Insights 的格式化改成樣式與 State 成員

**Supersedes**: palette-analytics-style-compliance / 格式化移到 DashboardFormatters 與 InsightsFormatters

- 原決策依當時 `apps/ios/CLAUDE.md`「格式化用靜態函式，不是 `FormatStyle`」新增兩個命名空間，該規則已被 kit 取代。
- 原決策的輸出規則表照舊是逐字基準 (`signedProfit`、`profitDelta`、`percentDelta`、`marginDelta`、`goalProgress`)，`DashboardKPITile` 的 `delta` 參數仍收 verbatim `String`。

### 系統樣式就地寫，只加兩個便利存取子

- 只包系統樣式的成員刪除，呼叫處寫完整的鏈，`locale` 一律以 `.locale(locale)` 明確帶入 (Apple 文件沒有承諾 `Text(_:format:)` 會套用環境 locale)。
- `Core/Extensions/FormatStyle+Extensions.swift` 只加兩個便利存取子，主對話代定：
  - `Decimal.FormatStyle.Currency` 的 `twd(locale:)` = `.currency(code: "TWD").precision(.fractionLength(0)).locale(locale)`，17 個以上型別使用 (實測)。
  - `FloatingPointFormatStyle<Double>.Percent` 的 `percentUpToOneFractionDigit(locale:)` = `.percent.precision(.fractionLength(0...1)).locale(locale)`，取代只包系統樣式的 `PercentUpToOneFractionDigitFormatStyle`，呼叫寫法不變。使用者是訂單編輯與報價兩個 State。
- 其他可加的組合 (一位小數百分比、月日短日期、輸入欄數字) 不加：K2 是「可」，這些鏈短，寫在使用處較清楚。
- DesignSystem (`BLProgressView`) 不能依賴 Core，寫完整的鏈，不用便利存取子。
- 總覽日期副標 (`DashboardFormatters.dateSubtitle`)：**使用者 2026-11-25 決定照 kit 在 `DashboardView` 就地寫**，以 `Date.FormatStyle(date:time:locale:calendar:timeZone:)` 或含 `.locale(locale)` 的單一鏈帶入 `dateContext` 的 `calendar` 與時區，寫成 `Text(dateContext.now.formatted(style))` 維持現行的 `Text(String)` 路徑 (Apple 文件沒有說明 `Text(_:format:)` 是否以環境的 `\.calendar`、`\.timeZone` 覆寫樣式的值)，放棄它的 3 條時區與曆法注入測試 (注入曆法與時區、接近午夜的其他時區、希伯來曆)。替代方案「改成 `DashboardFeature.State` 的方法保留測試」會偏離 kit「格式化 helper 一律改寫成 `FormatStyle`」，未採用。
- 便利存取子屬 kit 測試清單的 Extensions，`PercentUpToOneFractionDigitFormatStyleTests` 的情境改測新的存取子，`twd(locale:)` 補同樣的情境。

### 樣式的環境值一律由呼叫端傳入，不給預設值

- 自訂樣式的 `locale`、`calendar`、`now` 一律由 init 傳入，不給預設值；便利存取子同樣要求傳入。主對話代定 (t1p 第 1 輪必修 3)。
- 與 kit 的差異：`file-templates.md`「core/FormatStyle.swift」寫「使用 `Locale`、`TimeZone` 時透過 init 注入並給預設值」，測試三種情境的第一種是「預設 locale」。本專案依 `apps/ios/CLAUDE.md`「production code 不直接呼叫 `Locale.current`／`TimeZone.current`／`Calendar.current`」，專案規則優先。
- 測試情境因此改成 `zh_TW`、`en_US`、邊界值三種；不存 `locale` 的樣式 (進度 `a/b`、頓號串接) 只寫一般值與邊界值，不為湊情境加用不到的參數。既有的 `PercentUpToOneFractionDigitFormatStyle` 已是 `init(locale:)` 無預設值。
- 便利存取子的寫法：kit 樣板的存取子是無參數的 `static var`，本專案的樣式都要傳入環境值，改成 `static func 名稱(locale:…)`；泛型的 `OptionalPlaceholderFormatStyle`、`LeadingMinusFormatStyle` 寫成 `static func 名稱<Base>(_ base: Base) -> Self where Self == 型別<Base>`，放在不帶條件的 `extension FormatStyle {` 內 (extension 的條件無法引用函式的泛型參數)。存取子名稱一律是型別名去掉 `FormatStyle` 後的小駝峰 (例如 `optionalPlaceholder`)，避免與 DesignSystem 既有的 `placeholder` 等識別字同名。

### 顯示格式必須明確帶 locale，以守門測試檢查

- 現行 helper 的簽名強制傳 `locale:`，改成就地寫後只剩約定；單元測試計畫鎖 zh-Hant／TW、快照只有一處英文環境，漏帶 `.locale(locale)` 時中文輸出完全相同，自動測試抓不到 (t1p 第 1 輪必修 2)。主對話代定新增守門，規則依 t17、t1p 第 2 輪必修 2 寫定。
- 位置與名稱：`apps/ios/BuyLedgerTests/Guards/DisplayFormatLocaleScanTests.swift`，測試型別 `DisplayFormatLocaleScanTests`，掃描 `apps/ios/BuyLedger/` 下全部 Swift 檔。
- 前處理：以既有的 `SwiftSourceStripping.stripCommentsAndStrings` 移除註解與字串文字，它保留插值內的程式碼 (`QuoteView` 寫在 defaultValue 插值內的百分比鏈仍掃得到)，字串裡的括號也不會影響深度計算 (t1p 第 3 輪建議 2)。
- 錨點 (以正規表示式比對，帶詞界)：
  - 系統樣式：`\.currency\(`、`\.percent\b`、`\.dateTime\b`、`\.number\.precision\(`，以及 `Date\.FormatStyle(?=\(|\.[a-z])` (只看後面接 `(` 或小寫成員，不看前面)。型別位置後面接的是空白、`{`、`>` 或大寫的巢狀型別 (例如 `Date.FormatStyle.Symbol`)，自然不會命中；`format: Date.FormatStyle(…)` 仍是錨點。
  - 一律需要 `locale` 的呼叫：空引數的 `\.formatted\(\)` 與 `\.formatted\(date:`，它們用裝置語系。
- 命中範圍：只從錨點往檔尾方向掃，不看錨點之前的文字。從錨點的第一個字元起計算 `()`、`[]`、`{}` 的深度，遇到以下任一個就結束：深度 0 的 `,`；未配對的右括號；深度 0 的換行，而且下一個非空白行不以 `.` 開頭。範圍內含 `locale` 識別字 (`.locale(`、`locale:`) 即通過。`.twd(locale:)`、`.percentUpToOneFractionDigit(locale:)` 不是錨點，本身帶 `locale`。依這條規則，引數換行的 `Date.FormatStyle(`、多行的 `.dateTime` 鏈都在同一個範圍內；錨點在閉包內時範圍到閉包內的敘述結束，不會延伸到外層 (t17、t1p 第 3 輪必修 1)。
- 例外 (守門內明列，附理由)：
  - 輸入欄：錨點前緊接 `format:` (中間可有空白)，而且範圍含 `.grouping(.never)`；由 `NumericInputGroupingScanTests` 守門，`TextField` 依環境 locale 解析。以樣式判斷、不列檔案路徑；現況 9 處都屬這類 (實測)。
  - `BLBarChart.swift`、`BLDonutChart.swift`、`BLSparkline.swift` 無障礙座標軸的 `$0.formatted()`：proposal Non-Goals 列名的既有偏差，以檔名加錨點列出。
- 不涵蓋：
  - 自訂樣式 (init 要求傳入 `locale`)；`FullTimestampFormatStyle` 內部的 `Date.VerbatimFormatStyle` 由它的時區注入測試涵蓋。
  - 插值結尾的裸 `.percent`、`.dateTime` 緊接下一個插值時，前處理移除字串後兩者相黏 (例如變成 `.percenttotal`)，掃不到。這種寫法本來就不採用 (見決策「挑選或組合文案的成員依 K1 搬到擁有者」中不用 `Text("key \(value, format: .percent)")` 一點)。
- 寫法約定 (1.1 起所有 task 適用)：列舉 case 不取與錨點同名的 `percent`、`dateTime`、`currency` (`\.percent\b` 會命中 `case .percent:`)；系統樣式一律寫成含 `.locale(locale)` 的單一鏈，或用 `Date.FormatStyle(date:time:locale:calendar:timeZone:)`；要另設 `calendar`、`timeZone` 時，先以含 `locale` 的鏈建立再設屬性，不另寫一行 `style.locale = locale`。
- 驗證：
  - 前提測試：掃到的檔數與錨點命中數都大於 0，比照 `NumericInputGroupingScanTests` 的「找到數值輸入欄位」，掃描路徑失效時轉紅而不是空跑通過。
  - 合成樣本的參數化測試：型別標註、多行鏈、引數換行的 `Date.FormatStyle(`、`format: Date.FormatStyle(` 漏帶 locale、閉包內的指派漏帶、註解、字串插值、輸入欄、三個圖表例外各一筆。
  - 變異：拿掉任一處 `.locale(locale)` 會轉紅。
  - t1p 以行內腳本照本規則跑現行程式碼 (實測，非守門本身)：命中 50 處、通過 36、例外 12 (9 個輸入欄、3 個圖表)、違規 2 (`DashboardFormatters.dateSubtitle`，本來就要改寫)。

### Core 引用 Shared 的方向與 DesignSystem 的界線

- 本 change 之後 `Core/Formatters` 第一次引用 `Shared/Localization` (`AppLanguage`、`CurrencyDisplayName`)；現況 Core 引用 Shared 的型別為 0 筆 (實測)。K3 把 `Shared/` 視為 Core 層級，不算違規。
- `CurrencyDisplayName.optionLabeling` 使用 `CurrencyNameFormatStyle`，樣式又呼叫 `CurrencyDisplayName.localizedName`，兩個型別互相引用。這是同層內的共用查表，接受。
- 文件補兩句 (t1p 第 1 輪建議 2)：`apps/ios/CLAUDE.md`「依賴方向」寫明 Core 可以引用 `Shared/` (K3)；`.claude/rules/ios-design-system.md` 寫明 DesignSystem 不使用 `Core/Formatters` 的樣式與 `Core/Extensions` 的格式存取子，以免日後抽成 package 時編不過。
- `LayerBoundaryTests` 的 DesignSystem 規則加上兩組推導的名稱 (t17、t1p 第 2 輪建議 1)：樣式型別名比照 `coreDomainTopLevelDeclarationNames` 從 `Core/Formatters` 的頂層宣告推導；便利存取子名稱從 `Core/Formatters` 與 `Core/Extensions/FormatStyle+Extensions.swift` 中所有 `extension FormatStyle` 區塊 (有沒有 `where` 都算) 內的 `static func`／`static var` 推導；遵循宣告 `extension XFormatStyle: FormatStyle` 的開頭不同，不會混入。之後新增樣式不必改守門。4.1 刪除 `BLFormatters` 之前，它自己宣告的 `twd`、`daySectionTitle` 會讓擴充後的規則轉紅，屬預期；變異驗證在刪除後做。`OptionPickerSheet` 的 `#Preview` 經 `CurrencyDisplayName.optionLabeling` 間接用到樣式，但原始碼只引用 `Shared/Localization` 的名稱，掃描不會命中，不需例外。
- 「Core 與 Shared 不引用 Feature」的守門也比對 Feature `Presentation/Formatting/` 的便利存取子名稱 (verify 與 review 後補上)：存取子不必寫出型別名就能使用 (例如 `.goalProgress(...)`)，只比對 Feature 的頂層宣告會漏掉 Core 與 Shared 對 Feature 樣式的依賴。

### 自訂樣式的清單與位置

主對話依 kit「Formatters」三種放置代定，名稱與位置如下 (每個一檔，附單元測試)：

| 樣式 | 位置 | 輸入 → 輸出 | 取代 |
| --- | --- | --- | --- |
| `DaySectionTitleFormatStyle` | `Core/Formatters/` | `Date` → 今天、昨天、同年月日星期、跨年年月日；存 `now`、`calendar`、`locale`，格式套 `calendar` 與 `calendar.timeZone`；今天與昨天寫成 `LocalizedStringResource("common.date.today")` 等字面值再經 `AppLanguage` 解析，讓字串目錄守門的型別呼叫規則收錄這兩個 key | `BLFormatters.daySectionTitle`、`OrderFormatters.daySectionTitle` |
| `MonthDayWeekdayFormatStyle` | `Core/Formatters/` | `Date` → 月日 (abbreviated) 與星期 (abbreviated) 以空格串接；存 `calendar`、`locale`，格式套 `calendar` 與 `calendar.timeZone`，呼叫端傳 `dateContext.calendar` (正式環境注入的就是裝置曆法，輸出不變) | `CampaignFormatters.dayWithWeekday`、`openDateText` |
| `IdeographicCommaListFormatStyle` | `Core/Formatters/` | `[String]` → 以「、」串接；參數 `omitsBlank` 為真時先去前後空白並略過空項 | `OrderFormatters.campaignsDisplayText` (不略過)、`categoriesTagText` (略過) |
| `OptionalPlaceholderFormatStyle<Base>` | `Core/Formatters/` | `Base.FormatInput?` → `nil` 為 `—`，其餘交給 `Base` | `BLFormatters.twd(Decimal?)`、`FxFormatters.rate`、`snapshotTimestamp` 的 `nil` 分支 |
| `ProgressCountFormatStyle` | `Core/Formatters/` | `Int` → `a/b`；存 `total`，不加千分位 | `CampaignFormatters.deliveryProgress`、`DashboardFormatters.deliveryProgress` |
| `TrendArrowPercentFormatStyle` | `Core/Formatters/` | `Decimal` → `↑`／`↓` (大於或等於 0 為 `↑`)、空格、絕對值的一位小數百分比 | `InsightsFormatters.trendDelta` 的非 `nil` 分支、`profitDelta` 的前半 |
| `LeadingMinusFormatStyle<Base>` | `Core/Formatters/` | `Base.FormatInput` → `-` 加 `Base` 的輸出，零也前置 | `OrderFormatters.minusTWD` |
| `MonthOverMonthFormatStyle` | `Core/Formatters/` | `Decimal?` → 三種模式 `arrowPercent` (箭頭百分比)、`signedPercent` (帶正號百分比)、`signedPoints` (帶正號百分點 ` pt`)；`nil` 為 `— MoM`，其餘結尾加 ` MoM` | `DashboardFormatters.profitDelta`、`percentDelta`、`marginDelta` |
| `CurrencyNameFormatStyle` | `Core/Formatters/` | 見上方幣別名稱的決策 | `CurrencyDisplayName.text` |
| `FullTimestampFormatStyle` | `Core/Formatters/` | `Date` → `yyyy/MM/dd HH:mm:ss`；曆法固定西曆、時區取傳入的時區，存 `timeZone`、`locale` | `OrderFormatters.fullTimestamp` (見下方「完整時間寫成自訂樣式」) |
| `CampaignSectionTitleFormatStyle` | `Campaigns/Presentation/Formatting/` | `CampaignSectionTitle` → 日 (委派 `DaySectionTitleFormatStyle`)、年月、年、月；存 `now`、`calendar`、`locale` | `CampaignFormatters.sectionTitle` 與 `BLFormatters` 的年月、年、月標題 |
| `OrderMarginFormatStyle` | `Orders/Presentation/Formatting/` | `OrderSummary` → 收款大於 0 時為毛利率的一位小數百分比，否則 `—` | `OrderFormatters.marginPercent` |
| `RevenueAndProfitFormatStyle` | `Orders/Presentation/Formatting/` | `OrderSummary` → 收款金額、空格、帶正號 (零也加) 的利潤 | `OrderFormatters.revenueAndProfitText` |
| `GoalProgressFormatStyle` | `Dashboard/Presentation/Formatting/` | `CGFloat` → `Int(progress * 100)` 截斷、`% / `、目標金額；存 `goal`、`locale` | `DashboardFormatters.goalProgress` |
| `CustomerTierTitleFormatStyle` | `Customers/Presentation/Formatting/` | `CustomerTier` → 本地化名稱依 `locale` 經 `AppLanguage` 解析，原文名稱原樣 | `CustomerFormatters.tierTitle` |

- `MonthOverMonthFormatStyle` 名稱不帶業務名詞、只用系統型別，依第 1 種放 Core；第 1 種看型別與名稱，不看目前只有 Dashboard 使用。
- 進度 `a/b` 與收款利潤朗讀值仍寫成樣式：前者有 Campaigns 與 Dashboard 共用，後者含金額格式化。使用者 2026-11-25 決定時，選項已註明這兩個例外。
- 毛利率與收款利潤用整個 `OrderSummary` 當輸入：規則要同時看收款與毛利，名稱離不開業務名詞，屬第 3 種。
- 客戶分級名稱寫成樣式 (主對話代定，t1p 第 1 輪判斷不明 2 傾向同一讀法)：`tier.title` 已選好文案，樣式只把它依語系呈現成文字，與幣別名稱的決定一致。

### 完整時間寫成自訂樣式

- **使用者 2026-11-25 採納主對話建議**：4.3 審查 (t17) 指出 `OrderEditFeature.State` 的 private `fullTimestamp(locale:)` 只用一次、10 行，依 kit「函式拆分」要寫回呼叫處；寫回後格式字串落在回傳 `LocalizedStringResource` 的 `orderDateTimestampText` 內，字串目錄守門會把它當成 key。
- 根本原因：`orderDateTimestampText` 是 K1 的組合文案 (「訂購日期：%@」)，同時做了組句與格式化句中的時間；K1 要求句中的值以 `FormatStyle` 格式化。
- 完整時間有系統樣式修飾以外的規則：曆法固定西曆 (注入民國曆也一樣)、時區取注入 calendar 的時區、位數固定。依 K2 寫成自訂樣式，名稱不帶業務名詞、只用系統型別，依第 1 種放 `Core/Formatters/`。
- 結果：State 方法只組句；格式字串在樣式的 `format(_:) -> String` 內，字串目錄守門不掃；不需要單次使用的 helper；東十四區與民國曆的時區注入測試改測樣式，State 測試只驗 key 與參數。
- 替代方案：保留 helper 並記為專案例外 (格式化與文案仍混在一起)；調整字串目錄守門排除格式字串插值 (放寬共用守門，可能放過真正漏收錄的 key)。都不採用。

### 不依語系的小型組字在使用處插值

- **使用者 2026-11-25 決定**：排名 `#1` (`CustomerFormatters.rankLabel`)、週次 `W3` (`InsightsFormatters.weekLabel`)、排行標題 `1. 名稱` (`InsightsFormatters.rankTitle`)、匯率單位 `1 USD` (`FxFormatters.unitRateLabel`) 不寫成樣式，在使用處以一行插值呈現 (例如 `Text(verbatim: "W\(weekNumber)")`)。
- kit 條文「輸出這個值依 locale 等規則呈現的顯示文字」可讀成算或不算；這四個輸出不依語系、沒有數字格式化，照「函式拆分」寫在使用處。

### 正負號改用系統樣式，只有一律前置減號寫成自訂樣式

- 主對話 2026-11-25 在 macOS Foundation 實測，台幣金額 1234、0、-1234 在 `zh_Hant_TW` 與 `en` 下 (實測)：
  - `.sign(strategy: .always(showZero: true))` 與 `signedTWD` (非負加 `+`) 逐字相同。
  - `.sign(strategy: .always(showZero: false))` 與 `signedProfit` (大於 0 才加 `+`) 逐字相同。
  - `plusTWD` 的使用處只傳非負的無卡補款，等同 `.always(showZero: true)`。
  - `minusTWD` 在 0 時輸出 `-$0`／`-NT$0`，系統樣式做不到 (負零輸出 `$0` 或 `+$0`)，改寫成 `LeadingMinusFormatStyle`。
- `OrderFormatters.fullTimestamp` 的 `DateFormatter` (`yyyy/MM/dd HH:mm:ss`、固定西曆、注入時區) 與 `Date.VerbatimFormatStyle` 在兩個語系下逐字相同 (實測 13:46:05 與 00:00:00)，`FullTimestampFormatStyle` 內部改用後者。
- macOS 的結果要在 iOS 模擬器再確認一次，見 Implementation Contract「逐字驗證」。

### 非格式化成員與 CampaignDateSectionBuilder 依成員規則搬家

- 分析頁 (主對話代定)：
  - `InsightsFormatters.trendBars`、`costDonutSlices` (連同巢狀型別 `CostSlice`)、`weekdayLabels` 搬進 `InsightsFeature.State` 的方法 (需要 `locale` 就帶參數)。`costDonutSlices` 由 `InsightsView` 取值後傳給 `InsightsCostStructureCard`。
  - 理由：它們含 `Decimal` 轉 `Double` 與朗讀金額的格式化，不是純 UI 計算，屬 ViewModel 職責。State 的方法會回傳 DesignSystem 的元件資料型別 (`BLBarChartValue`)，日後換圖表元件時 State 與測試要一起改，接受 (主對話代定，t1p 第 1 輪判斷不明 1 傾向同一讀法)。
  - `InsightsCostStructureCard` 只收圓餅區段與 `totalCost`，不再收 `segments`，圖例金額改用區段的 `valueDescription`，同一份資料只有一個入口；`SnapshotInsightsTests` 跟著改建構方式，基準圖不重錄。
- 報價成本占比：`QuoteFormatters.costShare` 含 `max(cost, 1)` 的規則，搬進 `QuoteFeature.State`，由 `QuoteView` 傳給 `QuoteBreakdownCard`。
- 開團日期區段：
  - `CampaignDateSectionBuilder.sections` 與它的 private helper 搬進 `CampaignListFeature.State` 本體，成為 `dateSections` 使用的 private 方法。
  - `CampaignSectionList` 的兩個 `#Preview` 改成建立 `CampaignListFeature.State` 後讀 `dateSections` (kit J1 的例子)。
  - 排序規則逐字沿用 `campaigns-style-compliance` 的「列表與詳情的衍生資料由 State 提供」。
- `CampaignFormatters.openDateText` 的「是否顯示」由 View 的條件判斷，格式交給 `MonthDayWeekdayFormatStyle`。

### 範圍只含被刪函式牽動的呼叫端

- **使用者 2026-11-25 決定**：9 個 Formatters 以外自己組顯示字串的地方另開 change (見 proposal Non-Goals)。
- 本 change 只換掉它們呼叫的被刪函式，資料形狀不變：
  - `OrderDateSection.group` 的 `title` 改用 `DaySectionTitleFormatStyle`。
  - `OrderEditFeature.State.campaignsDisplayText` 改用 `IdeographicCommaListFormatStyle`。
  - `OrderEditFeature.State.orderDateTimestampText` 改用 `FullTimestampFormatStyle`。
  - `OrderCostBreakdown`、`FeeItemManagementFeature.State.rowSubtitle` 的金額改用 `twd(locale:)`。

### 測試依擁有者改寫

- 新的自訂樣式：寫 `zh_TW`、`en_US`、邊界值三種情境 (不測預設 `locale`，見「樣式的環境值一律由呼叫端傳入，不給預設值」)。被取代成員的既有測試情境與預期值併入，不重新推導。
- 搬到 State 或 `BiometryKind` 的成員：既有情境改經擁有者驗證，預期值不變。
- 只驗證系統樣式包裝的測試 (例如 `BLFormatters.twd`、`percent`、`shortDate` 與各 Feature 的委派測試) 刪除。依使用者 2026-11-22 的原則，系統樣式不另寫測試；鏈與被刪的包裝相同時輸出也相同，鏈改變的項目另做逐字驗證。
- 時區注入測試改測新的擁有者，注入值仍與執行環境不同，並以變異 (移除時區設定) 確認轉紅：
  - `DateSectionFormattingTests` 的 `Pacific/Kiritimati` 與民國曆情境 → `DaySectionTitleFormatStyle`、`CampaignSectionTitleFormatStyle` 與 `FullTimestampFormatStyle`。
  - `DashboardFormattersSummaryTests` 的 3 條日期副標注入測試隨就地寫刪除 (見上方總覽日期副標)。
- 以被刪函式算預期值的測試 (例如 `RootFeatureForegroundTests`、`CampaignListFeatureDateContextTests`) 改成字面值預期，依 `.claude/rules/ios-unit-tests.md`。
- 被刪的共用檔 (`BLFormatters`、`OrderFormatters`) 的測試留到刪除受測檔的 4.1 一起刪，之前各 task 只讀它們的案例；4.1 刪前清點每個情境的去處。
- 開團的三個 `CampaignDateSectionBuilder*Tests`：
  - `CampaignDateSectionBuilderSectionTitleTests` 的 4 條 `sectionTitle_…` 直接測 `CampaignFormatters.sectionTitle`，移入 `CampaignSectionTitleFormatStyleTests`；第 5 條 (規格範例的三筆日分組) 改經 `CampaignListFeature.State.dateSections` 加新樣式。
  - `CampaignDateSectionBuilderTests` 改寫成 `CampaignListFeatureDateSectionsTests`，`CampaignDateSectionBuilderOrderingTests` 改寫成 `CampaignListFeatureDateSectionOrderingTests`，經 `CampaignListFeature.State.dateSections`。
  - `CampaignDateSectionBuilderTestSupport` 刪除，三個成員的去處 (t1p 第 2 輪建議 3)：
    - `makeDate`：本體只有一行，刪除，使用處直接寫 `try Date("…", strategy: .iso8601)`。
    - `makeCalendar(secondsFromGMT:)`：兩個 `CampaignListFeature…Tests` 共用，併入 `CampaignListFeatureTestSupport`。
    - `makeContext(now:)`：刪除。樣式測試直接把 `now`、`calendar` 傳給樣式；State 測試改用擴充後的既有 `CampaignListFeatureTestSupport.makeState`，在 `orders:` 之後新增 `grouping` (預設 `.day`，與 State 相同)、`statusFilter` (預設 `nil`) 與 `calendar` (預設 `nil`，維持現行不設 `dateContext`) 參數，既有的 22 處呼叫不必改，傳入 `calendar` 時以固定字面值的 `now` 設好 `dateContext` (區段的分組與排序不依 `now`)。不另開建立方法 (t17、t1p 第 3 輪建議)。
- snapshot 基準圖不重錄：基準不同即代表輸出改變，停下回報。

## Implementation Contract

- **行為不變**：capability-level 行為不變。每個被改寫成員在 `29473efc` 的實作是基準，畫面文字、朗讀值、佔位符號 (`—`、`— MoM`)、key 與 `LocalizedStringResource` 的 key 與參數都要逐字相同。
- **對照表**：
  - 上方「自訂樣式的清單與位置」與「挑選或組合文案的成員依 K1 搬到擁有者」兩張表。
  - 其餘成員：

| 現行成員 | 改成 |
| --- | --- |
| `BLFormatters.twd(Decimal)`、`OrderFormatters.twd`、`CampaignFormatters.twd` | `.twd(locale:)` |
| `BLFormatters.percent` (一位小數)、`OrderFormatters.percent` | 使用處 `.percent.precision(.fractionLength(1)).locale(locale)` |
| `BLFormatters.percent(_:fractionLength: 0)`、`CampaignFormatters.receivedRatioText` | 使用處 `.percent.precision(.fractionLength(0)).locale(locale)`，保留現行先轉 `Decimal(...)` 再格式化 (`Double` 直接格式化在 .5 邊界可能四捨五入不同) |
| `BLFormatters.percent(scaled:)` | 使用處先除以 100，再用一位小數百分比 |
| `BLFormatters.shortDate`、`OrderFormatters.shortDate` | 使用處 `.dateTime.month(.defaultDigits).day(.defaultDigits).locale(locale)` |
| `CampaignFormatters.shortDate`、`reminderTimestamp` | 使用處照現行的鏈；與上一列格式不同，不合併 |
| `OrderFormatters.signedTWD`、`plusTWD` | `.twd(locale:).sign(strategy: .always(showZero: true))` |
| `DashboardFormatters.signedProfit` | `.twd(locale:).sign(strategy: .always(showZero: false))` |
| `OrderFormatters.currency` | 使用處 `.currency(code: currency.code).precision(.fractionLength(0)).locale(locale)` |
| `OrderFormatters.fullTimestamp` | `FullTimestampFormatStyle`，`OrderEditFeature.State.orderDateTimestampText` 以注入 calendar 的時區呼叫 |
| `DashboardFormatters.dateSubtitle` | `DashboardView` 就地以帶 `calendar`、`timeZone`、`locale` 的 `Date.FormatStyle` 格式化 `dateContext.now` |
| `FxFormatters.presetAmount` | 使用處 `.number.precision(.fractionLength(0)).locale(locale)` |
| `FxFormatters.rate`、`snapshotTimestamp` | `OptionalPlaceholderFormatStyle` 包住現行的系統樣式 |
| `InsightsFormatters.trendDelta` | View 對 `nil` 照舊改顯示比較說明，非 `nil` 用 `TrendArrowPercentFormatStyle` |

- **刪除完成的判定**：`grep -rnE '\b(BL|Order|Campaign|Customer|Dashboard|Fx|Insights|Quote|AppLock)Formatters\b|CampaignDateSectionBuilder|PercentUpToOneFractionDigitFormatStyle|DateSectionFormattingTests|CurrencyDisplayName\.(text|searchKeywords)' apps/ios/BuyLedger apps/ios/BuyLedgerTests apps/ios/BuyLedgerUITests` 沒有結果，doc comment 也要跟著改；唯一允許的是 `LocalizationCatalogSourceGuardsTests` 合成樣本的路徑標籤 (見 proposal Non-Goals)。
- **字串目錄**：不新增、不刪除 key，抽取狀態不變。K1 文案搬家後仍是非 DEBUG 程式碼中的 `LocalizedStringResource` 字面值。`String+SourceLiteralScan.swift` 的 `displayProperties` 只移除已不存在的成員名稱 (`daySectionTitle`、`yearMonthSectionTitle`、`yearSectionTitle`、`monthSectionTitle`)，不新增 `format`：加了之後所有樣式 `format(_:)` 內的 verbatim 字面值 (` MoM`、` pt`) 都會被當成 key。今天與昨天改由 `DaySectionTitleFormatStyle` 內的 `LocalizedStringResource` 字面值讓型別呼叫規則收錄。主對話代定 (t17 第 1 輪判斷不明 J1，採 t1p 建議 5 的做法)。`sparklineSummary` 搬進 State 後仍同名，且回傳 `LocalizedStringResource`，不受影響。
- **逐字驗證**：主對話在派第 2、3 組前，於 iPhone 17 模擬器以量完即刪的暫時單元測試確認以下項目在 iOS 上與 macOS 實測相同，結果記在 tasks.md。不一致時停下，改寫成自訂樣式並更新本文件：
  - 系統正負號 (`showZero` 兩種)。
  - 負零。
  - `Date.VerbatimFormatStyle` 對 `DateFormatter`。
  - 一位小數百分比加正號與 `percentDelta` 字串串接。
- **改到的檔整檔對齊**：依 `apps/ios/CLAUDE.md`，行寬以字元數計 (中文字算 1)。proposal Non-Goals 與 `apps/ios/CLAUDE.md`「過渡例外」列名的項目不在本 change 修。
- **失敗模式**：
  - snapshot 基準不符、字串目錄出現 stale 或新增條目、時區注入測試在變異下不轉紅：停下回報，不重錄、不放寬。
  - 刪除後的 grep 有程式碼結果：該 task 未完成。

## Risks / Trade-offs

- [`Text(_:format:)` 可能以環境 locale 覆寫樣式的 locale] → 環境 locale 由 `RootView` 注入 App 語言，與傳入的 `locale` 同源，兩種行為的結果相同；樣式一律明確帶 `locale`，不依賴環境。
- [macOS 與 iOS 的 Foundation 格式化可能不同] → Implementation Contract「逐字驗證」在派工前於 iPhone 17 模擬器確認。
- [搬家改變元件參數 (卡片改收 State 算好的值)，Preview 或 snapshot 測試要改建構方式] → 只改傳入方式，基準圖不重錄。
- [`MonthDayWeekdayFormatStyle` 改收注入的 `calendar`，與現行用裝置設定的預設值不同] → 正式環境注入的 `calendar` 就是裝置曆法與時區，輸出不變；測試因此能固定時區驗證跨日邊界。
- [刪除只測系統樣式包裝的測試後，這些輸出只剩 snapshot 與 UI 測試涵蓋] → 依使用者原則接受；鏈改變的項目由逐字驗證確認。
- [總覽日期副標的時區與曆法注入失去單元測試，之後漏設 `calendar` 或時區不會轉紅] → 使用者 2026-11-25 接受；locale 守門只檢查 `locale`。

## Migration Plan

- 依 tasks 的三段進行 (expand → migrate → contract)：
  1. 先新增共用樣式與便利存取子，不動呼叫端。
  2. 依 Feature 改呼叫端，各 Feature 刪除自己的 Formatters 檔。
  3. 最後刪 `BLFormatters`、`OrderFormatters` 與 `CurrencyDisplayName.text`，同步文件。
- 每段結束都能建置，受影響的測試通過。
- 回復：純程式碼重構，回復即還原提交，沒有資料或 schema 變動。

## Open Questions

(無)
