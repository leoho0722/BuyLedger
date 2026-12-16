## Context

自訂費用項目 (原 change `custom-fee-items`) 依 Spectra v3.1.0 的規模檢查拆成四個依序串接的 change，使用者 2026-11-17 選定：

| change | 內容 |
| --- | --- |
| `01-fee-prep-refactor` | 行為不變的整理 |
| `02-fee-items-and-lookups` | 費用型別與金額計算、V18 遷移、主檔資料與管理畫面、種子資料 |
| `03-order-quote-fee-entries` (本 change) | 訂單公式、成本圖表、合併、訂單編輯與報價改用費用清單 |
| `04-remove-legacy-fee-fields` (由 `custom-fee-items` 改名) | 移除貨到付款旗標與舊費率欄位、V19 |

本 change 在 `02-fee-items-and-lookups` archive 之後開始，假設它已完成：`LedgerOrder.feeEntries` (帶預設值 `[]` 的 `var`) 與 `Core/Domain` 的費用型別；國外刷卡支付金額、單筆費用金額、帶入與切換規則、名稱比較與同名合成的純函式；V18 遷移讓既有訂單帶著費用清單；`LookupCatalog` 的 `feeItems` 與 `orderSourceInfos`；`LookupService` 的選擇器新增付款方式單一寫入；UI 測試種子資料的費用項目與訂單來源設定。派工前主對話以 `git log` 與這些型別確認前提仍成立。

現況 (2026-11-17 讀檔確認，2026-12-15 重新確認仍成立)：`OrderSummary` 以「收款 × 比例」計算三種費率，平台費無條件進位到整數，三種運費只在 `isCashOnDelivery` 為真時計入成本。報價 (`QuoteFeature`) 的 `cardFeeTWD`、`paymentFeeTWD`、`platformFeeTWD` 都是 `itemTWD × 比例`，也就是按商品成本計算。合併訂單 (`LedgerOrder.merged(with:now:isCardless:)`) 以收款加權平均三個費率。分析頁的成本組成 (`InsightsCostSegment.Tone` 只有 accent、teal、purple、orange 四種) 有四塊，漏掉了來源國當地運費。

2026-12-15 ingest：本 change 提案後，ios-dev-kit 7.0.0 至 8.3.0 的對齊 (`01-ios-dev-kit-7-alignment` 至 `05-ios-dev-kit-8-test-environment`，都已 archive) 改了本 change 引用的位置，本文件與 tasks 已改成現況：

- 合併由 `OrderMerge` 改成 `LedgerOrder.merged(with:now:isCardless:)`，測試是 `LedgerOrderMergeTests`。
- 訂單詳情的成本組成由 `OrderCostBreakdown` 改成 `OrderDetailFeature.State.costComponents` 與巢狀的 `CostComponent` (`Tone` 已有七種色調)，圈狀圖資料在 `OrderDetailCostView`；測試是 `OrderDetailFeatureCostTests`。
- 費率百分比換算由 `OrderPercentConversion` 改成 `OrderEditFeature.State` 的三個百分比屬性與共用的 private 換算方法，測試是 `OrderEditFeatureFeeRatePercentTests`。
- `OrderEdit/Operations/` 已不存在：選項清單由 `OrdersFeature.State.makeEditOptions(now:calendar:)` 建立，`OrderEditPickersFeature` 補齊與路由選擇器；選擇器新增經 `OrdersPresentationFeature`、`OrdersFeature`、`RootFeature`、`MoreFeature` 到 `LookupCatalogFeature`。
- 種子訂單的費率在 `App/Testing/Seed/BLUITestSeedOrderValues.swift`。

同日規劃審查 (`opus-xhigh-reviewer` 審正確性、`fable-arch-reviewer` 審架構，都是子代理，沒有參與實作) 的結論已併入：新增「OrderSummary 的形狀與共用入口」、「訂單編輯與報價共用的費用操作」、「選擇器新增完成後整份採用主檔目錄」、「付款方式被清空時要重選才能存」、「圈狀圖以獨立識別區分區塊」、「03 結束時舊欄位的過渡狀態」、「舊費率參數轉成費用清單的對映」、「費用列以名稱定位」、「報價的初始費用在建立時帶入」，tasks 新增前置任務 1.1 並重新編號；規格補上 adaptive-layout 的詳情範例、app-localization 的報價上限說明，以及 order-editor-options 的存檔條件。

下列決策原本寫在 `custom-fee-items` 的 design，需求經過 `/spectra-discuss` 釐清，使用者逐項拍板了公式；提案期間 t1w (opus-xhigh-reviewer) 驗算過範例數字。本 change 只收訂單、報價、合併與圖表的部分，決策來源沿用原紀錄。

相關的既有決策：`payment-flag-retroactive-correction` 的 Non-Goal「不改變旗標本身的語意，也不改變貨到付款把三種運費計入成本的規則」是那個 change 自己的範圍限制，不是對這條規則的否決；本 change 依使用者的決定改成運費一律計入，同一個 change 的「回溯重算沿用訂單編輯器的正規化，不另立規則」維持不變。

## Goals / Non-Goals

**Goals:**

- 訂單、報價、合併、成本圖表共用同一套費用金額計算，開單後的毛利與報價時的目標一致。
- 既有訂單照新公式重算：運費一律計入、刷卡費按國外刷卡支付金額。
- 訂單編輯與報價依訂單來源與付款方式帶入費用，付款方式依訂單來源篩選。
- 成本圖表逐項顯示費用，分析頁補上來源國當地運費。

**Non-Goals:**

- 不移除舊費率欄位與貨到付款旗標 (`04-remove-legacy-fee-fields`)；本 change 期間旗標仍可設定，但不影響獲利。
- 不改主檔管理畫面與遷移 (`02-fee-items-and-lookups`)。
- 不改實收 (收款 + 無卡補款 − 無卡折抵) 的算法，也不改無卡、銀行匯款旗標的語意與回溯重算規則。
- 不提供依費用項目篩選訂單，不處理分析頁費用項目過多時的收斂 (例如「其他」)。
- AI 摘要內容不變 (2026-11-17 以 grep 確認 `Features/AISummary` 沒有引用費用欄位)。

## Decisions
### 訂單公式：運費一律計入，刷卡費按國外刷卡支付金額

```
國外刷卡支付金額 = 商品成本 + 來源國當地運費
費用項目金額     = 固定金額：數值；比例：基準 × 數值；再依尾數處理取整
運費             = 國內 + 國際 + 來源國當地
總成本           = 商品成本 + 運費 + 所有費用項目金額
獲利             = 實收 − 總成本
毛利率           = 獲利 ÷ 實收 (實收為 0 時不顯示)
```

比例基準 `chargedAmount` 是原始收款，不受無卡補款或折抵影響 (沿用現行規則)。運費一律計入的前提是使用者的記帳方式：客人付的運費已經算進收款，運費欄位填的是賣家實際付出的運費；滿額免運時收款不含運費、賣家負擔國內運費。

決策來源：使用者給出公式；「運費一律計入」的前提由使用者說明記帳方式後確認。

### 報價建議售價以抽成比例扣除分母

```
小計     = 商品成本 + 來源國當地運費 + 國內運費 + 國際運費 + 固定金額項目 + 按國外刷卡支付金額計算的項目
可用比例 = 1 − 目標毛利 − 所有按收款計算的比例合計
建議售價 = 小計 ÷ 可用比例，無條件進位到 10 元
```

可用比例小於或等於 0 時不顯示售價、獲利與毛利，改顯示說明。預估獲利與毛利以建議售價當作收款，套用和訂單相同的費用計算 (含尾數處理)，所以會和目標一致，誤差只來自進位。

決策來源：使用者原本提出的公式有兩個漏洞 (小計重複計算、手續費基準與訂單不同)，主對話說明後，使用者採用這個算法並保留進位到 10 元。

### 費用金額計算集中在 Core/Domain

單筆費用金額 (含尾數處理)、國外刷卡支付金額、帶入與切換規則都已由 `02-fee-items-and-lookups` 寫成 `Core/Domain` 的純函式。本 change 讓訂單 (`OrderSummary`)、報價、合併、成本圖表都呼叫同一組函式，不各自實作；帶入規則以「目前的費用清單 + 費用項目清單 + 訂單來源設定清單 + 訂單來源 + 付款方式」為輸入，訂單編輯與報價把各自的狀態交給它，取回新的費用清單與付款方式是否保留。

決策來源：主對話。理由：四處各算各的，正是現況報價與訂單算法不一致的成因。

### OrderSummary 的形狀與共用入口

`OrderSummary` 新增以原始值為參數的建構：商品成本、國內、國際、來源國當地運費、收款、無卡補款與折抵、費用清單。它輸出商品成本、三種運費各自的金額、逐筆費用 (名稱與金額)、費用合計與運費合計，`totalCost` 只由這些明細相加，不另寫一條公式。`init(order:)` 改為把訂單的欄位交給這個建構。

- 訂單詳情的成本圖表與分析頁的成本組成只讀這些明細，不再自行讀訂單的運費欄位或貨到付款旗標，三處的合計才不會分歧。
- 報價的預估獲利、毛利與拆解卡的逐筆金額，以建議售價當收款呼叫同一個建構，報價只自己算小計、可用比例與建議售價 (見「報價計算寫在 QuoteFeature.State」)。
- 這個建構在 1.1 先新增、不改現有行為，2.1 才把 `init(order:)` 切過去，讓組 A 與組 C 可以在 1.1 之後平行開工。

決策來源：主對話代定 (2026-12-15，採納 `fable-arch-reviewer` 的建議)。理由：原計劃讓報價另寫一份總成本公式，與「費用金額計算集中在 Core/Domain」的目的相反；組 A、組 C 也會同時改到驗證 `OrderSummary` 的同一個報價測試。

### 訂單編輯與報價共用的費用操作

訂單編輯與報價對費用清單做的是同一組操作：比例的百分比讀寫 (捨入到百分比兩位小數，中點遠離零)、改數值後的新費用、由費用項目以預設值建立一筆費用、主檔中尚未加入的費用項目清單 (依名稱排序)、數值的有效範圍夾限 (比例 0 至 1、固定金額不小於 0；固定金額的下限是 verify／review 後補上，與主檔「固定金額不可為負」及訂單其他金額欄位存檔時的 `max(0, …)` 一致)。這些在 1.1 寫成 `OrderFeeEntry` 的成員與 `OrderFeeEntryResolver` 的函式，兩邊都呼叫，`Features/Orders` 與 `Features/Quote` 不各寫一份。`OrderEditFeature.State` 現行的三個百分比屬性與私有的 `writeFeeRate(_:percentage:)` 在 3.1 移除，改呼叫共用成員。

這些成員在 1.1 建立時還沒有正式呼叫端，屬 kit「已排定的後續變更要用」的例外；6.1 反向清點兩個 Feature 沒有同義的私有實作，並確認每個成員都有兩個以上的呼叫型別，只剩一個的寫回該型別。

決策來源：主對話代定 (2026-12-15，採納 `fable-arch-reviewer` 的建議)。

### 選擇器新增完成後整份採用主檔目錄

訂單編輯器的選項在建立時由 `OrdersFeature.State.makeEditOptions(now:calendar:)` 從 `@SharedReader(.lookupCatalog)` 產生。現行的選擇器新增完成後，`OrderEditOptions.applyAddition` 在編輯器端自行補上新名稱並以表單旗標覆寫既有旗標，等於在編輯器重做一次寫入規則；本 change 的寫入規則改成「名稱已存在時只加入接受清單、不改旗標」，兩處很容易不一致。

- 新增完成時，由 `OrdersFeature` 以它讀到的主檔目錄整份替換編輯器選項中由主檔衍生的部分 (付款方式與旗標、訂單來源設定、費用項目)，草稿已使用、主檔沒有的值照常補齊；`applyAddition` 不再覆寫旗標，也不自行加入接受清單。
- `OrderEditFeature.State` 提供單一的「選訂單來源」與「選付款方式」方法，選擇器選取與新增完成都經過它們，帶入與切換規則只在這裡呼叫 resolver。
- 單元測試驗證「既有名稱、不同旗標」新增完成後，編輯器的 `selectedPaymentMethodFlags` 等於主檔的旗標。

決策來源：主對話代定 (2026-12-15，採納 `opus-xhigh-reviewer` 與 `fable-arch-reviewer` 的共同發現)。

### 付款方式被清空時要重選才能存

換到不接受原付款方式的訂單來源時，付款方式會被清空並移除付款方式帶入的費用。現行 `OrderDraft+WriteResult` 對既有訂單的空白付款方式會寫回原值，若照樣存檔，會存成「舊付款方式＋已移除的費用」。本 change 規定：因訂單來源變更而清空付款方式後，在使用者重新選擇付款方式之前不能存檔 (`canSave` 為 false，其他路徑的存檔請求也不寫入)；從未選過付款方式的新訂單維持現行規則，不因此必填。

決策來源：使用者 2026-12-15 (主對話在規劃審查時發現，`fable-arch-reviewer` 一併指出)。

### 新訂單只在第一次出現時自動聚焦客戶名稱

付款方式要先選訂單來源，新訂單的典型流程是連續開訂單來源與付款方式兩個選擇器。表單推入選擇器時 `.task` 被取消，返回時重跑，原本的「新訂單且沒有焦點就聚焦客戶名稱」在每次返回都成立，使用者已收起的鍵盤會再次升起並蓋住付款方式列。

- `OrderEditFeature.State.hasAppliedInitialFocus` 記錄自動聚焦已套用過，`.task` 只在第一次設定焦點；既有訂單維持不自動聚焦。
- 不改 `.task` 的掛載位置：關閉表單的 effect 掛在這次送出底下 (見 `OrderEditView` 的註解)，聚焦的判斷留在 reducer。

決策來源：使用者 2026-12-16 決定在本 change 修正產品行為 (主對話以 5.2 的 UI 測試失敗與暫時量測確認原因後提出選項)。

### 費用來源標記與兩區顯示

每筆費用記錄來源 `origin`：`orderSource` (由訂單來源帶入)、`paymentMethod` (由組合帶入)、`other` (手動加入或自動帶入)。編輯畫面依來源分成「手續費」區 (前兩種) 與「其他成本」區。底層仍是一張清單，合併與圖表只有一套規則。

決策來源：使用者。

### 帶入與切換規則

這些規則的純函式與單元測試已在 `02-fee-items-and-lookups` 完成，選擇器新增付款方式的單一寫入也由 02 的服務提供；本 change 讓訂單編輯與報價套用它們，並讓 spec「Fees are brought in from the order source, the payment method combination, and new-order items」與「Changing the order source keeps a payment method the new source accepts」在畫面上成立。

- 新訂單：先帶入所有「新訂單自動帶入」的項目 (`other`)。
- 選了訂單來源：移除所有 `orderSource` 來源的費用，帶入新訂單來源的費用。
- 付款方式要先選訂單來源才能點選，清單只列出這個來源接受的付款方式。
- 換了訂單來源：原付款方式仍被新來源接受時保留，並把 `paymentMethod` 來源的費用換成新組合的設定；不接受時清空付款方式 (顯示「請選擇」) 並移除 `paymentMethod` 來源的費用。
- 選了付款方式：把 `paymentMethod` 來源的費用換成這個組合的設定。
- 在選擇器裡新增付款方式時，同時加進主檔和目前訂單來源的接受清單；名稱已存在於主檔時，只加進接受清單，不改既有的旗標 (現行的新增走 upsert，會用表單旗標覆寫，要改掉)；訂單的訂單來源已從主檔刪除時，一併重建該訂單來源的記錄 (主對話代選，與遷移重建的原則一致)。
- 一張訂單同名費用只有一筆：帶入的項目若已存在同名費用，以帶入的設定取代並改用帶入的來源。
- 帶入時找不到對應主檔項目的設定 (主檔已刪除) 會略過。
- 既有訂單照存檔內容顯示，不因主檔或組合改變而變動；只有使用者在編輯時改了訂單來源或付款方式，才套用上面的切換規則。

決策來源：自動帶入、篩選、換來源的處理、新增付款方式的處理、既有訂單照原樣顯示都由使用者決定；同名唯一、主檔已刪除時略過、名稱已存在時只加入接受清單由主對話決定。

### 合併訂單的費用規則

- 依名稱對齊主訂單與副訂單的費用，先排主訂單的順序，再接副訂單獨有的項目。
- 算法、基準、尾數處理與來源取主訂單那筆；主訂單沒有時取副訂單那筆。
- 固定金額：兩筆數值相加，缺的一方當成 0。
- 比例：依兩張訂單各自的基準金額加權平均，缺的一方數值當成 0，結果限制在 0 至 1；兩邊基準金額都是 0 時取主訂單的數值 (主訂單沒有時取副訂單的)。
- 兩張訂單都有、但算法、基準或尾數處理不同時：改成固定金額 (不處理尾數)，金額是兩筆已算出金額的合計。組成這筆固定金額的小函式由 `02-fee-items-and-lookups` 提供，與訂單上同名費用的合成共用；兩者的分支條件與基準金額不同 (合併訂單的兩筆各用自己訂單的基準)，所以只共用這一段。
- 合併後的付款方式即使不被主訂單的訂單來源接受，也照原樣保留。

決策來源：固定金額相加、設定不同時改成金額合計由使用者決定；比例加權與其他對齊規則由主對話決定，延續現行收款加權的做法。

### 報價唯讀主檔目錄

報價特有的計算 (小計、可用比例、建議售價、預估獲利) 寫在 `QuoteFeature.State` (見「報價計算寫在 QuoteFeature.State」)，費用金額呼叫 `Core/Domain` 的共用函式。`QuoteFeature` 以 `@SharedReader(.lookupCatalog)` 唯讀主檔，和訂單相同；報價不自己發起讀取 (主檔在啟動時已載入)，也不寫入，選擇器不提供新增。報價唯讀由正向的服務歸屬守門涵蓋 (只有 `Features/Lookups/` 可以宣告可寫入的 `.lookupCatalog`)。報價既有的 `domesticShipping` (來源國當地運費) 先改名為 `foreignDomesticShipping`，再新增國內運費，避免接錯欄位；報價的比例欄改為兩位小數，和訂單一致，帶入的 2.75% 才能完整顯示。

決策來源：使用者 (擴大共享鍵的讀者依規則先問過使用者)。

### 報價計算寫在 QuoteFeature.State

**Supersedes**：「報價唯讀主檔目錄」原本的「報價特有的計算放在 `Features/Quote/Domain/`」，改為本節。

報價特有的計算 (小計、可用比例、無條件進位到 10 元的建議售價、以建議售價當收款的預估獲利與毛利) 只有 `QuoteFeature` 使用。`apps/ios/CLAUDE.md` 依 kit「命名空間以成員為單位判斷」規定只被一個型別呼叫的成員寫回該型別，「方便獨立測試」不算另立型別的理由。所以這些計算寫成 `QuoteFeature.State` 的 computed property 或 private 方法 (現行的 `suggestedTWD`、`estimatedProfitTWD` 已是這個寫法)，不新增 `Features/Quote/Domain/`。單元測試經 `QuoteFeature.State` 驗證，新增的測試型別依 `<TypeUnderTest><行為>Tests` 命名為 `QuoteFeaturePricingTests`，取代原訂的 `QuotePricingTests`。

決策來源：主對話代定 (2026-12-15 ingest)。原寫法在 kit 8.2.0 定案前提出，改成符合現行規則的寫法。

### OrderFeeEntryResolver 的三個成員留在共用命名空間

`02-ios-dev-kit-namespace-members` 把 `OrderFeeEntryResolver` 的 `newOrderEntries(feeItems:)`、`selectingOrderSource(_:entries:paymentMethod:feeItems:orderSources:)`、`selectingPaymentMethod(_:entries:orderSource:feeItems:orderSources:)` 的持有者留給本 change 依訂單草稿的形狀決定。本 change 讓訂單編輯 (3.1、3.2) 與報價 (4.1) 都呼叫這三個函式；被兩個以上型別呼叫，依「命名空間以成員為單位判斷」維持在 `Core/Domain` 的無 case enum。

- 實作後若某個函式只剩一個呼叫型別，就寫回該型別。
- 本 change 完成後仍沒有正式呼叫端的成員，依 `02-ios-dev-kit-namespace-members` 的決定，連同 `OrderFeeEntryResolverTests` 的對應測試刪除。
- 6.1 由主對話以 grep 確認三個成員的呼叫型別。

決策來源：主對話代定 (2026-12-15 ingest)。

### 排在 kit 測試對齊之前時，改到的檔整檔對齊的範圍

使用者 2026-12-15 決定先做本 change 與 `04-remove-legacy-fee-fields`。kit 測試對齊的 `06-ios-dev-kit-8-test-fixtures`、`07-ios-dev-kit-8-guards-and-ui-seeds`、跨檔 extension 併檔的 08 (分別記在 GitHub issue #16、#17、#18)，以及 `carriedNames` 修正，都挪到 04 之後。

- 本 change 新寫的程式碼 (含單元測試與 UI 測試) 依現行 ios-dev-kit (8.3.0) 與專案規則撰寫，包括 06、07 要處理的測試固定資料規則。
- 新 UI 測試用到、必須和 App 端種子一致的值 (訂單來源、付款方式、費用項目的名稱)，依 kit 8.1.0 宣告在 `apps/ios/BuyLedgerUITests/Support/` 的種子主題命名空間 (擴充既有的 `OrdersSeedFixture`，主檔名稱沒有合適的命名空間時新增)，使用處不寫字面值。
- 改到的既有檔依 `apps/ios/CLAUDE.md`「改到的檔整檔對齊」對齊 kit，但屬 06、07、08 的項目不在本 change 做：借用寫回、一兩行固定資料寫回、三行以上合併、宣告層級、`initialState:`、TestSupport 整理、Guards 工具型別、既有 UI 測試的種子字面值、跨檔 extension 併檔。06、07 開工時重跑盤點，會納入本 change 新增的程式。
- 只改預期值字面值 (新公式改變的金額) 或機械改名 (例如欄位改名) 的檔不算「改到」，不觸發整檔對齊；改寫或新增的測試方法算新寫的程式。
- 改到 `LedgerOrder+Samples.swift` 時只改種子訂單的費用 (2.1)；`sampleOrders` 的固定識別值屬 06，併檔屬 08。

決策來源：排程由使用者決定；整檔對齊的範圍由主對話代定，沿用 `05-ios-dev-kit-8-test-environment` design「改到的檔整檔對齊的範圍」的做法。新 UI 測試的種子名稱與 identifier 常數一樣由主對話統一寫入 (見「字串目錄與 identifier 由主對話統一寫入」)，讓組 D 的三個任務檔案互斥。

### 成本圖表逐項顯示費用並沿用各頁既有配色

訂單詳情的成本圈狀圖和分析頁的成本組成，每個費用項目都各自一塊，有自己的圖例；分析頁以名稱跨訂單加總，並補上來源國當地運費。各頁固定區塊的配色不變 (詳情：商品成本 accent、三種運費 indigo／pink／yellow；分析頁：商品成本 accent、國內運費 teal、國際運費 purple)，分析頁的來源國當地運費用 indigo。費用項目依名稱排序 (見「費用項目依名稱排序」)，輪流使用該頁剩下的顏色：詳情為 orange、teal、purple，分析頁為 orange、pink、yellow；項目數超過顏色數時重複使用。綠色與紅色保留給獲利與虧損，不用在費用上。

訂單詳情摘要裡的「手續費」改成「費用合計」，因為合計已經包含包材費這類非手續費項目。

配色依每張圖的區塊順序決定，同一個費用項目在不同訂單或在詳情與分析頁可能是不同顏色，辨認靠圖例的名稱；要讓同一項目固定顏色時另開 change。

決策來源：逐項顯示由使用者決定；配色規則、標籤改名由主對話決定；跨訂單與跨頁顏色不同可以接受，由使用者 2026-12-15 確認 (`fable-arch-reviewer` 提出)。

### 圈狀圖以獨立識別區分區塊

使用者可以把費用項目命名成與固定區塊相同的文字 (例如「國際運費」)，而現行的 `BLDonutSegment` 以顯示文字當 `id`，`InsightsFeature.State.CostSlice` 以 `label.key` 當識別，同名時兩塊會衝突。本 change 讓區塊的識別由 `OrderSummary` 明細的種類導出 (固定區塊與「費用加名稱」分開)，`BLDonutSegment` 改以這個識別值區分區塊，`BLDonutChart` 的類別值與配色也以識別值對應；圖例與朗讀照常顯示名稱。不限制費用項目的命名。

決策來源：使用者 2026-12-15 (`opus-xhigh-reviewer` 提出)。

### 費用項目依名稱排序

成本圖表的區塊與配色、其他成本區可加入的清單都依費用項目名稱排序，和主檔清單一致。訂單詳情與分析頁依名稱即可決定順序，不需要讀主檔目錄；名稱比較一律呼叫 `02-fee-items-and-lookups` 提供的函式 (以 `localizedStandardCompare` 為準)，不各自寫 `sorted()`，否則中文名稱的順序會和主檔清單不同。

決策來源：使用者。

### 貨到付款旗標仍在但不再影響獲利

本 change 改用新公式後，三種運費一律計入成本，貨到付款旗標就不再影響任何計算。旗標、付款方式編輯畫面的開關與資料欄位都留到 `04-remove-legacy-fee-fields` 才移除，所以本 change 期間使用者仍可設定它，回溯重算也照舊寫入旗標，只是獲利不變。spec「Payment method editing via the editor sheet」原本「補勾貨到付款會改變既有獲利」的情境因此失效，改寫成「補勾不改變獲利」，回溯的範例改用無卡旗標 (清除無卡旗標會把無卡折抵與補款歸零，仍是會改變結果的回溯)。

決策來源：主對話 (拆分時依本 change 結束時的現況改寫規格；移除旗標本身由使用者決定)。

訂單編輯成本區在付款方式是貨到付款時顯示的說明 (`OrderEditCostSection` 的 `sectionFooter`，key `orders.edit.message.cashDeliveryReceived`：「貨到付款：收款金額已含預估運費，獲利會自動扣除上方三種運費」) 只在舊公式下成立，新公式下三種運費一律計入，這段說明會誤導；本 change 一併刪除說明與 key，不等 `04-remove-legacy-fee-fields`。

決策來源：使用者 2026-12-15 (主對話在規劃審查時發現 tasks 未涵蓋)。

### 03 結束時舊欄位的過渡狀態

本 change 結束時，舊費率欄位與貨到付款旗標仍在資料模型上 (由 `04-remove-legacy-fee-fields` 移除)，但不再被任何計算讀取：

- `OrderDraft` 的三個費率欄位與 `OrderEditFeature.State.Field` 的三個費率 case 在 3.1 移除。
- `makeOrder` 寫入 `feeEntries`；新訂單的三個舊費率寫 0，既有訂單沿用原值。
- 種子訂單與 `LedgerOrder.fixture` 改傳 `feeEntries`：舊費率參數依「舊費率參數轉成費用清單的對映」轉成費用清單，同時照原值寫進訂單的舊費率欄位 (訂單編輯在 3.1 之前仍讀這些欄位)，舊欄位與參數到 04 一起移除。
- 6.1 grep 正式程式碼 (含 `App/Testing/Seed/` 與 Preview 資料) 的 `LedgerOrder(` 建構點，記錄哪些明確傳入費用清單，沒傳的列為 04 的工作。

決策來源：主對話代定 (2026-12-15，採納 `fable-arch-reviewer` 的建議)。

### 舊費率參數轉成費用清單的對映

`LedgerOrder.fixture` 與種子訂單的三個舊費率參數，依 `02-fee-items-and-lookups` 的 V18 回填 (`FeeBackfillRecords`) 的規則轉成費用清單：刷卡費率轉成「刷卡手續費」(比例、基準為國外刷卡支付金額、不處理尾數)，平台費率轉成「平台手續費」(比例、基準為收款、無條件進位)，金流費率轉成「金流手續費」(比例、基準為收款、不處理尾數)；來源依回填分別為 `other`、`orderSource`、`paymentMethod`，數值為 0 的不建立。明確傳入費用清單時以傳入的為準，不再由舊費率參數轉換。測試與種子的結果因此和既有使用者的資料升級後一致。

決策來源：主對話代定 (2026-12-15，`opus-xhigh-reviewer` 提出)。

### 費用列以名稱定位

訂單編輯與報價的費用列是執行期才出現的列，依 `.claude/rules/ios-ui-tests.md` 的「以執行期 ID 為鍵的列」以 `row` 系列 identifier 加費用名稱定位 (`BEGINSWITH` 查詢)，不用索引：同名費用在一張訂單只有一筆，名稱即可唯一定位，列的順序改變也不影響測試。

決策來源：主對話代定 (2026-12-15，`fable-arch-reviewer` 提出)。

### 報價的初始費用在建立時帶入

`QuoteFeature.State` 建立時 (由 `MoreFeature` 推入報價畫面) 由主檔帶入「新訂單自動帶入」的費用，之後只在使用者選訂單來源或付款方式時依規則變動；主檔在報價畫面開著時改變，報價的費用不跟著變，與訂單編輯器開啟後的行為一致。`MoreFeature` 不改。`QuoteFeature.State` 維持 `Sendable`；加上 `@SharedReader` 後若建置不過，實作者停下回報，不移除 `Sendable`。

決策來源：主對話代定 (2026-12-15，`opus-xhigh-reviewer` 與 `fable-arch-reviewer` 提出)。

### 中途只要求建置與單元測試全過

每個任務結束時，要求建置成功、受影響的單元測試全過。新公式改變的獲利與毛利率、改用費用列的 identifier，以及依賴貨到付款回溯改變獲利的既有 UI 測試，集中在第 5 組改寫；舊的 identifier 常數保留到改寫完成才刪除，讓 UI 測試 target 在中途仍能編譯。`paymentMethodCashOnDeliveryToggle` 仍有開關使用，留到 `04-remove-legacy-fee-fields`。本 change 收尾時 UI 測試要全綠。

決策來源：中途的要求由主對話採納 t1w 建議；「每個 change 收尾時 UI 測試要全綠」由使用者 2026-11-17 決定拆分時一併確認。

### 字串目錄與 identifier 由主對話統一寫入

`Localizable.xcstrings` 只有一個檔，報價與訂單編輯的 identifier 也集中在 `BuyLedgerAccessibilityIDs/`，好幾條平行的任務都要改它們。實作者在回報裡列出新的 key 與中英文、identifier 名稱，由主對話統一寫入；移除某個 key 或常數的最後一處使用時也列出，主對話 grep 確認沒有其他引用後刪除 (例如 `orders.detail.label.cardFee`、`platformFee`、`paymentProcessingFee`、`orders.edit.message.cashDeliveryReceived`，以及報價與訂單編輯三個費率欄的常數)。`LocalizationCatalogTests` 只看 `extractionState`，命令列建置不會把不再使用的 key 標成 stale，留著不刪的話，下次用 Xcode 建置才會轉紅。

決策來源：主對話採納 t1x 第二輪建議。

### 既有 UI 測試的改寫與新行為的 UI 驗收

- **既有 UI 測試**：新公式讓種子訂單的獲利與毛利率改變 (例如 `OrderDetailUITests` 斷言的 `BL-2604-018` 由 `$9,069`、`+$2,731` 變成 `$9,425`、`+$2,375`)，`OrderDetailUITests` 的貨到付款回溯測試 (`testLaunch_補勾貨到付款後重啟_獲利持久化為五百一十元`) 也不再成立；訂單編輯與報價移除三個費率欄後，`OrderEditInputFocusUITests` 與 `QuoteInputFocusUITests` 中操作費率欄的案例也要改用費用列。這些都在本 change 改寫，預期值依新公式重算並寫字面值。
- **回溯測試改用無卡旗標**：現行 `paymentMethodCorrection` 種子的訂單沒有無卡折抵與補款，清除無卡旗標不會改變獲利。5.1 把種子訂單改用 `無卡` 並帶無卡折抵，測試改成「清除無卡旗標後重啟，獲利持久化」。
- **費率欄案例的零值起始**：spec「Numeric fields clear their text when focus arrives」的範例以 0.00 為起始值；`.lookupsOnly` 種子會自動帶入預設 0.015 的刷卡手續費，所以零值案例改用從其他成本區加入、預設值為 0 的費用項目 (`平台手續費`)。報價的 `.empty` 種子沒有主檔，需要費用列的案例改用 `.lookupsOnly`。
- **不另跑完整 UI 回歸**：5.1 派工前以 grep 靜態盤點依種子獲利、毛利率、成本斷言的 UI 測試，只跑點名的類別；完整 UI 主回歸只在 6.2 跑一次 (`apps/ios/CLAUDE.md`)。
- **新行為的 UI 驗收**：使用者 2026-11-17 決定新行為的 UI Automation 驗收跟著功能放，本 change 實測訂單編輯 (選訂單來源後帶入平台費、選付款方式後帶入金流費、換到接受同一付款方式的來源時保留、換到不接受的來源時清空、顯示「請選擇」且不能存檔、在其他成本區加入包材費) 與報價 (選訂單來源與付款方式後帶入費用並顯示建議售價、達到上限時顯示說明)。種子資料由 `02-fee-items-and-lookups` 提供 (`蝦皮`、`官方網站` 接受 `信用卡` 但金流費不同，`Instagram` 只接受 `銀行轉帳`，`包材費` 不自動帶入)；種子訂單的舊費率在 2.1 轉成費用清單。

決策來源：UI 驗收的位置由使用者決定；改寫範圍、回溯測試改用無卡、零值案例的費用項目與靜態盤點由主對話代定 (2026-12-15，`opus-xhigh-reviewer` 與 `fable-arch-reviewer` 提出)。

## Implementation Contract

**行為**

- 訂單編輯畫面：新訂單一開啟就帶入自動帶入的項目；付款方式要先選訂單來源才能點選，清單只列出這個來源接受的付款方式；「手續費」區和「其他成本」區各自列出費用，每一筆可以改數值、滑動刪除；其他成本區可以從主檔挑選尚未加入的項目；在付款方式選擇器新增的付款方式同時加進目前訂單來源的接受清單；換到不接受原付款方式的訂單來源後，重選付款方式之前不能存檔；成本區不再顯示貨到付款的運費說明。
- 訂單詳情：成本圈狀圖每個費用項目一塊，與固定區塊同名時兩塊都出現；摘要顯示「費用合計」；三種運費一律列入成本拆解。
- 報價：新增國內運費欄位、訂單來源與付款方式選擇器、費用清單；建議售價與上限照新公式；超過上限時說明「目標毛利加上抽成比例必須低於 100%」。
- 分析頁：成本組成每個費用項目一塊，加上來源國當地運費。
- 合併訂單：費用依名稱對齊合併。
- 更新 App 後，既有訂單的獲利照新公式重算；付款方式的貨到付款開關仍在，但不影響獲利。

**介面與資料形狀**

- `OrderSummary`：新增以原始值為參數的建構，`init(order:)` 改呼叫它；改用 `feeEntries` 計算，提供商品成本、三種運費、逐筆費用、費用合計與運費合計，`totalCost` 只由明細相加；移除 `cardFee`、`platformFee`、`paymentFee`、`codShippingCost`。
- `OrderFeeEntry` 與 `OrderFeeEntryResolver`：新增訂單編輯與報價共用的費用操作 (百分比讀寫、改數值、由費用項目建立、可加入清單、數值有效範圍夾限)。
- `OrderDetailFeature.State.costComponents` 與 `InsightsStats` 的成本組成只從 `OrderSummary` 的明細彙總；`InsightsCostSegment.Tone` 補 indigo、pink、yellow；`BLDonutSegment` 與 `InsightsFeature.State.CostSlice` 改以明細種類導出的識別值區分區塊。
- `OrderEditOptions` 帶入費用項目與訂單來源設定，由 `OrdersFeature.State.makeEditOptions(now:calendar:)` 建立，新增完成後由 `OrdersFeature` 以主檔目錄整份替換主檔衍生的部分；`OrderDraft` 新增 `feeEntries` 並移除三個費率欄位；`OrderEditFeature.State` 提供單一的選訂單來源與選付款方式方法；`LookupAdditionRequest` 帶上訂單來源名稱。
- `QuoteFeature`：以 `@SharedReader(.lookupCatalog)` 唯讀主檔；`domesticShipping` 改名為 `foreignDomesticShipping`，新增國內運費、訂單來源、付款方式與費用清單狀態，移除三個固定費率；小計、可用比例與建議售價寫成 `QuoteFeature.State` 的 computed property 或 private 方法，預估獲利與毛利讀 `OrderSummary`。

**失敗模式**

- 報價可用比例小於或等於 0：不顯示數字，顯示說明。
- 帶入時主檔已不存在的項目：靜默略過 (這是預期行為，不是錯誤)。
- 選擇器新增付款方式寫入失敗：沿用現有的表單新增失敗通知，訂單的付款方式與主檔都不變。

**驗收標準**

- 單元測試涵蓋：`OrderSummary` 新公式 (含非貨到付款訂單計入運費)、成本圖表的區塊、配色與同名區塊、合併訂單規則、編輯器的帶入與切換、新增完成後的旗標、清空付款方式後不能存檔、報價建議售價與上限、報價毛利與 `OrderSummary` 一致。
- 設計中的範例數字要能在測試中重現：小計 1175、平台 5%、金流 2%、目標 30% 時建議售價 1870。
- UI Automation 實測：訂單編輯的五個行為與報價的帶入、上限，在 iPhone 17 (iOS 27.2) 與 iPad Air 11-inch (M4) 各 0 失敗；改寫後的既有 UI 測試 0 失敗。

**範圍**

- 範圍內：訂單公式、成本圖表、合併、訂單編輯、報價，以及隨之改寫的既有測試與 snapshot。
- 範圍外：主檔管理與遷移 (`02-fee-items-and-lookups`)；舊費率欄位、貨到付款旗標與 V19 (`04-remove-legacy-fee-fields`)；依費用項目篩選訂單、分析頁的「其他」收斂、費用的時間版本、追溯套用。

## Risks / Trade-offs

- [既有訂單的獲利會改變，非貨到付款訂單會扣掉運費] → 這是使用者確認過的修正；本 change 到 `04-remove-legacy-fee-fields` 一起發版，發版說明寫明獲利數字會變動的原因。
- [費用項目一多，圖表顏色會重複] → 圖例逐項寫名稱，輔助技術仍念得出每一塊的名稱；需要更多顏色時另開 change 擴充色盤。
- [新公式改變大量 snapshot 與單元測試的預期值，真正的缺陷可能混在預期值變動中] → 2.1 派工前主對話先 grep 出要改預期值的測試檔清單寫進派工單；snapshot 差異逐張確認只來自新公式與逐項圖表後才重錄。
- [spec 的 `BL-2604-018` 範例 `$9,425`、`+$2,375` 是主對話以新公式手算 (總成本 9425.38、獲利 2374.62)，顯示捨入未實測] → 5.1 以實際顯示確認，不符時回報，由主對話改 spec。
- [`QuoteFeature.State` 加上 `@SharedReader` 後可能無法維持 `Sendable` (未實測)] → 4.1 建置不過時停下回報，不移除 `Sendable`，由主對話決定寫法。
- [本 change 排在 kit 測試對齊 (06、07) 之前，06、07 proposal 的盤點數量是 HEAD `d450bee2` 的值] → 兩者開工時都會重跑盤點，本 change 新增與改到的測試一併納入；本 change 新寫的程式依現行 kit 撰寫，06、07 的盤點不應因此多出新項目，若有，由 06、07 的審查回報。
- [任務數 14 項；2.1、3.1、3.2 與 4.2 估計各超過 1 小時 (未實測，以派工到勾選的時間確認)] → 不再細拆：這幾項各自是一個可獨立驗證的行為，拆開會讓同一個畫面的狀態與測試分屬兩個任務。
