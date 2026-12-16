自訂費用項目拆分的第三段 (共四段，見 design「Context」)。**前置**：`02-fee-items-and-lookups` 已 archive；開始前主對話以 `git log` 確認，並重新確認 design「Context」列出的前提仍成立。工作分支沿用 `features/custom-fee-items` (主對話代選)。本 change 與 `02-fee-items-and-lookups`、`04-remove-legacy-fee-fields` 一起發版，中間不出 TestFlight。各任務標「原 x.y」的是它在 `custom-fee-items` 2026-11-17 版 tasks 的編號。2026-12-15 ingest 已把 kit 對齊改過的檔名與型別改成現況 (見 design「Context」)；本 change 排在 kit 測試對齊 06 至 08 與 `carriedNames` 修正之前 (使用者 2026-12-15 決定)。同日依規劃審查 (`opus-xhigh-reviewer`、`fable-arch-reviewer` 子代理) 新增前置任務 1.1 並重新編號，對照見本檔末「2026-12-15 重新編號」。

平行組與分工 (2026-12-15 `hc ls` 只有主對話 t16，實作終端與審查終端都沒開；使用者決定依任務難易度與明確度分派給 `haiku-max-implementer` 與 `sonnet-xhigh-implementer` 子代理，各任務的分派由主對話代選)：

- **角色**
  - 實作者：`sonnet-xhigh-implementer` 接要自行判斷 API 形狀、狀態流或寫法未定的任務 (1.1、2.1、3.1、3.2、4.1、4.2、5.2)；`haiku-max-implementer` 接規則與範例完整、照既有寫法即可完成的任務 (2.2、2.3、5.1、5.3、6.1)。同型別可同時開多個。`haiku-max-implementer` 交回後驗證或審查連續兩輪未過，改派 `sonnet-xhigh-implementer` 重做該任務並記錄。
  - 審查者：`opus-xhigh-reviewer` (審正確性並逐檔逐條做 style 閘門) 與 `fable-arch-reviewer` (審架構) 子代理，兩者都沒有參與本 change 的實作。
- **前置 (1.1)**：改 `Core/Domain/OrderSummary.swift`、`Core/Domain/OrderFeeEntry.swift`、`Core/Domain/OrderFeeEntryResolver.swift` 與它們的測試，並把 `QuoteFeatureTests` 中驗證 `OrderSummary` 的測試搬到 `OrderCalculationTests`。組 A、組 C 都排在它之後。
- **組 A (訂單財務、合併與圖表)**：2.1 之後 2.2 與 2.3 平行 (2.2 只改合併與其測試，2.3 只改 `Features/Insights/` 與其測試)，改 `Core/Domain/OrderSummary.swift`、`Core/Domain/LedgerOrder.swift` (`merged(with:now:isCardless:)`)、`Core/Domain/LedgerOrder+Samples.swift`、`App/Testing/Seed/BLUITestSeedOrderValues.swift`、`Features/Orders/Presentation/OrderDetail/`、`Features/Insights/`、`Shared/DesignSystem/` 的圈狀圖元件 (`BLDonutSegment`、`BLDonutChart`) 與 `apps/ios/BuyLedgerTests/Fixtures/LedgerOrder+Fixture.swift`，以及因新公式改變預期值的單元測試與 snapshot (`SnapshotToolsTests` 除外)。
- **組 B (訂單編輯)**：3.1 → 3.2 改 `Features/Orders/Presentation/OrderEdit/`、`Features/Orders/Presentation/OrderEditPickers/`、`Features/Orders/Presentation/OrdersPresentation/`、`Features/Orders/Presentation/Root/OrdersFeature.swift`，3.2 另改 `Features/Lookups/Domain/LookupAdditionRequest.swift` 與 `Features/Lookups/Presentation/LookupCatalog/LookupCatalogFeature.swift`；3.1 排在 2.2 之後 (同檔：兩者都改 `OrdersFeatureMergePrefillTests`、`OrderEditFeatureMergeTests`)。
- **組 C (報價)**：4.1 → 4.2 只改 `Features/Quote/` 與其測試 (含 `SnapshotToolsTests`)，排在 1.1 之後，與組 A、組 B 檔案互斥。
- **組 D (UI 測試)**：5.1 改 `OrderDetailUITests`、`InsightsUITests`、`DashboardLayoutUITests` 等依種子獲利斷言的測試、`Support/LaunchOptions.swift`，以及回溯種子所在的 `App/Testing/Seed/BLUITestSeedOrders.swift`、`BLUITestSeedOrderValues.swift`、`BLUITestSeedProfile.swift`，在 2.3 之後；5.2 改 `Screens/Orders/OrderEditScreen.swift`、`OrderEditInputFocusUITests` 與新增的訂單編輯 UI 測試，在 3.2 之後；5.3 改 `Screens/Tools/QuoteScreen.swift`、`QuoteInputFocusUITests` 與新增的報價 UI 測試，在 4.2 之後。三者檔案互斥 (identifier 常數與種子名稱的主題命名空間由主對話寫入)，可以平行實作，UI 測試由主對話依序執行。
- **組 E (收尾)**：6.1 文件、6.2 回歸、6.3 審查依序進行。
- **共同規則**
  - 實作者只改檔案，交回前只跑 `swiftc -parse`；建置、測試、snapshot 重錄與勾選 task 都由主對話執行，同一時間只跑一組測試。每次派工前後比對 `git status --short`。
  - 行為任務先寫會失敗的測試再實作 (TDD)，新寫或改到的單元測試依 `<方法>_<情境>_<預期>` 命名；UI 測試依 `.claude/rules/ios-ui-tests.md`「命名與測試結構」(類別 `<Screen>UITests`、方法 `test<Member>_<情境>_<預期>`)；都用 Given／When／Then，預期值寫字面值。
  - 依 design「排在 kit 測試對齊之前時，改到的檔整檔對齊的範圍」：新寫的程式依現行 ios-dev-kit 撰寫；改到的既有檔整檔對齊，但屬 06、07、08 的項目不在本 change 做，只改預期值字面值或機械改名的檔不算改到；style 閘門依同一範圍判定。
  - 依 design「訂單編輯與報價共用的費用操作」：百分比換算、改數值、由費用項目建立一筆費用、可加入的費用項目、比例值域都呼叫 1.1 建立的共用成員，`Features/Orders` 與 `Features/Quote` 不各寫一份。
  - 依 design「中途只要求建置與單元測試全過」：中途的任務只跑建置與受影響的單元測試；既有 UI 測試的預期值與舊 identifier 集中在組 D 改寫。
  - 依 design「字串目錄與 identifier 由主對話統一寫入」：實作者在回報裡列出新的字串 key 與正體中文、英文，以及新的 identifier 名稱，由主對話寫進 `Localizable.xcstrings` 與 `BLAccessibilityID+*.swift`；移除最後一處使用時也列出，主對話 grep 確認後刪除。這類任務都要跑 `LocalizationCatalogTests` 與 `AccessibilityIdentifierScanTests`。

## 1. 共用的費用計算 (前置)

- [x] 1.1 (2026-12-15 新增；前置：`02-fee-items-and-lookups` 的費用型別與 `OrderFeeEntry.amount(on:)` 已完成) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依 design「OrderSummary 的形狀與共用入口」與「訂單編輯與報價共用的費用操作」，只新增、不改現有行為：
  - `OrderSummary` 新增以原始值為參數的建構 (商品成本、國內、國際、來源國當地運費、收款、無卡補款與折抵、費用清單)，依 design「訂單公式：運費一律計入，刷卡費按國外刷卡支付金額」計算，輸出商品成本、三種運費各自的金額、逐筆費用 (名稱與金額)、費用合計、運費合計，`totalCost` 只由這些明細相加。`init(order:)` 這一步維持舊公式、不呼叫新建構，由 2.1 切換。
  - `OrderFeeEntry` 新增共用成員：改數值後的新費用、比例的百分比讀寫 (捨入到百分比兩位小數、中點遠離零，與 `OrderEditFeature.State` 現行的私有換算相同)、由費用項目以預設值與指定來源建立一筆費用；比例值域 0 至 1 的夾限。`OrderFeeEntryResolver` 新增「主檔中尚未在清單內、依名稱排序的可加入費用項目」，並讓 resolver 內兩處逐欄建立費用的寫法改呼叫新成員。
  - 把 `QuoteFeatureTests.totalCost_與報價相同輸入_回傳指定總成本` 搬到 `OrderCalculationTests` (受測型別是 `OrderSummary`)，預期值不變。
  
  先寫新建構與共用成員的測試：`OrderCalculationTests` 重現 spec「Total cost includes every shipping amount and every fee entry」的兩個範例 (總成本 1160 與 1299.4)，`OrderFeeEntry` 與 resolver 的新成員各自的測試涵蓋 spec「Fee rate percentages keep the value the user entered」的範例表。新成員在 3.x、4.x 才有正式呼叫端，屬 kit「已排定的後續變更要用」的例外。驗證：實作者交回前 `swiftc -parse`；主對話跑 `OrderCalculationTests`、`OrderFeeEntry*Tests`、`OrderFeeEntryResolverTests`、`QuoteFeatureTests` 0 失敗，完整單元測試 0 失敗 (行為不變)。

## 2. 訂單財務、合併與成本圖表

- [x] 2.1 [after: 1.1] (原 5.1；真依賴：需要 1.1 的新建構) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依 design「訂單公式：運費一律計入，刷卡費按國外刷卡支付金額」、「OrderSummary 的形狀與共用入口」、「費用項目依名稱排序」、「成本圖表逐項顯示費用並沿用各頁既有配色」與「圈狀圖以獨立識別區分區塊」，讓 spec「Total cost includes every shipping amount and every fee entry」、「Cost breakdowns show every fee item as its own segment」的訂單詳情部分與 spec「The order detail content uses one arrangement in both layouts」的範例成立：
  - `OrderSummary.init(order:)` 改呼叫 1.1 的新建構；移除 `cardFee`、`platformFee`、`paymentFee`、`codShippingCost`。
  - `OrderDetailFeature.State.costComponents` 改成只讀 `OrderSummary` 的明細：商品成本、三種運費與每個費用項目各一塊，不再依貨到付款決定運費。`CostComponent` 的識別由明細的種類導出 (固定區塊與「費用加名稱」分開)，標題區分 catalog key 與使用者資料 (費用項目名稱以 verbatim 呈現)，費用依名稱排序並輪流用 orange、teal、purple；`OrderDetailCostView` 的圈狀圖與圖例隨之逐項呈現。
  - `BLDonutSegment` 改以獨立的識別值區分區塊，不再以顯示文字當 `id`；`BLDonutChart` 的類別值與配色以識別值對應，圖例與朗讀仍顯示名稱。費用項目與固定區塊同名時兩塊都要出現。
  - 詳情摘要的「手續費」改為「費用合計」(`OrderDetailSummaryView`)。
  - `LedgerOrder.fixture` 依 design「舊費率參數轉成費用清單的對映」把舊費率參數轉成費用清單；`LedgerOrder+Samples.swift` 與 `BLUITestSeedOrderValues.swift` 的種子訂單改傳 `feeEntries`，舊費率依 design「03 結束時舊欄位的過渡狀態」處理 (種子訂單的費用名稱沿用 `02-fee-items-and-lookups` 的種子費用項目)。
  
  先改 `OrderCalculationTests`、`OrderDetailFeatureCostTests`、`BLDonutChartTests`，涵蓋規格的公式情境、配色情境與同名區塊情境，並更新所有因新公式而改變預期值的單元測試 (含 1.1 搬來的報價對照測試，以及付款方式回溯的測試：補勾貨到付款不再改變獲利，依 design「貨到付款旗標仍在但不再影響獲利」)；派工前主對話先 grep 出要改預期值的測試檔清單寫進派工單。驗證：實作者交回前 `swiftc -parse`；主對話跑完整單元測試與 `LocalizationCatalogTests` 0 失敗；`SnapshotOrderDetailTests`、`SnapshotDashboardTests`、`SnapshotCustomersTests`、`SnapshotInsightsTests`、`SnapshotCampaignsTests`、`SnapshotCampaignDetailTests`、`SnapshotOrdersTests` 的差異確認只來自新公式與逐項圖表後重錄。
- [x] 2.2 [after: 2.1] (原 5.3；真依賴：新案例要用 2.1 改成費用清單的 `LedgerOrder.fixture`，並需要 1.1 的共用成員；`01-fee-prep-refactor` 的合併改寫與 `02-fee-items-and-lookups` 的基準金額函式與合成純函式已完成) 負責：`haiku-max-implementer` 實作，主對話建置與測試。依 design「合併訂單的費用規則」，讓 spec「Merged draft prefill rules」的合併結果部分成立：`LedgerOrder.merged(with:now:isCardless:)` 改成依名稱對齊費用 (取代以收款加權的三個費率)；以主訂單為優先；固定金額相加；比例依各自的基準金額加權平均，並以 1.1 的夾限限制在 0 至 1；兩邊基準金額都是 0 時取主訂單的數值；兩邊算法、基準或尾數處理不同時，各自以自己訂單的基準算出金額，再呼叫 `02-fee-items-and-lookups` 的「由兩筆已算出的金額組成固定金額」小函式；合併後的付款方式即使不被主訂單的訂單來源接受，也照原樣保留。表單層的預填與存檔由 3.1 負責。先寫 `LedgerOrderMergeTests` 的新案例，重現規格「fee entry merge」範例表 (每列各自是一次合併)。驗證：實作者交回前 `swiftc -parse`；主對話跑 `LedgerOrderMergeTests`、`OrdersFeatureMergePrefillTests`、`OrderEditFeatureMergeTests` 0 失敗。
- [x] 2.3 [after: 2.1] (原 5.2；真依賴：需要 2.1 的明細與圈狀圖識別；與 2.2 檔案互斥，可平行) 負責：`haiku-max-implementer` 實作，主對話建置與測試。依 design「成本圖表逐項顯示費用並沿用各頁既有配色」與「圈狀圖以獨立識別區分區塊」，讓 spec「Cost breakdowns show every fee item as its own segment」的分析頁部分與 spec「Semantic and system colors are obtained through system APIs」的配色範例成立：`InsightsStats` 的成本組成改從 `OrderSummary` 的明細彙總，加上來源國當地運費 (indigo)；費用依名稱跨訂單加總、各自一塊，依名稱排序並輪流用 orange、pink、yellow，零值省略；各區塊加總等於總成本；不需要讀主檔目錄。`InsightsCostSegment` 的標題區分 catalog key 與使用者資料 (費用項目名稱以 verbatim 呈現)；`InsightsFeature.State.CostSlice` 的識別改用明細的種類導出的值，不再用 `label.key`；`costDonutSlices(_:locale:)` 的使用處 (`InsightsView`、`InsightsCostStructureCard` 的 Preview) 隨之調整；`Tone` 補 indigo、pink、yellow，`InsightsCostStructureCard.color(for:)` 補對應分支。先寫 `InsightsStatsBreakdownTests` 的新案例，重現規格「Insights segments add up to the total cost」。驗證：實作者交回前 `swiftc -parse`；主對話跑 `InsightsStatsBreakdownTests`、`InsightsAttributionTests`、`InsightsFeatureDisplayTests` 0 失敗；`SnapshotInsightsTests` 差異確認後重錄。

## 3. 訂單編輯畫面

- [x] 3.1 [after: 2.2] (原 6.1；同檔：與 2.2 都改 `OrdersFeatureMergePrefillTests`、`OrderEditFeatureMergeTests`；帶入規則與主檔目錄由 `02-fee-items-and-lookups` 提供) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依 design「費用來源標記與兩區顯示」、「帶入與切換規則」、「費用項目依名稱排序」、「訂單編輯與報價共用的費用操作」與「03 結束時舊欄位的過渡狀態」，讓 spec「The order editor groups fee entries by origin」、「The order editor receives its option lists when it is created」、「Fee rate percentages keep the value the user entered」、「Fees are brought in from the order source, the payment method combination, and new-order items」的新訂單帶入，以及 spec「Merged draft prefill rules」的表單部分成立：
  - `OrderEditOptions` 帶入費用項目與訂單來源設定，所有入口共用 `OrdersFeature.State.makeEditOptions(now:calendar:)`；`OrderEditPickersFeature.State` 補齊選項時要傳遞這兩個欄位 (現行以列舉欄位重建選項，新欄位有預設值時會被靜默丟掉)。
  - `OrderDraft` 新增 `feeEntries`：新訂單呼叫 `OrderFeeEntryResolver.newOrderEntries(feeItems:)` 帶入自動帶入的項目，既有訂單與合併沿用訂單值；合併確認開啟的表單帶入合併後的費用清單，可編輯、可存。
  - 手續費區顯示訂單來源與付款方式帶入的費用；新增其他成本區。
  - 每一筆可以改數值、滑動刪除；其他成本區可以從主檔挑選尚未加入的項目 (1.1 的可加入清單)。
  - 比例以百分比輸入：`OrderEditFeature.State` 的三個固定費率百分比屬性 (`cardFeeRatePercentage` 等) 與私有的 `writeFeeRate(_:percentage:)` 改成逐筆費用的百分比讀寫，換算呼叫 1.1 的共用成員。
  - 依 design「03 結束時舊欄位的過渡狀態」移除 `OrderDraft` 的三個費率欄位與 `OrderEditFeature.State.Field` 的三個費率 case；`OrderDraft+WriteResult.swift` 的 `makeOrder` 兩個分支都寫入 `feeEntries`，只對比例項目以 1.1 的夾限限制在 0 至 1、固定金額不夾限，新訂單的舊費率寫 0、既有訂單沿用原值。
  - 儲存時寫入 `LedgerOrder.feeEntries`；改數值會讓編輯器變成 dirty。
  - 依 design「貨到付款旗標仍在但不再影響獲利」，刪除 `OrderEditCostSection` 在貨到付款時顯示的運費說明 (`sectionFooter`)；`orders.edit.message.cashDeliveryReceived` 不再使用，列在回報裡由主對話刪除。
  
  費用列依 design「費用列以名稱定位」以 `row` 系列 identifier 加費用名稱定位 (常數由主對話寫入)；舊的三個費率欄 identifier 常數保留到 5.2。先寫或改 `OrderEditFeatureFeeEntriesTests`、`OrderDraftTests`、`OrderEditFeatureFeeRatePercentTests`、`OrderEditOptionsTests`、`OrderEditPickersFeatureTests`、`RootFeatureNewOrderOptionsTests`、`OrdersFeatureMergePrefillTests`。驗證：實作者交回前 `swiftc -parse`；主對話跑這些類別、`OrderEditFeature*Tests`、`AccessibilityIdentifierScanTests`、`LocalizationCatalogTests` 0 失敗；`SnapshotOrderEditSectionsTests` 差異確認後重錄。
- [x] 3.2 [after: 3.1] (原 6.2；同檔：`OrderEditFeature.swift`、`OrderEditPickerDestination.swift`、`OrderEditPickersFeature.swift`) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依 design「帶入與切換規則」、「選擇器新增完成後整份採用主檔目錄」與「付款方式被清空時要重選才能存」，讓 spec「Payment method selection depends on the order source」、「Changing the order source keeps a payment method the new source accepts」、「Fees are brought in from the order source, the payment method combination, and new-order items」與「The order editor refuses to save until the required fields are filled」在編輯畫面成立：
  - 沒選訂單來源時，付款方式列無法點選；選擇器只列出該來源接受的付款方式。
  - `OrderEditFeature.State` 提供單一的「選訂單來源」與「選付款方式」方法，呼叫 `OrderFeeEntryResolver.selectingOrderSource(_:entries:paymentMethod:feeItems:orderSources:)` 與 `selectingPaymentMethod(_:entries:orderSource:feeItems:orderSources:)` 更新付款方式與費用；選擇器選取 (`applyPickerSelection`) 與新增完成 (`applyAddedOption`) 都經這兩個方法，resolver 只在這裡呼叫。付款方式被清空時顯示「請選擇」。
  - 在選擇器新增付款方式時，同時寫入主檔與目前訂單來源的接受清單；名稱已存在時只加入接受清單，不改既有旗標；訂單的訂單來源已從主檔刪除時，一併重建它的記錄。三件事只呼叫一次 `02-fee-items-and-lookups` 的單一寫入 `LookupService.addAcceptedPaymentMethod`，不分次呼叫 (`LookupAdditionRequest` 帶上訂單來源名稱，經 `OrdersPresentationFeature`、`OrdersFeature`、`RootFeature`、`MoreFeature`、`LookupCatalogFeature` 寫入；`RootFeature`、`MoreFeature` 只原樣轉送)。
  - 新增完成時，由 `OrdersFeature` 以它讀到的主檔目錄整份替換編輯器選項中由主檔衍生的部分 (付款方式與旗標、訂單來源設定、費用項目)，草稿已使用值照常補齊；`OrderEditOptions.applyAddition` 不再自行重做寫入規則 (覆寫旗標、加入接受清單)。
  - 訂單來源變更清空付款方式後，在重新選擇付款方式之前不能存檔 (`canSave` 為 false，其他路徑的存檔請求也不寫入)。
  - 既有訂單的組合沒有設定時，照原樣顯示。
  
  先寫 `OrderEditFeaturePaymentMethodTests`、`OrdersFeatureOptionWritesTests`、`OrderEditOptionsTests` 與 `LookupCatalogFeatureAdditionsTests` 的新案例，含「既有名稱、不同旗標」新增完成後主檔與編輯器的 `selectedPaymentMethodFlags` 都維持主檔旗標、「新增訂單來源後付款方式依規則清空並移除付款方式的費用」、「新增付款方式後費用換成新組合」、「換到不接受的來源後不能存檔，重選後可以存」，以及「刪除訂單來源接受的付款方式後，不重啟即從選擇器消失」。驗證：實作者交回前 `swiftc -parse`；主對話跑這些類別、`OrderEditFeature*Tests`、`OrderEditPickersFeatureTests`、`OrdersPresentationFeature*Tests`、`LocalizationCatalogTests` 0 失敗。

## 4. 報價試算

- [x] 4.1 [after: 1.1] (原 7.1；真依賴：需要 1.1 的 `OrderSummary` 新建構與共用成員；`02-fee-items-and-lookups` 的費用函式與主檔目錄已完成) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依 design「報價建議售價以抽成比例扣除分母」、「OrderSummary 的形狀與共用入口」、「報價唯讀主檔目錄」、「報價計算寫在 QuoteFeature.State」與「報價的初始費用在建立時帶入」，讓下列 spec 的狀態與計算成立：「The target margin input means gross margin, and the suggested price follows from it」、「A target margin that leaves no share for cost yields no price」(取代已移除的「A target margin at or above one hundred percent yields no price」)、「Quote fees come from the order source and payment method」。內容包括：
  - 小計、可用比例與無條件進位到 10 元的建議售價寫成 `QuoteFeature.State` 的 computed property 或 private 方法；預估獲利、毛利與拆解卡的逐筆金額，以建議售價當收款建立 1.1 的 `OrderSummary` 新建構後讀取，不在報價另寫一份總成本公式；不新增 `Features/Quote/Domain/`。
  - `QuoteFeature` 以 `@SharedReader(.lookupCatalog)` 唯讀主檔；既有的 `domesticShipping` (來源國當地運費) 先改名為 `foreignDomesticShipping`，再新增國內運費 (TWD)、訂單來源、付款方式與費用清單狀態，移除三個固定費率 (`cardFeePercent`、`paymentFeePercent`、`platformFeePercent`)；帶入規則呼叫 `OrderFeeEntryResolver` 的三個函式，費用操作呼叫 1.1 的共用成員。初始費用在 `QuoteFeature.State` 建立時由主檔帶入，不改 `MoreFeature`。`QuoteFeature.State` 必須維持 `Sendable`，加上 `@SharedReader` 後建置不過時停下回報，不移除 `Sendable`。
  
  先改 `QuoteFeatureTests` 並新增 `QuoteFeaturePricingTests` (經 `QuoteFeature.State` 驗證)，重現規格「suggested price by target margin」範例表、小計 1205 → 1950 情境與 93% 上限情境，並加一條「以建議售價當收款時，`OrderSummary` 的毛利等於報價顯示的毛利」。驗證：實作者交回前 `swiftc -parse`；主對話跑這兩個類別、`QuoteFeatureDisplayTests` 與 `ServiceOwnershipScanTests` (`01-fee-prep-refactor` 改成的正向規則涵蓋報價唯讀) 0 失敗。
- [x] 4.2 [after: 4.1] (原 7.2；同檔：`QuoteFeature.swift` 與報價畫面) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。讓 spec「Quote fees come from the order source and payment method」、「Numeric fields clear their text when focus arrives」、「Numeric entry keeps its parsing and write-back behavior」與「Percentages in localized text are formatted in code」在報價畫面成立：
  - 輸入卡新增國內運費欄位、訂單來源與付款方式選擇器 (沒選來源時，付款方式無法點選)。
  - 輸入卡新增費用清單：可以改數值、刪除、從主檔加入；比例欄改為兩位小數。選擇器不提供新增。
  - 拆解卡逐項列出費用。
  - 可用比例小於或等於 0 時顯示「目標毛利加上抽成比例必須低於 100% 才能計算建議售價。」：新 key 的值以位置參數帶入百分比，沿用 `QuoteFeature.State.targetMarginLimitMessage(locale:)` 以 `percentUpToOneFractionDigit(locale:)` 格式化 100%，翻譯值不寫死百分比；不再使用的舊 key 列在回報裡。
  - 新字串與 identifier 列在回報裡，由主對話寫入。
  
  驗證：實作者交回前 `swiftc -parse`；主對話跑 `QuoteFeature*Tests`、`AccessibilityIdentifierScanTests`、`LocalizationCatalogTests` 0 失敗；`SnapshotToolsTests` 差異確認後重錄。

## 5. UI 測試

- [x] 5.1 [after: 2.3] (原 9.1 的既有測試改寫；真依賴：需要 2.1 的新公式與 2.3 的分析頁組成) 負責：`haiku-max-implementer` 實作，主對話執行 UI 測試。依 design「既有 UI 測試的改寫與新行為的 UI 驗收」與「貨到付款旗標仍在但不再影響獲利」，讓既有 UI 測試符合 spec「Total cost includes every shipping amount and every fee entry」、「The order detail content uses one arrangement in both layouts」與「Payment method editing via the editor sheet」：
  - `OrderDetailUITests` 的貨到付款回溯測試 (`testLaunch_補勾貨到付款後重啟_獲利持久化為五百一十元`) 改成「清除無卡旗標後重啟，獲利持久化」：`paymentMethodCorrection` 種子的訂單改用 `無卡` 並帶無卡折抵 (`BLUITestSeedOrders.swift`、`BLUITestSeedOrderValues.makeOrder` 的無卡參數)，`LaunchOptions` 與 `BLUITestSeedProfile.swift` 的種子描述同步；改寫後的測試方法依 design「排在 kit 測試對齊之前時，改到的檔整檔對齊的範圍」算新寫。
  - `OrderDetailUITests.testDetailSelectionChanged_完整資料訂單_摘要卡顯示營收成本與獲利` 的預期值依新公式改成 spec 範例的 `$9,425`、`+$2,375` (以實際顯示確認捨入；不符時回報，由主對話改 spec)。
  - `InsightsUITests`、`DashboardLayoutUITests` 等依種子獲利、毛利率或成本斷言的測試，預期值依新公式重算並寫字面值。派工前主對話以 grep 靜態盤點 UI 測試中依種子獲利、毛利率、成本斷言的字面值，把類別與案例寫進派工單；不另跑完整 UI 回歸 (`apps/ios/CLAUDE.md`「完整 UI 主回歸只在 change 的最終驗收跑一次」)。
  
  驗證：實作者交回前 `swiftc -parse`；主對話在 iPhone 17 (iOS 27.2) 與 iPad Air 11-inch (M4) 跑盤點點名的 UI 類別 0 失敗，且實際執行數大於 0。
- [x] 5.2 [after: 3.2] (原 9.1 的訂單編輯部分；真依賴：需要 3.x 的畫面與 `02-fee-items-and-lookups` 的種子資料) 負責：`sonnet-xhigh-implementer` 實作，主對話執行 UI 測試。依 design「既有 UI 測試的改寫與新行為的 UI 驗收」與「費用列以名稱定位」，以 UI Automation 實測 spec「Payment method selection depends on the order source」、「The order editor groups fee entries by origin」與「Changing the order source keeps a payment method the new source accepts」：
  - `OrderEditScreen` 補費用列 (以 `row` 系列 identifier 加費用名稱定位) 與付款方式列狀態的方法。
  - 依 design「排在 kit 測試對齊之前時，改到的檔整檔對齊的範圍」，新測試用到的種子名稱 (`蝦皮`、`官方網站`、`Instagram`、`信用卡`、`包材費`、`平台手續費` 等) 宣告在 `apps/ios/BuyLedgerUITests/Support/` 的種子主題命名空間，使用處引用；實作者在回報裡列出需要的名稱，由主對話寫入 (與 5.3 共用)。
  - 新增 UI 測試，驗證五件事：選 `蝦皮` 後帶入平台手續費；選 `信用卡` 後帶入金流手續費；換到 `官方網站` 時付款方式保留並改用它的金流手續費；換到 `Instagram` 時付款方式清空、顯示「請選擇」且不能存檔；在其他成本區加入 `包材費`。
  - 更新 `OrderEditInputFocusUITests` 中操作刷卡費率欄的案例 (含 `testFocusFromLeft_刷卡費率零值輸入_即時取代`、`testFocusFromLeft_刷卡費率未輸入即失焦_還原原值` 與其他操作 `cardFeeRateField` 的案例)：零值案例改用從其他成本區加入、預設值為 0 的 `平台手續費` 費用列 (spec 範例的起始值 0.00)，其他案例改用對應的費用列，讓費用欄符合 spec「Numeric fields clear their text when focus arrives」與「Numeric entry keeps its parsing and write-back behavior」。
  - 訂單編輯三個費率欄的 identifier 常數不再使用後，列在回報裡由主對話刪除 (`paymentMethodCashOnDeliveryToggle` 留到 `04-remove-legacy-fee-fields`)。
  
  驗證：實作者交回前 `swiftc -parse`；主對話在兩台模擬器跑新增的類別與 `OrderEditInputFocusUITests`、`OrderEditKeyboardDismissUITests` 0 失敗，且實際執行數大於 0；`AccessibilityIdentifierScanTests` 0 失敗。
- [x] 5.3 [after: 4.2] (原 9.2；真依賴：需要 4.x 的報價畫面與 `02-fee-items-and-lookups` 的種子資料) 負責：`haiku-max-implementer` 實作，主對話執行 UI 測試。依 design「既有 UI 測試的改寫與新行為的 UI 驗收」與「費用列以名稱定位」，以 UI Automation 實測 spec「Quote fees come from the order source and payment method」與「A target margin that leaves no share for cost yields no price」：
  - `QuoteScreen` 補國內運費、訂單來源、付款方式與費用列 (以 `row` 系列 identifier 加費用名稱定位) 的方法。
  - 新增 UI 測試，驗證選 `蝦皮` 與 `信用卡` 後帶入平台手續費與金流手續費並顯示建議售價 (種子名稱引用與 5.2 共用的種子主題命名空間，需要的名稱列在回報裡由主對話寫入)；目標毛利達到上限時顯示說明、不顯示數字。
  - 更新 `QuoteInputFocusUITests`：操作刷卡費率欄的案例改用報價的比例費用列，零值案例改用 `.lookupsOnly` 種子並加入預設值為 0 的費用項目 (`.empty` 種子沒有主檔，沒有費用列可操作)；以 `$30` 等建議售價斷言、不需要費用列的案例維持 `.empty`，預期值依新公式重算並寫字面值。報價三個費率欄的 identifier 常數不再使用後，列在回報裡由主對話刪除。
  
  驗證：實作者交回前 `swiftc -parse`；主對話在兩台模擬器跑新增的類別與 `QuoteInputFocusUITests` 0 失敗，且實際執行數大於 0；`AccessibilityIdentifierScanTests` 0 失敗。

## 6. 文件、回歸與審查

- [x] 6.1 [after: 5.1, 5.2, 5.3] (原 9.3 的公式部分；真依賴：文件要描述完成後的現況) 負責：`haiku-max-implementer` 整理改寫文字，主對話寫入與審閱。依根目錄 `CLAUDE.md` 的文件同步鐵則逐列比對 `git status --short`：`apps/ios/CLAUDE.md`、`.claude/rules/` 中描述訂單公式、運費計入條件、報價算法、成本圖表配色或選擇器新增回程的內容改寫成現況 (中文描述如貨到付款運費的計入規則 grep 抓不到，要逐段人工比對)；`apps/ios/README.md` 的專案結構若受影響則同步 (本 change 不新增資料夾)。主對話另外：
  - 依 design「OrderFeeEntryResolver 的三個成員留在共用命名空間」grep 三個成員的正式呼叫型別：只剩一個呼叫型別的寫回該型別，沒有呼叫端的連同對應測試刪除。
  - 依 design「訂單編輯與報價共用的費用操作」反向清點：`Features/Orders` 與 `Features/Quote` 沒有各自一份同義的百分比換算、改數值、可加入清單或比例夾限。
  - 依 design「03 結束時舊欄位的過渡狀態」grep 正式程式碼 (含 `App/Testing/Seed/` 與 Preview 資料) 的 `LedgerOrder(` 建構點，記錄哪些明確傳入費用清單，沒傳的列為 04 的工作。
  - 清點 `Localizable.xcstrings`：前面任務回報「最後一處使用已移除」的 key (例如 `orders.detail.label.cardFee`、`platformFee`、`paymentProcessingFee`、`orders.edit.message.cashDeliveryReceived` 與報價上限的舊 key) 逐一 grep 確認沒有引用後刪除。
  
  驗證：主對話逐段比對後逐列記錄「有影響，已同步」或「確認無文件影響」；三項清點結果記進本任務紀錄；`LocalizationCatalogTests` 0 失敗。
- [x] 6.2 [after: 6.1] (真依賴：回歸要在所有改動完成後) 負責：主對話。完整回歸：iPhone 17 (iOS 27.2) 跑完整單元測試；iPhone 17 與 iPad Air 11-inch (M4) 跑完整 UI 測試 (本 change 唯一一次完整 UI 主回歸)；以 build-and-run 到實機 (iPhone 12) 目視訂單詳情的成本圈狀圖、分析頁的成本組成與報價畫面。驗證：各回歸 0 失敗，實機目視結果與截圖說明記進本 change 的驗證紀錄。
- [x] 6.3 [after: 6.2] (真依賴：審查要看最終 diff) 負責：「角色」中的兩位審查者唯讀審查 (一位審正確性並逐檔逐條做 style 閘門，一位審架構)，主對話同時審查並合併取捨。驗證：審查結論與處理方式記進驗證紀錄，修正後重跑受影響的測試 0 失敗；審查前後比對 `git status --short` 與檔案雜湊，確認審查者沒有改檔。

## 2026-12-15 重新編號

依規劃審查新增前置任務 1.1，原任務重新編號 (都尚未開始)：原 1.1 → 2.1、原 1.3 → 2.2、原 1.2 → 2.3 (只依賴 2.1，與 2.2 平行)、原 2.x → 3.x、原 3.x → 4.x、原 4.x → 5.x、原 5.x → 6.x。

## 驗證紀錄

- **2.1、4.1 (2026-12-15)**：iPhone 17 (iOS 27.2) 完整單元測試 2,423 條，2,415 通過、4 失敗、1 略過；`LocalizationCatalogTests`、`AccessibilityIdentifierScanTests`、`QuoteFeature*Tests`、`ServiceOwnershipScanTests` 都通過。
  - 4 條失敗都不屬這兩個任務：`SnapshotToolsTests` 3 條是報價畫面在 4.2 前的過渡狀態，由 4.2 確認後重錄；`insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊` 在 iOS 27.2 下 12 個月份軸標全部疊字，屬真回歸，實機也重現，保留舊基準圖。使用者 2026-12-16 決定動態字級只支援到 AX3 (約 235%)，AX5 測試改到 AX3 與走勢卡的確認在本 change 之後另開 change 處理 (GitHub issue #19)，本 change 收尾時這條仍會失敗。
  - 重錄 20 張 snapshot (`SnapshotDashboardTests` 5、`SnapshotInsightsTests` 5、`SnapshotOrderDetailTests` 5、`SnapshotOrdersTests` 4、`SnapshotOrdersBaselineTests` 1)，主對話逐張比對：差異只來自新公式 (運費一律計入、刷卡費改以國外刷卡支付金額計算)、逐項費用圖表與「費用合計」標籤，各頁淨獲利一致。
- **2.1 審查後主對話代定**：圈狀圖無障礙描述的類別值改回顯示名稱，配色仍以識別值區分 (Apple Accessibility「Representing chart data as an audio graph」：類別值是 VoiceOver 念出的文字)；`AXDataPointValue.category` 在 Swift 不公開，測試改驗類別軸順序與資料點標籤。
- **2.1 主對話修正**：
  - 測試內七個訂單複製 helper 漏抄 `feeEntries`，同一根因一起補上。
  - `LookupServicePaymentMethodSelectionTests` 的「獲利不變」案例，Given 改成不帶無卡金額，讓獲利只反映貨到付款旗標的影響。
  - 費用色調輪替陣列寫出 `Tone.` 前綴，避開 `DesignSystemSourceScanTests` 把前置點色調名稱當成系統色的誤判。
  - 刪除不再使用的 `orders.detail.label.cardFee`、`orders.detail.label.platformFee`、`orders.detail.label.paymentProcessingFee`，`orders.detail.label.fees` 改為「費用合計」／「Fee total」。
- **4.1**：主對話補改 `MoreFeatureTests` 報價重設測試的欄位改名 (不在派工清單內，屬機械改名)。實作者回報先寫實作再寫測試，新測試沒有在舊程式上實際失敗過，RED 原因只是推論。
- 27.2 重錄的快照裁決 (使用者 2026-12-16，主對話提問)：只因離屏渲染改變的 57 張新基準圖接受 (實機確認導覽列下的空白與白色工具列圖示只出現在離屏快照)，`.claude/rules/ios-unit-tests.md` 與三處測試註解已同步；`orderFilterSheet_已收單展開含長名稱_符合基準圖` 改為 393×1000 讓長名稱列入鏡，2.2 至 4.2 收尾時已重錄並目視長名稱列完整；匯率頁時間戳跟隨系統格式 (1/1 8:00)。

- **2.2、2.3、4.2 (2026-12-16)**：iPhone 17 (iOS 27.2) 完整單元測試 2,461 條，2,456 通過、1 失敗、1 略過；唯一失敗是已知的 `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊` (issue #19)。
  - 三位實作者都先寫實作再寫測試，沒看過新測試失敗。主對話補做變異驗證：暫時把費用合併改成只回主訂單費用、分析頁成本組成退回單一「費用合計」且去掉來源國當地運費、報價的付款方式改成恆可選擇、拆解明細改成空陣列、刪除費用不清焦點、選定訂單來源不關閉選擇器、零價格回傳 `marginTooHigh`、付款方式反向排序；跑含新測試的五個類別共 88 條，20 條轉紅，每個變異點都至少有一條新測試抓到，還原後以檔案雜湊確認與變異前一致。
  - 重錄 9 張 snapshot (`SnapshotInsightsTests` 5、`SnapshotToolsTests` 3、`SnapshotOrdersBaselineTests` 1)，另有 4.2 新增的 3 張；主對話逐張目視：分析頁的費用逐項列出 (平台手續費、刷卡手續費) 且總成本不變，報價頁新增國內運費列與費用卡、拆解逐項列出並有總成本。
- **2.2 主對話修正**：刪除 `LedgerOrderMergeTests` 內 7 行指向「Fee rates use the charged-amount weighted average」的情境註記 (03 的 MODIFIED 需求已取代該情境，舊費率測試本身留到 04)。依規格字面，算法相同但基準不同的固定金額費用也會轉成不處理尾數的固定金額，主對話接受。
- **2.3 主對話修正**：`InsightsStats` 的初始化只把歸屬後訂單轉成 `OrderSummary` 一次，成本區塊與總成本共用；費用排序改寫成 `$0`／`$1`。零值費用不佔用輪流色調，與 2.1 一致。
- **4.2 主對話代定與修正**：
  - 費用卡獨立於商品資訊卡之下；可用比例用盡時成本拆解卡只顯示說明；商品價格為零時 hero 不顯示估算 (`HeroMessage.noEstimate`)。
  - 補寫識別碼 (`BLAccessibilityID.Quote` 的國內運費欄、訂單來源列、付款方式列、新增費用鈕與四個依名稱或明細產生的識別碼) 與 9 個 catalog key (國內運費英文為 Domestic Shipping)，刪除 `quote.calculator.message.targetMarginLimitNotice`，改用 `availableShareLimitNotice`。
  - 輔助字級下選擇列的灰底只包住文字，改為填滿整列後重錄兩張輔助字級快照；付款方式排序改寫成 `$0`／`$1`。
  - 新測試的最大字級用 AX3 (使用者 2026-12-16 定的上限)，既有的 AX5 報價快照不動。
- **3.1、5.1、5.3 (2026-12-16)**：iPhone 17 (iOS 27.2) 完整單元測試 2,488 條，2,483 通過、1 失敗、1 略過；唯一失敗是已知的 `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊` (issue #19)。
  - 三位實作者都先寫實作再寫測試。主對話補做 3.1 的變異驗證：費用分區改成全部列在手續費區、加入的費用來源改成訂單來源、百分比改為直接除以 100、刪除費用不清焦點、存檔不夾限、新訂單不帶入費用、選擇器補齊選項時丟掉費用項目與訂單來源設定、建立選項時不帶入這兩個欄位；跑九個類別 60 條，18 條轉紅，每個變異點都至少有一條抓到，還原後以檔案雜湊確認一致。
  - 重錄 `SnapshotOrderEditSectionsTests` 的手續費區 (改拍 BL-2604-016，只剩訂單來源帶入的平台手續費)，新增其他成本區 1 張；主對話目視兩張內容完整。
  - UI 測試：兩台先跑 `OrderEditKeyboardDismissUITests` 通過；`OrderDetailUITests`、`DashboardLayoutUITests`、`InsightsUITests`、`InsightsLayoutUITests`、`QuoteUITests`、`QuoteFeesUITests`、`QuoteInputFocusUITests` 加冒煙 `RootNavigationLaunchUITests`、`RootNavigationOrientationUITests`，iPhone 17 執行 25 條 (略過 1 條只適用 regular 版面的側邊欄測試)，iPad Air 11-inch (M4) 25 條全部通過。
- **3.1 主對話補寫**：識別碼 (`BLAccessibilityID.OrderEdit` 的其他成本新增鈕與依名稱產生的費用列、數值欄、刪除鈕) 與 3 個 catalog key，刪除 5 個不再使用的 key (`orders.edit.message.cashDeliveryReceived`、`orders.edit.label.fees`、`cardFee`、`platformFee`、`paymentProcessingFee`)。
- **3.1 實作者代定 (sonnet-xhigh-implementer)**：沒有訂單來源或付款方式帶入的費用時不顯示手續費區；刪除用向左滑動；固定金額欄最多兩位小數。
- **5.1 主對話代定與補寫**：`revenueAttribution` 種子的合併結果運費改成兩筆來源的逐欄加總 (國內 120、國際 560)，依 spec「order-merge」合併後運費逐欄加總，讓分析頁類別與開團合計等於總覽；總覽成本與毛利率改為 11,845、34.2%，分析頁 6,155、3,570、2,585。補寫無卡開關的識別碼並掛到付款方式編輯表單。回溯種子另帶無卡補款 30 是實作者選定 (haiku-max-implementer)，讓折抵與補款歸零都被驗到。
- **5.3 主對話補寫**：可用比例用盡說明的識別碼 `Quote.marginLimitMessage` 掛在狀態橫幅的說明文字；刪除報價舊的三個費率欄識別碼。
- **費用數值欄的讀回修正 (主對話)**：iPhone 的 `testFocusFieldFromLeft_零值費用比例輸入_取代原值並恢復兩位小數` 失敗，輸入中的欄位顯示 5.00 而不是 5。根因是報價與訂單編輯的費用列，數值繫結讀的是列建立時的費用副本：`BLNumberField` 寫入後立即讀回，讀到舊值 0，畫面以新值重繪時被當成外部修改而重排文字。兩個 State 各加 `feeInputValue(named:)` 讀目前狀態，報價費用卡改由宿主傳入繫結，訂單編輯費用列改讀 store；補兩條單元測試，iPhone 重跑報價兩個 UI 類別 8 條通過。訂單編輯的同一情境由 5.2 改寫的 `OrderEditInputFocusUITests` 驗證。
- **3.2 (2026-12-16)**：iPhone 17 (iOS 27.2) 完整單元測試 2,520 條，2,515 通過、1 失敗、1 略過；唯一失敗是已知的 `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊` (issue #19)。訂單編輯區段快照沒有差異。
  - 實作者先寫實作再寫測試。主對話補做變異驗證：付款方式列恆可點、選擇器列出主檔全部付款方式、換來源清空付款方式時不要求重選、`canSave` 不看重選要求、選付款方式不換費用、帶訂單來源的付款方式新增改走逐項新增、新增完成後不整份替換主檔衍生的選項、新增請求不帶訂單來源；跑六個類別 64 條，19 條轉紅，每個變異點都至少有一條抓到，還原後以檔案雜湊確認一致。
  - 主對話補寫 2 個 catalog key (`orders.edit.label.pleaseSelect`、`orders.edit.label.selectOrderSourceFirst`)；`RootFeatureLookupCatalogAdditionsTests` 的訂單來源列補上整份替換後的訂單來源設定。
  - 主對話修正：既有訂單有付款方式但沒有訂單來源時，付款方式列原本顯示「請先選擇訂單來源」蓋掉已存的值，改為有值就照原樣顯示，空白時才依能否點選顯示提示 (spec「An existing order whose payment method is not accepted by its order source SHALL be shown with its stored payment method」)。
  - 實作者代定 (sonnet-xhigh-implementer)：選擇器點選目前已選的訂單來源或付款方式時不重跑帶入規則，避免既有訂單被清空付款方式或覆蓋改過的費用；付款方式列空白時一律顯示「請選擇」(與報價一致)。
  - 留待 6.3 判斷：新增付款方式送出後、寫入完成前若改了訂單來源，完成時會以新的訂單來源選取並帶入費用 (請求以送出當下的來源寫入接受清單)。
  - 交 6.1：`.claude/rules/ios-data-layer.md` 與 `ios-navigation.md` 描述表單新增選項的回程，要補上付款方式帶訂單來源走 `addAcceptedPaymentMethod` 單一寫入、完成後由 `OrdersFeature` 以主檔目錄整份替換；`ios-data-layer.md` 提到 `OrderEditOptions.applyAddition` 的部分改寫成現況 (付款方式不再由它處理)。
  - 交 5.2：付款方式列在沒選訂單來源時停用，空白時文字改為「請先選擇訂單來源」或「請選擇」，先開付款方式選擇器的既有 UI 測試路徑要改。
- **5.2 (2026-12-16)**：iPhone 17 (iOS 27.2) 完整單元測試 2,521 條，2,516 通過、1 失敗、1 略過；唯一失敗是已知的 `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊` (issue #19)。`AccessibilityIdentifierScanTests`、`UITestConventionScanTests`、`TestSuiteIntegrityTests` 通過。
  - UI 測試範圍：新增的 `OrderEditFeesUITests`、`OrderEditPaymentMethodUITests`，改寫的 `OrderEditInputFocusUITests`、`OrderEditAddOptionUITests`，以及會經過訂單編輯表單或付款方式列的 `OrderEditKeyboardDismissUITests`、`OrderEditCreateUITests`、`OrderEditDirtyUITests`、`OrderEditDraftRotationUITests`、`OrderEditRenamedCategoryUITests`、`OrderEditRotationUITests`、`OptionPickerCurrencyUITests`、`OptionPickerInputFocusUITests`、`OrderDetailMoreMenuUITests`、`OrdersNavigationUITests`、`PhotoViewerUITests`、`RootNavigationLaunchUITests`，共 16 個類別。
  - iPhone 17 首輪 82 條，71 通過、7 失敗、4 略過。修正後重跑受影響的 12 個類別 73 條，70 通過、3 略過 (只適用 regular 版面)；其餘 4 個類別只開既有訂單，首輪已通過。
  - iPad Air 11-inch (M4) 16 個類別 82 條，78 通過、2 略過、2 失敗。失敗的是 `已有折抵時提高實付` 與 `已有折抵時輸入再刪空` 兩條，都在 10 分鐘上限被中止：付款方式編輯器輸入名稱後，App 的動畫完成通知一直沒有送達，之後每一步都等滿 60 秒。第一次單獨重跑改成在點「訂單」分頁時主執行緒忙碌超過 30 秒 (spindump 沒有取樣)；以 build-and-run 手動切換「訂單」分頁，CPU 隨即歸零；第二次單獨重跑兩條都通過 (174 秒、151 秒)，沒有超過 8 秒的停頓。主對話判定是模擬器環境不穩，不是本 change 的回歸。
  - 報價就緒判定改過之後，兩台都先跑 `OrderEditKeyboardDismissUITests` 通過，再跑 `QuoteUITests`、`QuoteFeesUITests`、`QuoteInputFocusUITests`、`RootNavigationMoreUITests`、`RootNavigationToolLoadUITests`：兩台都是 15 條通過、1 略過 (各略過一條不適用該版面的 `RootNavigationMoreUITests`)。iPhone 另重跑 `OptionPickerCurrencyUITests`，24 條通過。
- **5.2 首輪失敗的處理**：
  - 4 條失敗是「捲動後目標仍不可點：orderEdit.paymentRow」，都是新訂單從訂單來源選擇器返回後發生。主對話以暫時的探針 UI 測試確認：返回後鍵盤升起，客戶名稱持有焦點，蓋住了付款方式列。探針跑完已刪除。根因是返回時 `.task` 重跑，又把焦點放回客戶名稱。
    - 使用者 2026-12-16 決定在 03 修正產品 (主對話提問)：`OrderEditFeature.State` 新增 `hasAppliedInitialFocus`，新訂單只在第一次出現時自動聚焦。
    - 新增 `OrderEditFocusTests.task_空白訂單收起鍵盤後從選擇器返回_不重新聚焦`；`OrderEditFocusTests` 與 `OrderEditOptionsTests` 中既有的新訂單 `.task` 案例補上這個旗標的期望值。
    - design 新增「新訂單只在第一次出現時自動聚焦客戶名稱」。
    - 變異驗證：把守門改回 `state.focusedField == nil`，只有新案例轉紅；還原後以檔案雜湊確認一致。
  - 3 條是 `OptionPickerCurrencyUITests` 的英文報價案例，失敗訊息為「報價工具前景內容未就緒」。英文版面把建議售價卡推到分頁列後方，而狀態橫幅沒有出現。主對話把 `QuoteScreen.open()` 的就緒判定改看幣別選擇鈕，狀態橫幅仍可作為就緒條件。
- **5.2 主對話補寫**：
  - 種子常數：`LookupSeedFixture.cardlessPaymentMethod` (無卡)、`LookupSeedFixture.cardFeeItem` (刷卡手續費)、`OrdersSeedFixture.minimalOrderID` (UITEST-MIN-001)。
  - 刪除不再使用的 `OrderEdit.cardFeeRateField`、`platformFeeRateField`、`paymentFeeRateField`；grep 確認已沒有引用。
- **5.2 實作者代定 (sonnet-xhigh-implementer)**：
  - 種子裡沒有任何訂單來源接受無卡，因此三處選無卡的路徑改走選擇器的新增流程輸入「無卡」。名稱已存在，只會加進蝦皮的接受清單。
  - `tapPickerRow` 在表單捲離頂端時，先往上尋找目標。
  - 加了滑動刪除包材費的測試，兩台實測都通過。
  - 換訂單來源的案例改驗「刷卡手續費保留」，不驗 spec 範例的包材費；兩者適用同一規則 (來源為其他的項目保留)。
- **5.2 沒有 UI 覆蓋、由單元測試守的情境**：
  - `An unconfigured combination on an existing order is shown as stored` (`OrderEditFeaturePaymentMethodTests`)
  - `Entries appear in the section of their origin` (`OrderEditFeatureFeeEntriesTests`)
  - `A brought-in fee replaces a same-name entry` (`OrderFeeEntryResolverTests`、`OrderEditFeaturePaymentMethodTests`)
- **交 6.1**：新訂單的初始聚焦只套用一次 (`hasAppliedInitialFocus`)；若 `.claude/rules/` 有描述表單開啟時聚焦的內容，要同步補上。
- **6.1 (2026-12-16)**：文件同步由 `haiku-max-implementer` 草擬改寫文字，主對話逐段比對後寫入。
  - 有影響，已同步：
    - `apps/ios/README.md`：訂單編輯表單的區段數改為十個 (新增其他成本區段)。
    - `.claude/rules/ios-data-layer.md`：付款方式旗標正規化只剩折抵上限與對帳狀態清空兩條規則，貨到付款旗標已不影響運費；主檔條目補上「選擇器新增付款方式帶訂單來源時，主檔與接受清單在同一次寫入」。
    - `.claude/rules/ios-navigation.md`：表單新增選項完成後，主檔衍生的選項整份替換；`BLNumberField` 金額繫結的 getter 要讀目前狀態；`.task` 內一次性的自動聚焦以 State 旗標去重。
    - `.claude/rules/ios-ui-tests.md`：前景就緒判定選固定在畫面上方的元素。
  - 確認無文件影響：
    - 根目錄 `CLAUDE.md` 與 `README.md`、`apps/ios/CLAUDE.md`。
    - `.claude/rules/` 的 `ios-design-system.md`、`ios-accessibility-localization.md`、`ios-unit-tests.md`、`ios-integrations.md`、`ios-firebase-privacy.md`。
    - 訂單公式、報價算法與成本圖表配色，文件原本就沒有描述。
    - `ios-data-layer.md` 窮舉 switch 清單裡的 `OrderEditOptions.applyAddition` 仍成立：付款方式分支是空的，但 switch 仍然窮舉。
  - 主對話不採用的草稿項目：
    - 「既有訂單的空白付款方式保留原值」條目：`canSave` 的重選要求已由 `OrderEditFeaturePaymentMethodTests` 守住，3.2 的變異驗證抓得到。
    - 貨到付款旗標的過渡狀態：04 會移除，寫進文件會過期。
    - 圈狀圖朗讀取 label 的說明：程式碼註解已寫明。
  - 三項清點 (主對話)：
    - `OrderFeeEntryResolver` 的三個成員 (`newOrderEntries`、`selectingOrderSource`、`selectingPaymentMethod`) 都有兩個呼叫型別：報價的 `QuoteFeature.State`，以及訂單的 `OrderDraft` 或 `OrderEditFeature.State`。三者維持在共用命名空間，測試不刪。
    - 共用費用操作反向清點：以下六個成員在訂單編輯 (`OrderEditFeature`、`OrderDraft+WriteResult`) 與報價 (`QuoteFeature`) 都有呼叫，`Features/Orders` 與 `Features/Quote` 沒有同義的私有實作。
      - 成員：`ratePercentage`、`replacingValue(withPercentage:)`、`replacingValue(with:)`、`clampedToRateRange()`、`addableFeeItems`、`OrderFeeEntry.init(feeItem:value:origin:)`。
      - 報價的 `targetMarginPercent / 100` 與 `margin * 100` 換算的是目標毛利與毛利率，不是費用比例。
    - `LedgerOrder(` 建構點共 15 處，14 處明確傳入費用清單。沒傳的是 `OrderFilterPreviewFixtures.makeOrder` (預覽資料)，列為 04 的工作。
  - 字串目錄：
    - 前面任務回報不再使用的 key 都已在當時刪除。
    - 目錄 526 個 key 都還有程式引用。
    - `LocalizationCatalogTests` 在 5.2 的完整單元測試中通過，之後目錄沒有改動。
- **6.2 (2026-12-16)**：
  - 修正前的 iPhone 17 完整 UI 跑到 77 條 (0 失敗、3 略過) 時由主對話中止：6.3 的修正會改到多個 Page Object 與正式程式碼，改在最終程式碼上重跑。
  - 最終程式碼：iPhone 17 (iOS 27.2) 完整單元測試 2,537 條，2,535 通過、1 略過、1 失敗 (已知 issue #19)。
  - iPhone 17 先跑 `OrderEditKeyboardDismissUITests` 2 條通過，再跑完整 UI (排除 `LaunchPerformanceTests`) 289 條：231 通過、52 略過、6 失敗。52 條略過都是只適用 regular 版面或由 compact 對應測試覆蓋的案例。
    - 跑到約 230 條時主對話同時建置實機，磁碟寫滿 (ENOSPC)，實機建置失敗；主對話刪除 MobileBuildMCP 已完成的舊測試產物與今天以前的結果後重建，執行中的測試沒有中斷。
    - 6 條失敗與單獨重跑：鍵盤完成鈕可點判定失敗的 2 條 (`已有折抵時提高實付`、`無卡折抵改回實付以內`) 與 `RootNavigationContinuityUITests` 開團詳情未收款篩選 1 條，單獨重跑都通過。`OrdersUITests` 窄版關閉搜尋 3 條單獨重跑仍失敗：關閉搜尋後版面正常，但搜尋欄在 y = 168，搜尋前是 116。主對話以 HEAD `31ae714d` 的程式碼在同一台模擬器重跑，3 條一樣失敗，判定不是本 change 造成。使用者 2026-12-16 決定開 issue、本 change 之後處理 (主對話提問)：GitHub issue #20。
  - iPad Air 11-inch (M4) 先跑 `OrderEditKeyboardDismissUITests` 通過，完整 UI 跑到 44 條 (0 失敗、3 略過) 時中止。使用者 2026-12-16 決定 iPad 改跑受影響的類別 (使用者提問能否只跑改動到的測試，主對話建議：iPhone 已跑完整一輪，iPad 只差版面)：用到本 change 改過的 `OrderEditScreen`、`QuoteScreen`、`PaymentMethodEditorScreen`、`OrderDetailScreen` 或 `LookupSeedFixture` 的 17 個類別 (`MergeFlowUITests`、`OptionPickerCurrencyUITests`、`OrderDetailMoreMenuUITests`、`OrderDetailUITests`、`OrderEditAddOptionUITests`、`OrderEditCreateUITests`、`OrderEditFeesUITests`、`OrderEditInputFocusUITests`、`OrderEditPaymentMethodUITests`、`OrdersAdaptiveLayoutUITests`、`OrdersRegularColumnScopeUITests`、`QuoteFeesUITests`、`QuoteInputFocusUITests`、`QuoteUITests`、`RootNavigationContinuityUITests`、`RootNavigationMoreUITests`、`RootNavigationToolLoadUITests`)：先重跑 `OrderEditKeyboardDismissUITests` 2 條通過，17 個類別 101 條：96 通過、4 略過、1 失敗。失敗的 `testDismissNumericKeyboard_零值費用比例輸入小數_依格式捨入` 是鍵盤完成鈕可點判定失敗，單獨重跑通過。
  - 實機目視：以 build-and-run 裝到 iPhone 12 (iOS 26.7.3)，使用者 2026-12-16 親自目視訂單詳情的成本圈狀圖、分析頁的成本組成與報價畫面，回覆沒有問題；目視由使用者進行，主對話沒有另存截圖。
  - 本 change 收尾時仍失敗的都是既有問題，與本 change 無關：單元測試 `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊` (issue #19)、iPhone 的 `OrdersUITests` 窄版關閉搜尋 3 條 (issue #20)。
- **6.3 (2026-12-16)**：審查與 6.2 回歸並行 (主對話決定：審查開始時 diff 已定稿，修正改到的類別另行重跑)。第一輪四位審查者：`opus-xhigh-reviewer` 三位分審正式程式碼、單元測試、UI 測試與文件並逐檔逐條做 style 閘門，`fable-arch-reviewer` 審架構；主對話同時審查。審查前後比對 `git status --short` 與 228 個檔的雜湊，審查者沒有改檔。
  - 3.2 留下的時序缺口 (四位審查者與主對話一致判定要修)：新增付款方式送出後、寫入完成前改了訂單來源，完成時會在新來源下選取，並把 `shouldReselectPaymentMethod` 設回 false，繞過換來源後要重選付款方式的存檔條件。修法：`OrderEditFeature.State.applyAddedOption` 比對請求帶的訂單來源與草稿目前的來源，不同時只更新選項、不選取。
  - 主對話採用並修正的項目 (實作者：`sonnet-xhigh-implementer` 三位分別負責 Core 與訂單編輯、報價、UI 測試，`haiku-max-implementer` 負責單元測試整理；主對話直接改小項)：
    - 清單層級的費用操作收進 Core (架構審查；6.1 的反向清點只點了單筆費用的成員，清單層級的 `feeInputValue`、數值寫入分派、付款方式選項、加入費用項目在兩個 State 各一份)：新增 `OrderFeeEntry.inputValue`、`replacingInputValue(_:)`、`FeeBaseAmounts.amount(for:)`、`OrderFeeEntryResolver.acceptedPaymentMethodNames(of:orderSources:)`、`addingFeeItem(named:to:feeItems:)`，兩個 Feature 改呼叫；報價費用列的精度與單位改為對算法窮舉。
    - 合併的比例夾限改走 `clampedToRateRange()` (tasks 2.2 原文)，基準金額對照改用 `FeeBaseAmounts.amount(for:)`；補兩條合併規則的測試 (只有副訂單有的比例費用、算法相同但基準或尾數處理不同)。
    - 報價拆解卡的標題與配色移進 `QuoteFeature.State.breakdownItems` (style 閘門：畫面內的資料處理移出 View)，預估獲利文字的組字移進 `estimatedProfitMessage(profitTWD:marginPercent:locale:)`；報價 snapshot 逐像素相同。
    - 報價的三個選擇器與子層的幣別選擇器互斥：一方呈現中時另一方不呈現 (架構審查，`ios-navigation.md` 單一 destination 原則的最小防線)。
    - style 閘門：兩參數 closure 改具名、三處超過 100 字元未斷行、四處未達 100 卻拆行、空遵循 extension 改 `{}`、測試缺 `- Throws:`、成員間缺空行、Given 用 send 改設初始 State、When 送兩次、單一陣列引數未貼合、四段式測試名稱、名稱宣稱多於 Then、測試資料 helper 與 fixture 重疊、UI 測試種子字面值、UI 測試 `<Member>` 對不到 Action、Page Object 呼叫者在前的排序、無呼叫端的 Page Object 成員。
    - 測試正確性：兩處斷言 Given 本身的斷言改為讀回或刪除；UI 測試「平台手續費已移除」改為先確定上方的列在畫面內再斷言；Instagram 旅程補上存檔後重開表單確認來源與付款方式。
    - 註記：`order-editor-options` 的 `percentage entry` 範例在規格中移到「A two-decimal percentage is stored exactly」底下 (範例內容是輸入換算)；`OrderSaveGuardTests` 補兩個沿用情境的註記；`text-input-ergonomics` 沿用情境補到既有 UI 測試；刪掉三處只部分覆蓋的註記。
    - 文件：`ios-navigation.md` 寫明主檔衍生的三類由主檔整份替換、名稱型主檔仍由 `OrderEditOptions.applyAddition` 加入，並補新增付款方式比對訂單來源的規則；`ios-ui-tests.md` 修掉「等」的歧義。
  - 主對話不採用、記為觀察的項目：
    - 費用列只傳名稱與算法而不持有整筆費用 (架構審查)：讀回錯誤已由宿主傳入的繫結修正，本輪不改。
    - 分析頁固定成本改走 `costLines`、報價兩個費用篩選條件改由同一個判斷導出 (架構審查)：新增固定成本欄位或比例基準時再做。
    - 訂單編輯的 `selectPaymentMethod` 加空來源 guard (架構審查)：入口已由畫面停用，沒有來源時也存不了檔。
    - `costLines` 不合併同名費用、唯一性由寫入者維持 (架構審查)：之後出現匯入或同步等新的寫入來源時再決定由 `costLines` 合併或加守門測試。
    - 參數化測試資料 `ConversionExample.examples` 的宣告位置 (單元測試審查 nit)：沒有規範依據。
    - `OrderCalculationTests` 兩段手寫 `LedgerOrder(...)`：屬 06。
  - 給 04 的事項 (架構審查)：V18 對映規則在 `LedgerOrder+Samples.legacyFeeEntries`、`LedgerOrder+Fixture.derivedFeeEntries` 與 `BLUITestSeedOrderValues` 的內聯刷卡費各有一份，04 應刪除前兩個函式、讓樣本與種子直接寫費用清單；`LedgerOrder.merged` 仍以加權寫三個舊費率，`OrderDraft+WriteResult` 寫 0 與 `isCashOnDelivery: false`，`OrderEditPickerDestination` 仍傳 `isCashOnDelivery`。
  - 驗證 (修正後)：
    - iPhone 17 (iOS 27.2) 完整單元測試 2,537 條，2,535 通過、1 略過、1 失敗 (已知 issue #19)。
    - 時序防線與選擇器互斥的新測試：暫時拿掉防線後兩條都失敗，還原後雜湊一致。
    - iPhone 17 先跑 `OrderEditKeyboardDismissUITests` 2 條通過，再跑受影響的 10 個 UI 類別 (`OrderEditFeesUITests`、`OrderDetailUITests`、`QuoteFeesUITests`、`OrderEditInputFocusUITests`、`QuoteInputFocusUITests`、`OrderEditPaymentMethodUITests`、`QuoteUITests`、`OptionPickerCurrencyUITests`、`RootNavigationToolLoadUITests`、`OrderEditAddOptionUITests`) 66 條：65 通過，`testFocusChargedAmountFromLeft_零值輸入_即時取代且失焦保留` 因鍵盤完成鈕可點判定失敗 (Activation point invalid)，單獨重跑通過。
  - 第二輪審查 (`opus-xhigh-reviewer`，未參與實作，只審修正輪改到的成員)：沒有正確性缺陷；style 閘門指出三個 `throws` 測試缺 `- Throws:`、數處未達 100 字元卻拆行、`OrderEditScreen` 的 `revealPaymentField` (操作) 排在 `tapSave` (離開) 之後，主對話都已修正。審查前後雜湊一致。
    - 「未達 100 字元卻拆行」第一輪閘門沒有逐行檢查。主對話以腳本掃過本 change 所有 Swift 檔，需要整檔對齊的檔共 22 處合成一行；只改字面值的 `BLUITestSeedCampaigns` 與只有機械修改的 `RootFeatureTestSupport` 各 1 處依範圍規則不動。這些只改格式，主對話決定不再開第三輪審查。
    - Instagram 測試存檔後重開表單的時序 (審查者列為需實測)：表單在寫入回應前關閉，重開若早於寫入完成會讀到舊值。寫入是毫秒級、UI 操作是百毫秒級，且這張訂單換來源後費用不變，詳情頁沒有可等待的值；主對話決定維持現寫法。之後的回歸中，`OrderEditFeesUITests` 在 iPhone 17 完整 UI 與 iPad 受影響類別都通過。
    - 第二輪修正後的最終程式碼：iPhone 17 完整單元測試 (含 `UITestConventionScanTests`、`AccessibilityIdentifierScanTests`、`TestSuiteIntegrityTests`) 2,537 條，2,535 通過、1 略過、1 失敗 (已知 issue #19)；UI 結果見 6.2。
- **verify／review 修正輪 (2026-12-16 至 2026-12-17)**：14 個任務勾完後，使用者要求 `/spectra-verify` 與 `/spectra-review`，之後發 PR 前再跑 `/code-review high`。三次的發現由主對話核對後分成「修正」與「不修」，使用者 2026-12-16 回覆「全部修」(verify／review) 與逐項裁決 (code-review)。
  - `/spectra-verify`：沒有 Critical。主要缺口是規格情境沒有對應註記 (`spectra coverage` 60 個有註記、22 個缺)、`LocalizationCatalogTests` 的範例字串過時、目標毛利範例 92.9% 與整數輸入不符。另提醒：約 65 張 iOS 27.2 快照基準圖、`.claude/rules/ios-unit-tests.md` 與 `apps/ios/CLAUDE.md` 不在本 change 的追蹤範圍，提交時決定歸屬；6.2 原文寫 iPad 完整 UI，實際依使用者決定改跑受影響類別 (見 6.2 紀錄)。
  - `/spectra-review`：報價重選同一個訂單來源或付款方式會重設使用者改過的費用；固定金額可存成負數；目標毛利規格是 92.9% 但輸入只收整數；訂單編輯的比例欄與固定金額欄幾乎逐行重複，且 VoiceOver 不念費用名稱。
  - 使用者決定 (2026-12-16)：目標毛利範例改成 92% (UI 維持整數輸入)；以上全部修；6 個沒有測試的既有情境開 issue #21，03 之後補。
  - 修正 (實作者：`sonnet-xhigh-implementer` 三位分別負責報價與夾限、費用數值欄、情境註記，`haiku-max-implementer` 負責色調測試；主對話直接改規格與小項)：
    - 報價重選目前已選的來源或付款方式時不重新帶入，與訂單編輯一致。
    - `clampedToRateRange()` 改名為 `clampedToValidRange()`：比例夾在 0 至 1，固定金額不小於 0。2.x 原文「固定金額不夾限」是當時的範圍，行為已依此修正改變；`design.md` 的夾限描述同步改寫。
    - `OrderEditPercentField` 與 `OrderEditFeeAmountField` 合併成 `OrderEditFeeValueField`，由算法決定單位與小數位數，並以費用名稱當無障礙標籤；`ActionGroupingScanTests` 的檔案清單由主對話同步改名。
    - `quote-pricing-formula` 規格的 92.9% 改成 92%，報價測試預期改為建議售價 100,000、獲利 92,000、毛利 92%。
    - 沿用情境補註記 (逐條確認斷言能在 THEN 壞掉時失敗)，`LocalizationCatalogTests` 的範例字串改成規格現行文字。
    - 分析頁色調：實作者依主對話派工單把 `color(for:)` 放寬成 internal 並補單元測試。獨立審查指出這違反 kit「不為測試放寬存取層級」，kit 對這種情況沒有規定，使用者 2026-12-16 決定改回 private、改用快照：新增 `insightsCostStructureCard_七種色調_圓環與圖例依色盤顏色著色`，主對話目視七段顏色與規格表格逐列相符。
    - 獨立審查的三個 nit 由主對話修：兩條重選測試拿掉不相符的情境註記；`percentText(of:)` 的文件改寫成只比對數值；`OrderFeeEntryEditingTests` 改用 `OrderFeeEntry.fixture`。
  - `/code-review high` 的五項發現：
    - 來源帶入的費用被一路滑到底誤刪後，重選同一個來源帶不回來。使用者決定 (2026-12-16) 維持重選不重新帶入，改為費用列不允許滑到底刪除 (`allowsFullSwipe: false`)；誤刪後可切換來源再切回，或從其他成本加回。
    - 同名費用的識別字串會重複：寫入時已合成同名費用 (改名、合併、帶入都會合成)，同一張訂單不會出現同名費用，不是缺陷；`OrderSummary.costLines` 原本寫「同名費用各自一筆」的說明改寫成「同一張訂單的費用名稱不重複」。
    - 合併訂單保留來源不接受的付款方式：`order-merge` 規格明文要求保留，不改。
    - 手續費區的百分比說明在全是固定金額時也顯示，其他成本區有比例費用時沒有說明：改成兩區都只在至少一筆比例費用時顯示 (`sonnet-xhigh-implementer` 實作，命名 `shouldShowFeeSectionRateNotice`／`shouldShowOtherCostsRateNotice` 是實作者選定)；`orderEditOtherCostsSection` 快照因為多出說明而重錄，高度 220 改 260，主對話目視說明完整入鏡。
    - 報價畫面同時有兩個 `@Presents` (違反 `ios-navigation.md` 單一 destination)：幣別選擇併進 `QuoteFeature.Destination`，`QuoteRateFeature` 不再持有呈現狀態 (`sonnet-xhigh-implementer` 實作)。取代 6.3 記載的「三個選擇器與子層幣別選擇器互斥」的最小防線。行為差異：點幣別按鈕會收起鍵盤，與其他三個選擇器一致；四個選擇器任一個呈現中時，其他都不開啟。
  - 驗證：
    - 變異驗證：拿掉報價與訂單編輯的重選判斷、把兩區說明的判斷改成看整份費用清單，對應的 6 條測試轉紅；還原後雜湊一致。
    - iPhone 17 (iOS 27.2) 完整單元測試 2,550 條，2,548 通過、1 略過、1 失敗 (已知 issue #19)。
    - 兩台模擬器清除後先各跑 `OrderEditKeyboardDismissUITests` 2 條通過。最終程式碼的受影響 UI 類別 (`OrderEditFeesUITests`、`OrderEditInputFocusUITests`、`OrderEditPaymentMethodUITests`、`QuoteFeesUITests`、`QuoteInputFocusUITests`、`QuoteUITests`、`OptionPickerCurrencyUITests`、`RootNavigationToolLoadUITests`，加冒煙 `RootNavigationLaunchUITests`、`RootNavigationOrientationUITests`)：iPhone 17 與 iPad Air 11-inch (M4) 各 66 條，64 通過、1 略過、1 失敗。兩台的失敗都在 `OrderEditInputFocusUITests`，是不同的兩條，錯誤都是鍵盤完成鍵「Activation point invalid」；各自單獨重跑通過，依 `apps/ios/CLAUDE.md` 判定為環境雜訊。
    - 獨立審查 (`opus-xhigh-reviewer`，未參與實作) 兩次：verify／review 修正後一次，指出色調的存取層級違規與三個 nit (見上)；code-review 修正後一次，沒有正確性缺陷，style 閘門逐檔通過，兩處文件措辭 (`costLines` 的說明、七種色調快照的 Note 原寫「依名稱排序」，但三個費用是依建構順序) 由主對話修正。兩次審查前後比對雜湊，審查者沒有改檔。
