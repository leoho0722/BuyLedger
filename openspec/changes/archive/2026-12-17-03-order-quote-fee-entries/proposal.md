## Why

訂單公式目前把刷卡費按收款計算、運費只在貨到付款時計入，非貨到付款的訂單因此少算了賣家實際付出的運費，獲利被高估；報價也另外寫了一份按商品成本計算的三種手續費，報價時的目標毛利和開單後的毛利對不起來。本 change 是自訂費用項目拆分的第三段 (前置為 `02-fee-items-and-lookups`)，讓訂單、報價、合併與成本圖表都改用 02 建好的費用清單與共用的費用計算。

## What Changes

- **BREAKING** 訂單公式：刷卡費改為按「商品成本 + 來源國當地運費」計算；三種運費一律計入成本；總成本改為商品成本、運費與所有費用項目的合計。既有訂單一律照新公式重算。
- 訂單編輯畫面分成「手續費」(由訂單來源與付款方式帶入) 與「其他成本」(手動加入或自動帶入) 兩區；新訂單帶入自動帶入的項目。
- 付款方式要先選訂單來源才能選，清單只列出該來源接受的付款方式。換了訂單來源時，新來源也接受的付款方式會保留並改用新組合的費率，不接受就清空，重選付款方式之前不能存檔。在選擇器裡新增的付款方式，會自動加進目前訂單來源的接受清單。
- 報價試算：新增國內運費欄位，可以選訂單來源與付款方式來帶入費用；建議售價改為「小計 ÷ (1 − 目標毛利 − 按收款抽成的比例合計)」，仍無條件進位到 10 元；目標毛利的上限改為「低於 100% 減去抽成比例」。
- 合併訂單：同名的固定金額項目相加，比例項目依各自的基準金額加權平均。
- 訂單詳情與分析頁的成本圖表改為每個費用項目各自一塊 (與固定區塊同名時也各自一塊)；分析頁補上原本漏掉的來源國當地運費。
- 付款方式的貨到付款旗標仍在，但不再影響獲利 (旗標本身由 `04-remove-legacy-fee-fields` 移除)。
- 因新公式與新欄位失效的既有 UI 測試在本 change 改寫，新行為以 UI Automation 實測。

## Capabilities

### New Capabilities

(無)

### Modified Capabilities

- `order-fee-items`: 費用的帶入與切換規則、成本圖表如何呈現費用項目 (這份 spec 由 `02-fee-items-and-lookups` 新增)
- `order-financial-formula`: 總成本、運費計入條件與刷卡費基準改用新公式
- `quote-pricing-formula`: 建議售價公式、目標毛利上限、報價的費用來源與國內運費
- `order-editor-options`: 付款方式依訂單來源篩選、換訂單來源時的處理、清空付款方式後的存檔條件、費用清單的分區與比例輸入
- `order-merge`: 費用清單的合併規則
- `color-system-foundation`: 成本圖表的配色範例改為逐項費用
- `text-input-ergonomics`: 數字欄位範例中的刷卡手續費欄改為比例費用欄
- `lookup-management`: 補勾貨到付款旗標不再改變既有訂單的獲利，付款方式回溯的範例改用無卡旗標
- `adaptive-layout`: 訂單詳情摘要的範例金額依新公式重算
- `app-localization`: 報價上限說明的範例改為「目標毛利加上抽成比例」

## Impact

- Affected specs: `order-fee-items`、`order-financial-formula`、`quote-pricing-formula`、`order-editor-options`、`order-merge`、`color-system-foundation`、`text-input-ergonomics`、`lookup-management`、`adaptive-layout`、`app-localization` (修改)
- Affected code:
  - apps/ios/BuyLedger/Core/Domain/OrderSummary.swift、apps/ios/BuyLedger/Core/Domain/OrderFeeEntry.swift、apps/ios/BuyLedger/Core/Domain/OrderFeeEntryResolver.swift、apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift (`merged(with:now:isCardless:)`)、apps/ios/BuyLedger/Core/Domain/LedgerOrder+Samples.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/ (Feature、Models、Views)、apps/ios/BuyLedger/Features/Orders/Presentation/OrderEditPickers/、apps/ios/BuyLedger/Features/Orders/Presentation/OrdersPresentation/、apps/ios/BuyLedger/Features/Orders/Presentation/OrderDetail/ (OrderDetailFeature.swift 與 Views)、apps/ios/BuyLedger/Features/Orders/Presentation/Root/
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupAdditionRequest.swift、apps/ios/BuyLedger/Features/Lookups/Presentation/LookupCatalog/ (`RootFeature`、`MoreFeature` 只原樣轉送新增請求，預期不改)
  - apps/ios/BuyLedger/Features/Quote/Presentation/Root/
  - apps/ios/BuyLedger/Features/Insights/Domain/InsightsStats.swift、apps/ios/BuyLedger/Features/Insights/Domain/InsightsCostSegment.swift、apps/ios/BuyLedger/Features/Insights/Presentation/Root/InsightsFeature.swift (`CostSlice`)、apps/ios/BuyLedger/Features/Insights/Presentation/Root/Views/ (`InsightsView`、`InsightsCostStructureCard`)
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLDonutSegment.swift、apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLDonutChart.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedOrderValues.swift、apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedOrders.swift、apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedProfile.swift、apps/ios/BuyLedgerAccessibilityIDs/、apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedgerTests/ (含 apps/ios/BuyLedgerTests/Fixtures/LedgerOrder+Fixture.swift 與因新公式改變預期值的測試、snapshot) 與 apps/ios/BuyLedgerUITests/ (訂單編輯與報價的 Page Object、`OrderDetailUITests`、`InsightsUITests`、`DashboardLayoutUITests`、`OrderEditInputFocusUITests`、`QuoteInputFocusUITests`、Support/LaunchOptions.swift、種子值的主題命名空間與新增的 UI 測試)
- 資料：既有訂單的獲利會照新公式改變。非貨到付款訂單會扣掉運費，刷卡費改用國外刷卡支付金額當基準。
