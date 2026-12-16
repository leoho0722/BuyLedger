## Why

ios-dev-kit 8.2.0 (2026-11-25) 規定給畫面顯示的格式化 helper 不看呼叫端數量一律改寫成 `FormatStyle`，並以 K1 到 K3 界定格式化與挑選文案的分界、系統樣式便利存取子的條件，以及 `Shared/` 屬 Core 層級。BuyLedger 的 9 個 `*Formatters` 與 `CurrencyDisplayName` 仍是無 case enum 的靜態函式，`apps/ios/CLAUDE.md` 也把它們列為「已決定改依 kit、尚未遷移」的過渡例外。使用者 2026-11-22 決定在 `02-ios-dev-kit-namespace-members` 之後以本 change 處理 (見該 change design「拆成三個 change」)；`04-ios-dev-kit-orders-namespaces` 要用本 change 新增的樣式，排在之後。

## What Changes

- 新增自訂 `FormatStyle` (每個一檔，附單元測試)：
  - `apps/ios/BuyLedger/Core/Formatters/`：日期區段標題、月日加星期、頓號串接、`nil` 顯示「—」、進度 `a/b`、箭頭百分比、一律前置減號、月比較 (MoM)、幣別名稱、完整時間，共 10 個。
  - Feature 的 `Presentation/Formatting/`：開團區段標題 (Campaigns)、毛利率與收款利潤朗讀值 (Orders)、月目標進度 (Dashboard)、客戶分級名稱 (Customers)，共 5 個。
- 新增 `apps/ios/BuyLedger/Core/Extensions/FormatStyle+Extensions.swift`：台幣金額 `twd(locale:)` 與最多一位小數的百分比 `percentUpToOneFractionDigit(locale:)` 兩個系統樣式便利存取子；後者取代既有的 `PercentUpToOneFractionDigitFormatStyle` 自訂型別 (它只包了系統樣式)。
- 呼叫端改寫：
  - 只包系統樣式的 helper 在使用處寫完整的系統樣式；正負號改用系統 `.sign(strategy:)`。
  - 不依語系的小型組字 (排名 `#1`、週次 `W3`、排行標題 `1. 名稱`、匯率單位 `1 USD`) 在使用處直接插值。
- 挑選或組合文案的 helper 依 K1 搬家，回傳 `LocalizedStringResource`：
  - 搬進 State：手續費輸入說明 (訂單編輯)、目標毛利上限提示 (報價)、付款方式與類別篩選標題 (訂單清單)、走勢摘要 (總覽)、換算標籤與匯率來源副標 (匯率)、前幾名客戶標籤 (客戶)、App 鎖定保護說明 (設定)。
  - 解鎖按鈕標題改寫成 `BiometricAuthService.BiometryKind` 的屬性。
- 新增守門測試 `DisplayFormatLocaleScanTests`：正式程式碼中給畫面顯示的系統樣式鏈與 `.formatted()` 必須明確帶 `locale`，輸入欄的數字格式與三個圖表座標軸除外。
- `LayerBoundaryTests` 的 DesignSystem 規則加上從 `Core/Formatters` 與 `Core/Extensions/FormatStyle+Extensions.swift` 推導出的樣式型別名與便利存取子名稱。
- `*Formatters` 內不是格式化的成員與 `CampaignDateSectionBuilder` 依成員規則搬家：
  - 分析頁的走勢長條、成本圓餅與星期標籤搬進 `InsightsFeature.State`。
  - 報價成本占比搬進 `QuoteFeature.State`。
  - 開團日期區段的建立搬進 `CampaignListFeature.State`；`CampaignSectionList` 的兩個 Preview 改成建立 State 後讀 `dateSections`。
- `CurrencyDisplayName`：
  - 畫面上的幣別名稱改用新的幣別名稱樣式。
  - Foundation 查表留在原檔，改成 internal 供樣式與選擇器共用。
  - `searchKeywords` 刪除 (選擇器直接呼叫查表)，`optionLabeling` 保留。
- 刪除 `BLFormatters` 與其餘 8 個 `*Formatters`、`CampaignDateSectionBuilder.swift`、`PercentUpToOneFractionDigitFormatStyle.swift`。
- 測試：
  - 各 `*FormattersTests` 改寫成自訂樣式的測試，或改經擁有者 (State、`BiometryKind`) 驗證。
  - 只驗證系統樣式包裝的測試刪除。
  - `CampaignDateSectionBuilder*Tests` 改經 `CampaignListFeature.State`。
  - 日期區段時區注入的測試改測新樣式；總覽日期副標照 kit 在畫面就地寫，它的 3 條時區與曆法注入測試刪除 (使用者 2026-11-25 決定)。
  - 守門測試的顯示屬性清單同步。
- 文件：同步 `apps/ios/CLAUDE.md`、`.claude/rules/ios-design-system.md`、`.claude/rules/ios-accessibility-localization.md`、`apps/ios/README.md` 中格式化的規則與引用，並補上 Core 可引用 `Shared/` (K3)、DesignSystem 不使用 Core 的格式樣式與存取子。

## Non-Goals

- 9 個 `*Formatters` 以外、自己組顯示字串的地方 (使用者 2026-11-25 決定另開 change)：
  - `OrderDetailFeature.State` 的來源、類別、開團文字。
  - `OrderDateSection.title` 與 `OrderEditFeature.State.campaignsDisplayText` 的資料形狀，改暴露原始值。本 change 只把它們呼叫的被刪函式換成新樣式。
  - `InsightsStats` 在 Domain 產生的走勢段標籤。
  - `LookupItemRow` 的付款方式旗標名稱。
  - `OrderCategoryGrid` 的類別分組名稱。
  - `LedgerOrder.itemSummary`：空清單寫死「未命名商品」，英文模式會露出中文，是既有的本地化缺陷。
- Orders 命名空間成員：`OrdersListQuery.filterSummary`、`OrderEditDraftOperations.categoriesDisplayText` 屬 `04-ios-dev-kit-orders-namespaces`，該 change 使用本 change 的頓號串接樣式。
- Design System 元件內部的組字 (`BLPhotoViewer` 的張數、圖表的朗讀摘要)：DesignSystem 不能依賴 Core，維持現狀。
- `BLBarChart`、`BLDonutChart`、`BLSparkline` 的無障礙座標軸以裝置語系而非 App 語言格式化 (`$0.formatted()`)：既有的小偏差，另案；locale 守門把這三處列為例外。
- `DisplayFormatLocaleScanTests` 的掃描邏輯有自己的合成樣本測試，依 kit「測試 target 的工具型別」應拆成 `Guards/DisplayFormatLocale/` 的掃描器與測試，`Anchor`、`Verdict`、`Hit`、`ScanResult` 的存取層級一併收緊：本 change 依 design 維持單檔，歸 `05-ios-dev-kit-8-test-fixtures` 的 Guards 工具型別清查 (t1p 審查建議，主對話代定)。
- `LocalizationCatalogSourceGuardsTests` 合成樣本中的 `Features/Orders/OrderFormatters.swift` 路徑標籤：只是樣本標籤，不讀實際檔案，隨 `LocalizationSourceScanner` 在 `05-ios-dev-kit-8-test-fixtures` 處理。
- 畫面輸出不變：所有文字、佔位符號與 key 逐字維持現狀，不新增或刪除 String Catalog 的 key。

## Impact

- Affected specs: none
- Affected code:
  - New:
    - apps/ios/BuyLedger/Core/Formatters/ 下 10 個 `<Name>FormatStyle.swift`
    - apps/ios/BuyLedger/Core/Extensions/FormatStyle+Extensions.swift
    - apps/ios/BuyLedger/Features/Campaigns/Presentation/Formatting/、Features/Orders/Presentation/Formatting/、Features/Dashboard/Presentation/Formatting/、Features/Customers/Presentation/Formatting/ 下的 `<Name>FormatStyle.swift`
    - apps/ios/BuyLedgerTests/Core/Formatters/ 與各 Feature 測試目錄下對應的 `<Name>FormatStyleTests.swift`
    - apps/ios/BuyLedgerTests/Core/Extensions/FormatStyle+ExtensionsTests.swift
    - apps/ios/BuyLedgerTests/Guards/DisplayFormatLocaleScanTests.swift
    - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignListFeatureDateSectionsTests.swift、CampaignListFeatureDateSectionOrderingTests.swift (由三個 `CampaignDateSectionBuilder*Tests` 改寫)
  - Modified:
    - apps/ios/BuyLedger/Features/ 下 App (AppLock)、Campaigns、Customers、Dashboard、FX、Insights、Lookups (FeeItemManagementFeature)、Orders、Quote、Settings 的 View 與 Feature
    - apps/ios/BuyLedger/Core/Authentication/BiometricAuthService.swift
    - apps/ios/BuyLedger/Shared/Localization/CurrencyDisplayName.swift
    - apps/ios/BuyLedger/Shared/DesignSystem/Components/Progress/BLProgressView.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrderDateSection.swift
    - apps/ios/BuyLedgerTests/ 下各 Feature 的格式化與 State 測試、CampaignListFeatureTestSupport.swift、SnapshotTests/SnapshotInsightsTests.swift、Guards/LocalizationCatalog/LocalizationCatalogAppLanguageTests.swift、Guards/Scanning/String+SourceLiteralScan.swift、Guards/LayerBoundary/LayerBoundaryTests.swift
    - apps/ios/CLAUDE.md
    - apps/ios/README.md
    - .claude/rules/ios-design-system.md
    - .claude/rules/ios-accessibility-localization.md
    - .claude/rules/ios-unit-tests.md (Swift Regex 的守門寫法)
  - Removed:
    - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLFormatters.swift
    - apps/ios/BuyLedger/Features/App/Presentation/AppLock/AppLockFormatters.swift
    - apps/ios/BuyLedger/Features/Campaigns/Presentation/Formatting/CampaignFormatters.swift
    - apps/ios/BuyLedger/Features/Customers/Presentation/Formatting/CustomerFormatters.swift
    - apps/ios/BuyLedger/Features/Dashboard/Presentation/Formatting/DashboardFormatters.swift
    - apps/ios/BuyLedger/Features/FX/Presentation/Formatting/FxFormatters.swift
    - apps/ios/BuyLedger/Features/Insights/Presentation/Formatting/InsightsFormatters.swift
    - apps/ios/BuyLedger/Features/Orders/Presentation/Formatting/OrderFormatters.swift
    - apps/ios/BuyLedger/Features/Quote/Presentation/Formatting/QuoteFormatters.swift
    - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignList/Queries/CampaignDateSectionBuilder.swift
    - apps/ios/BuyLedger/Core/Formatters/PercentUpToOneFractionDigitFormatStyle.swift
    - apps/ios/BuyLedgerTests/Core/Formatters/PercentUpToOneFractionDigitFormatStyleTests.swift
    - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignDateSectionBuilderTestSupport.swift、三個 `CampaignDateSectionBuilder*Tests.swift`
    - apps/ios/BuyLedgerTests/Features/Orders/DateSectionFormattingTests.swift
    - 8 個 `<Name>FormattersTests.swift`、`DashboardFormattersSummaryTests.swift`、`AppLockFeatureFormattersTests.swift` (情境移到新樣式或擁有者的測試後刪除)
- Compatibility: no capability-level observable behavior changes
