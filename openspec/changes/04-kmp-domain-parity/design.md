## Context

- KMP 遷移第 4 個 change，Phase 1 的最後一段，接在 `02`、`03` 之後，分支 `kmp/phase-1-shared-foundation-04` 自 `03` 的分支切出。依賴 `01`、`02`、`03`：`03` 的互通結論是開工閘門，收尾也要寫 `03` 建立的結果表，所以 `03` 與本 change 不能平行。本 change 合併後 Phase 1 結束，出 2.6.0 (版本規則與收尾順序見 `kmp-migration-governance`)。
- `01` 已在 `shared/fixtures/parity/` 錄好 10 個主題的 fixture (Swift 現行實作的輸出，含 `campaign-auto-close` 與 `decimal-arithmetic`)，並在錄製前改了 Swift 公式的捨入 (見「十進位運算以公式層的捨入為準」)。`02` 建好 `:core-model` (含 `CanonicalDecimal`)、`:bridge` (Swift 模組 `BuyLedgerShared`，只有它的公開 API 走得到的宣告對 Swift 公開) 與模組分層表。`03` 把互通驗證結果寫進 `swift-export-interop` 規格與 `shared/README.md`。
- 架構審查 (2026-12-22) 與本 change 有關的項目：十進位模式與 Swift 實際行為不符 (C1)、Swift 可見面 (I3)、同分項目的排序 (I4)、fixture 涵蓋缺口 (I5)、`CurrencyCode` 不是列舉 (I6)、公式對照沒有承接 (I7)、收尾順序 (I10)、`Campaign.evaluatingAutoClose` 漏列 (I11)、fixture 產生器只服務 `:domain` (M5)、2.6.0 的隱私清單與啟動時間 (M10)、實際依賴 `03` (M11)。第二輪審查 (同日) 另指出 `LedgerDecimal` 的位數與二次捨入 (I3)、位數上限 (I4)、月目標進度 (I6)，以及名稱的 Unicode 正規等價與同分第三鍵的比較方式 (Minor)。原始報告不進 repo，修正寫在下方各節。
- Swift 端現況 (2026-12-22 讀碼，加上 `01` 的捨入改動)：
  - 值型別與公式在 `apps/ios/BuyLedger/Core/Domain/` (約 30 個檔案)；總覽在 `Features/Dashboard/Domain/DashboardStats.swift`，分析在 `Features/Insights/Domain/`，報價的計算是 `QuoteFeature.State` 的計算屬性，客戶列在 `Features/Customers/Presentation/Root/CustomerRow.swift` 與 `CustomerRank.swift`。
  - 捨入：`FeeRounding` 經 `Decimal+Extensions` 的 `NSDecimalRound` 取整數 (`.up`、`.plain`、`.down`)；百分比輸入以 `.plain` 捨入到小數兩位；報價建議售價以 `.up` 進位到 10 元。`01` 之後，合併的加權費率經 `OrderFeeEntry.replacingValue(withPercentage:)` 捨入，兩筆費率相同或只有一筆有計費基準時沿用那個費率；主檔的費用項目與訂單來源表單和訂單一樣捨入到百分比兩位 (共用 `Decimal.rateFromPercentage()`)；毛利率與成長率捨入到小數 10 位；費用取整前先捨入到小數 10 位 (`FeeRounding.rounded(_:)`)。匯率從回應的文字直接解成 `Decimal`，不經過 `Double`。
  - 除法：毛利率 `profit / revenue` (零營收時為 `0`)、成長率 `(current - previous) / abs(previous)` (上期為 0 時為 `nil`)、合併的加權費率、報價的 `subtotal / availableShare / 10`、外幣換算 `金額 / rate` (`FxRateSnapshot.twdAmount(for:in:)`，報價把商品與當地運費相加後只換算一次；`twdRate` 是匯率倒數，只給匯率頁顯示)，以及顯示用比例。
  - 以 `Double` 輸出的顯示用比例：`CampaignSummary.receivedRatio`／`deliveryRatio`、`DashboardStats.sparkline` 與月目標長條的 `goalProgress`、`InsightsCategory.ratio`、`CampaignProfitRank.ratio`。
  - 名稱排序：`LookupNameOrdering.areInIncreasingOrder` 與 `CampaignSummary` 的客戶分布用 `localizedStandardCompare`，隨行程語系改變；`01` 之後客戶列與分析類別同分時也用它，再相同時比 Unicode 純量值；開團毛利排行同分時也用它，再相同時比編號的 UTF-8 位元組。
  - 名稱比對：Swift 的 `==`、`Set` 與 `Dictionary` 以 Unicode 正規等價比較 (第二輪審查實測「が」的組合與分解形式相等)，客戶分組、同名費用對齊與改名都依賴它；Kotlin 的 `String` 比較 code unit。
  - 去空白：合併備註、開團分布的客戶名、類別彙總與 `applyingPaymentMethodFlags` 的對帳狀態都以 `.whitespacesAndNewlines` 去頭尾空白。
  - 日曆：總覽與分析由呼叫端傳入 `Calendar`；熱度圖在函式內把 `firstWeekday` 設成 2 (週一)；`Campaign.evaluatingAutoClose(asOf:calendar:)` 以結單日在該時區的隔天 00:00 為界，到了才轉為已收單。
  - 訂單值的變換：`LedgerOrder.merged(with:now:isCardless:)`、`rebuilt(...)`、`renamingPaymentMethod`、`renamingOrderSource`、`renamingCategory`、`renamingReconciliationStatus`、`renamingCampaign`、`removingCampaign`、`renamingFeeItem`、`applyingPaymentMethodFlags`，以及 `OrderFeeEntry` 的 `combined(with:on:)`、`replacingValue(withPercentage:)`、`clampedToValidRange()`。合併的「現在時間」由呼叫端傳入，付款方式是否無卡以閉包判斷；備註依去空白後是否為空分四個分支 (兩邊都有時以獨立一行的 `----------` 連接、只有一邊時取該邊、都沒有時為空字串)，照片以主訂單在前串接。
- `Features/Lookups/Domain/` 與 `Features/Orders/Domain/` 的寫入規則 (名稱衝突、訂單來源設定檢查、訂單狀態規則) 屬於寫入語意，隨 `05` 的 repository 一起搬。

## Goals / Non-Goals

**Goals:**

- `Core/Domain` 的值型別、公式與訂單值變換 (含開團自動收單)，加上總覽、分析、報價、客戶列的計算，都有 Kotlin 實作，對 12 個 fixture 主題 (`01` 的 10 個與本 change 新增的 2 個) 在 Android host 與 iOS 模擬器兩種 target 的結果與 Swift 相同 (比對規則見「十進位運算以公式層的捨入為準」)。
- 十進位運算的除法與捨入、去空白與日曆規則在 Kotlin 端只定義一次，之後的模組直接使用。
- 2.6.0 依固定收尾順序上傳 TestFlight，App 體積與啟動時間的差異有實測數字。

**Non-Goals:**

- iOS 畫面不改用 Kotlin 公式 (屬 `09` 到 `12`，換成共用 Store 時一起換)。
- 不搬寫入規則與 repository (屬 `05`)。
- 不搬匯率的抓取 (`FxRateSnapshot` 的值型別、`twdRate` 與 `twdAmount` 會搬，抓取屬 `10` 與 `14`)。
- 本 change 不提供 Swift 呼叫公式的 API，`:domain` 對 Swift 隱藏。`07` 的公式對照需要的診斷入口 (以字串金額進出、只給遷移狀態頁用) 由 `07` 加在 `:bridge`，本 change 不先加：沒有呼叫端的入口也要在 `SharedBridgeTests` 補呼叫，形狀還要等 `07` 的資料來源定案。這放寬了原本「不提供 Swift 呼叫這些公式的 API」的範圍 (依架構審查建議 I7，分工由主對話代選)。
- 中文名稱的排序結果不做跨平台比對。

## Decisions

### 值型別在 :core-model，公式在 :domain

- `:core-model` (套件 `com.leoho.buyledger.shared.coremodel`) 放值型別：`LedgerOrder`、`LedgerCustomer`、`LedgerOrderItem`、`OrderFeeEntry`、`FeeItemInfo`、`FeeItemValue`、`OrderSourceInfo`、`AcceptedPaymentMethod`、`PaymentMethodInfo`、`PaymentMethodFlags`、`Campaign`、`FxRateSnapshot`、`CurrencyCode` 與各列舉 (`OrderStatus`、`CampaignStatus`、`PaymentReceiptStatus`、`FeeCalculation`、`FeeRateBase`、`FeeRounding`、`FeeEntryOrigin`、`CustomerTier`)。列舉的序列化值與 Swift raw value 相同，未知值不默默改成預設 case，而是解析失敗 (呼叫端決定怎麼處理)。
- `CurrencyCode` 是包字串的 `value class`，任何代碼都能建構，原樣保存，不是列舉，也沒有「未知值」：Swift 的 `CurrencyCode` 是包字串的 struct，預設五種只是候選，幣別清單依 root `CLAUDE.md` 動態載入 (依架構審查建議 I6；原文把它列在列舉裡，照字面實作會讓預設五種以外的幣別解析失敗)。
- 新增 `:domain` (套件 `…shared.domain`)，只依賴 `:core-model`，放 `OrderSummary`、`FeeBaseAmounts`、費用金額與編輯、`OrderFeeEntryResolver`、收入歸屬、訂單值變換、`CampaignSummary`、開團自動收單 (`Campaign.evaluatingAutoClose`，Kotlin 寫成 `:domain` 的擴充函式，接收 `now` 與 `LedgerCalendar`；依架構審查建議 I11 補列)、`DashboardStats`、`InsightsStats` 與其子型別、`QuotePricing`、`CustomerRows`。
- `:domain` 與 `:core-model` 的宣告都不對 Swift 公開：依 `02` 的「只有 :bridge 對 Swift 可見」，`:bridge` 以 `implementation` 依賴 `:domain` 並設為 `HIDDEN`；`:core-model` 不設 `HIDDEN`，但 `:bridge` 的公開 API 沒有提到它，就不會匯出。未採用「讓 `:domain` 一起匯出」：帶 `BigDecimal` 的欄位會成為 Swift 可見的宣告 (依架構審查建議 I3)。本 change 就加上這個相依，讓 `checkSwiftInterface` 在公式型別進來時實際確認它們沒有出現在 Swift 介面；`07` 加診斷入口時也不必再動相依。
- 型別與函式名稱沿用 Swift 的名稱 (只把 Swift 特有的寫法換成 Kotlin 慣例)，讓兩邊對讀與 `05` 以後的審查容易對照。這兩個模組的宣告不對 Swift 公開，名稱與 App 型別相同不違反 `swift-export-interop` 的名稱規則。
- 決策來源：模組切分由主對話代定；`CurrencyCode`、隱藏相依與自動收單依架構審查建議 (I6、I3、I11)，寫法由主對話代選。替代方案「全部放 `:domain`」未採用：`05` 的 `:data` 只需要值型別來對應資料表，不該為了型別依賴整個公式模組。

### 十進位運算以公式層的捨入為準

- 原因 (架構審查 C1，實測)：Swift `Decimal` 的除法是 38 到 39 位有效數字的截斷值，位數隨運算元改變，不是固定位數加一種捨入方式。任何單一的 `DecimalMode` 都重現不了：38 位、中點遠離零的模式對一般的毛利率 (例如 137／1290) 就與 Swift 不同，合併費率還會讓費用差 1 元。
- 使用者決定 (2026-12-22)：在公式層明訂捨入，Swift 先改再錄 fixture (Swift 的改動在 `01`)。Kotlin 依同一組規則：
  - 加、減、乘不設精度 (精確)。`01` 之後新產生的費率最多 4 位小數；更早由主檔表單輸入的百分比沒有捨入，可能更多位 (例如 3.666% 存成 `0.03666`)，但仍是有限小數，而且合併時可能原樣沿用。金額與這些費率的和與乘積都不到 38 位，兩端的加減乘都精確，結果相同。
  - 例外是過去合併留下、15 位以上的長小數費率：Swift 的加乘超過 38 位會往零截斷，Kotlin 精確，結果不同。這類值不在 fixture 內；`01` 盤點後由使用者決定要不要改寫既有資料，那個決定是 `07` 公式對照零不符的前提，不由本 change 放寬比對。
  - 除法只經 `:core-model` 的 `LedgerDecimal`，每個函式寫明位數與捨入方式：
    - `ratio(numerator, denominator)`：小數 10 位、中點遠離零 (毛利率、成長率)。零營收的毛利率 `0` 與上期為 0 的 `null` 由各公式處理，不進這個函式。
    - `quotient(numerator, denominator)`：50 位有效數字、向零截斷，給「除法之後才由公式捨入」的地方用。
    - `rateFromPercent(percent)`：百分比捨入到小數兩位、中點遠離零，再移兩位小數點 (合併的加權費率，以及訂單與主檔表單輸入的百分比)。兩筆費率相同，或只有一筆的計費基準不是 0 時，合併沿用那個費率，不加權也不捨入 (使用者決定 (2026-12-23)，`01` 先改 Swift)；其餘的加權費率先以 `quotient` 算出加權值再乘 100 交給它，**不經 `ratio`**：先捨入到 10 位再捨入到兩位百分比會進位兩次，P 10,000,001 × 3.66% 與 S 9,999,999 × 3.67% 應得 `0.0366`，經 `ratio` 會得到 `0.0367` (依第二輪架構審查 I3，數字為主對話以 Swift 實測)。
    - `wholePercent(part, whole)`：`quotient(part × 100, whole)` 往零捨去到整數，用於總覽的月目標百分比，再由公式夾在 0 到 100 (`01` 的「月目標進度以十進位計算後捨去小數」)。
    - `rounded(amount, FeeRounding)` 與報價的進位到 10 元 (`roundedUpToTens`)：負數的方向以 `decimal-arithmetic` 與 `fee-entry-editing` 錄下的 Swift 結果為準，不憑名稱推斷。
    - 除法後才由公式捨入的商 (報價建議售價的 `subtotal / availableShare / 10`、外幣換算 `金額 / rate`)：Kotlin 以 `quotient` 計算商 (與 Swift 截斷的方向相同)，再依公式捨入；fixture 比對最終值。外幣換算只除一次 (快照以來源幣別為基準時改為只乘一次)，不先算匯率倒數；換算寫成 `:domain` 的一個公開函式，匯率頁在 `10` 使用同一個；以國外刷卡支付金額計算的費用，商品與當地運費先相加再換算，不分開換算後相加 (使用者決定 (2026-12-23)，取代 2026-12-22 的「匯率換算不改」，`01` 先改 Swift)：倒數相乘或分開換算會讓整數金額略小，尾數捨去的費用因此少 1 元。帳本金額的商在兩種截斷下取整的結果相同 (推論，由 `quote-pricing` 的案例實測)；以匯率換算、沒有再捨入的金額 (商品與當地運費折合新台幣、小計、成本、獲利)，依 `01` 的錄製規則兩端都捨入到小數 4 位再比較。
    - 費用取整：先捨入到小數 10 位 (中點遠離零)，再依無條件進位、四捨五入或捨去取整；不取整的費用不捨入 (使用者決定 (2026-12-23)，`01` 先改 Swift)。換算除不盡時基準金額是截斷值，直接捨去會少 1 元 (15,708 日圓以 4.7124 換算、1.5% 應為 50 元)。寫在 `:core-model` 的費用取整函式，訂單與報價共用。
    - 顯示用比例 (`Double`) 以 `quotient` 的結果轉成 `Double`。
  - 位數一律以小數位數 (scale) 表達，不用 `DecimalMode.decimalPrecision` 代替：後者是有效位數，寫成 10 位時 `7/3` 與 `1/30` 的結果都錯，`2/3` 卻照樣通過。
  - `LedgerDecimal` 的回傳值不帶 `DecimalMode`：依 `kotlin-multiplatform-bignum` 文件，建立時帶著的模式會套用到之後的運算，後面的加乘會悄悄被截到那個精度。回傳前重建成不帶模式的值 (寫法 apply 時以 Context7 確認)，並以「除法結果再乘大數仍精確」的測試鎖住。
  - 公式程式碼不直接寫 `DecimalMode(...)`，也不呼叫 `BigDecimal` 的 `divide`，一律經 `LedgerDecimal`。
- 驗證值用能分辨截斷、捨入、位數與中點規則的 `2/3`、`1/6`、`137/1290` 與負數，加上 `7/3`、`1/30`、`±1/20000000000` 與 `12345678905/100000000000` (後五組分得出有效位數寫錯與中點取偶數)，期望值是 `decimal-arithmetic` 主題由 Swift 錄下的結果，不由 Kotlin 自己斷言。
- 比對規則：`Decimal` 欄位以正規化字串完全相等比較；比例欄位已是捨入後的值，月目標百分比是整數，同樣完全相等。`Double` 的顯示用比例以相對誤差不超過 `1e-12` 比對：它們只用來畫長條與走勢圖的寬度，Swift 端由 `NSDecimalNumber.doubleValue` 轉換，與 Kotlin 的 `BigDecimal.doubleValue` 在最後一個二進位位數可能不同。若比對在未經捨入、`01` 的錄製規則也沒涵蓋的除法中間值上不同，停下來把案例與兩端的值寫進紀錄，請使用者決定，不自行放寬；財務公式與其驗收標準由使用者定奪。
- 決策來源：捨入規則與月目標百分比的算法是使用者決定 (2026-12-22)；`LedgerDecimal` 的函式分法、50 位截斷的中間精度與 `Double` 的容許誤差是主對話代選；加權費率不經 `ratio`、回傳值不帶模式依第二輪架構審查 I3。50 位的理由：帳本金額的整數部分只有十幾位，50 位讓取整與判斷中點所需的位數遠在精度內，成本可忽略。未採用的方向 (使用者未選)：Kotlin 逐位模擬 `NSDecimal` 的 128 位尾數演算法 (成本高，而且把 Foundation 的實作細節變成跨平台規格)；金額相等、比例只比前 N 位 (合併費率的 1 元差仍在)。

### 名稱排序經注入的 NameCollator

- `:core-model` 宣告 `interface NameCollator { fun compare(lhs: String, rhs: String): Int }`，`LookupNameOrdering`、開團的客戶分布，以及客戶列、分析類別與開團毛利排行的同分比較都以參數接收它，不在 `commonMain` 寫死排序規則。
- 客戶列與分析類別依金額降冪排序，金額相同時以注入的 `NameCollator` 比較名稱，結果為 0 時逐 code point 比較名稱 (使用者決定 (2026-12-22)；`01` 先改 Swift 並以同分案例錄製)。`:core-model` 提供 `compareCodePoints(lhs, rhs)`，以 UTF-8 位元組無號比較 (與 code point 順序相同)；不用 `String.compareTo`，它比 UTF-16 code unit，emoji 等代理對字元會排在 U+E000 到 U+FFFF 的字元之前，與 Swift 的 `unicodeScalars` 相反。`CustomerRows.build(orders, collator)`、類別彙總與開團毛利排行都接收 `NameCollator`；開團毛利排行在名稱也相同時改比編號的 UTF-8 位元組 (使用者決定 (2026-12-23)，`01` 先改 Swift 並以同分案例錄製)；`09` 起的驗收比對同分項目的順序 (依架構審查建議 I4)。
- iOS 的正式實作由本 change 在 `:core-model` 的 iosMain 以 `NSString.localizedStandardCompare` 完成 (`LocalizedStandardNameCollator`)，並在 `:bridge` iosMain 的 Koin 模組註冊；與 Swift 的 `LookupNameOrdering` 呼叫同一個 API，`05` 起的主檔排序直接正確，Swift adapter 不必重新排序。Android 在 `14` 以 ICU `Collator` 加數字排序實作。
- `commonTest` 提供 `NaturalAsciiCollator`：連續數字以數值比較，字母不分大小寫比較，只差大小寫時小寫在前 (與 `localizedStandardCompare` 對 ASCII 的實測順序一致)，讓 Android host 的對照測試有可用的排序。`iosSimulatorArm64` 的對照測試改用正式的 `LocalizedStandardNameCollator`，正式排序因此直接對過 fixture；另有一個測試確認兩者對 fixture 出現的所有名稱給出相同的順序。
- 決策來源：介面與注入主對話代定，理由見 proposal 的替代方案；大小寫與同分依架構審查建議 (I4、I5)；iOS 改在 iosMain 實作與逐 code point 比較依第二輪架構審查，寫法由主對話代選。未採用「由 Swift 類別實作」：多一個跨界物件、要到 `09` 才綁得上，Kotlin 測試也用不到正式排序。

### 名稱比對採 Unicode 正規等價

- 規則：公式與訂單值變換把兩個名稱視為相同，條件是它們正規等價；分組、同名費用對齊、付款方式與對帳狀態的比對、改名與移除開團都經 `:core-model` 的 `nameKey(name)` (正規化後的字串) 比較，不直接用 `==` 或以原字串當 `Map` 的鍵。輸出與保存的名稱維持原字串，分組時取第一筆出現的寫法，與 Swift 的 `Dictionary` 相同。
- `nameKey` 以 `expect`／`actual` 實作：iosMain 用 `NSString.decomposedStringWithCanonicalMapping` (分解形式)，androidMain 用 `java.text.Normalizer` 的 NFC；結果只用來比較，兩個平台的形式不必相同。iOS 不用組合形式：Foundation 不會把韓文音節與分開的尾音組合成一個字，和 Swift 的 `==` 不同 (`decisions.md` 的 M8)。測試在兩種 target 斷言「が」的 U+304C 與 `か` 加 U+3099、韓文音節的三種寫法視為同名，而且輸出保留原來的寫法。ASCII 的 fixture 測不到這條規則，所以要有獨立的單元測試。
- 資料庫的比對不在本 change：SQLite 以位元組比較，兩種寫法是不同的字串。`05` 的名稱查找與 `06` 的掃描 (把只差正規化形式的名稱列為重複) 依這條規則處理。
- 決策來源：依第二輪架構審查 Minor，規則與寫法由主對話代選。未採用「以 code unit 比較並接受差異」：混用兩種形式的客戶名在 iOS 換成 Kotlin 公式後會拆成兩列；「寫入時一律正規化成 NFC」：會改寫使用者的既有資料，`06` 匯入後的逐欄比對也會不符。

### 去空白經共用函式

- `:core-model` 提供一個去頭尾空白的函式，字元集合是 `CharacterSet.whitespacesAndNewlines` 實際包含的字元，由 iosTest 逐一比對每個 UTF-16 字元 (實作時發現 Apple 文件的描述沒有寫到 U+0009 與 U+200B，但實際包含，所以不照文件寫)。公式與訂單值變換一律經它，不直接用 Kotlin 的 `trim()`：`trim()` 依 `Char.isWhitespace()` 判斷，沒有文件保證兩邊的字元集合相同 (依架構審查建議 I5)。
- `order-mutation` 的備註案例含頭尾的空格、`\t`、`\n` 與全形空白 (U+3000)，以及只有這些字元的備註；備註不是名稱，不受 `01` 的「名稱只用 ASCII」規則約束，全形空白以 JSON 跳脫寫入。對帳狀態是主檔名稱，只用頭尾空格。
- 決策來源：主對話代選。未採用「Kotlin 直接用 `trim()`，靠 fixture 發現差異」：fixture 只涵蓋列出的字元，集合不同時其他字元的差異要到真實資料才出現。

### 日曆與時區以值傳入

- `:core-model` 依賴 `kotlinx-datetime` (版本在 apply 時以 Context7 查最新穩定版，並確認 `Instant` 是否已改用 `kotlin.time.Instant`)。公式接收 `LedgerCalendar(timeZone: TimeZone, firstWeekday: Int)` 與 `now: Instant`，不讀系統時區與時鐘；`firstWeekday` 沿用 Swift 的編號 (1 = 週日、2 = 週一)。
- 熱度圖照 Swift 現況在函式內固定以週一為一週的第一天，不使用傳入的 `firstWeekday`，這個行為在 Kotlin 程式碼註解寫明。`firstWeekday` 因此對 12 個主題的結果都沒有作用，保留是為了 `12` 的訂單篩選 (`OrderDatePeriod.thisWeek`)。
- 開團自動收單以結單日在傳入時區的隔天 00:00 為界，`now` 到了才轉為已收單。
- 訂單日期以 epoch 毫秒的 `Instant` 表示，與 fixture 的 `dateEpochMillis` 一致；Swift `Date` 轉毫秒一律捨去到整毫秒 (`01` 的規則)。
- 曆法：`LedgerCalendar` 只有時區與 `firstWeekday`，一律以西曆計算，與 `01` 的 fixture 一致。Swift 的總覽與分析用裝置曆法；遷移後固定以西曆計算 (使用者決定 (2026-12-22))，裝置設成農曆等曆法時月份邊界會改變，這個行為改變在 `10` 把總覽與分析換成 Kotlin 時發生。
- 決策來源：主對話代定；時間經注入是 root `CLAUDE.md` 的既有規則。

### fixture 在建置時轉成測試原始碼

- `shared/build-logic/` (`02` 建立) 新增 convention plugin `buyledger.parity-fixtures`：套用的模組取得自己負責的主題，`generateParityFixtures` 任務讀對應的 `shared/fixtures/parity/<主題>.json`，每個主題產生一個 Kotlin 檔 (內嵌 JSON 全文，寫法見下一點)，輸出到該模組的 `build/generated/parity/commonTest/kotlin` 並註冊為 `commonTest` 的原始碼目錄；任務的 input 是這些 JSON 檔，改動時重新產生。
- JSON 依行切成多段字串常數放進清單，每段不超過 30,000 位元組 (UTF-8)，載入時才以 `joinToString` 接回：JVM 的 class 檔限制單一字串常數最多 65,535 位元組，`insights-stats` (約 139 KB)、`order-summary` (約 80 KB) 與 `dashboard-stats` (約 66 KB) 都超過 (`01` 完成時實測)。不用 `+` 串接，編譯器會把常數相加再合併成一個。單行超過上限時任務失敗並指出檔名。`$` 與引號由產生器跳脫。
- 主題與模組的對應只寫一處：`shared/build-logic/` 的對應表 (和模組分層表相同，寫成有單元測試的類別) (`decimal-arithmetic` 對 `:core-model`，其餘 11 個對 `:domain`；`05` 的 `repository-scenarios` 之後對 `:data`)。根專案的 `checkParityFixtures` 任務 (掛在 `check` 底下) 在 `shared/fixtures/parity/` 有沒有對應、或對應到兩個模組的 JSON 檔時失敗並指出檔名 (對應表列的是負責驗證的模組；其他模組要讀同一份資料時，由需要它的 change 擴充)；其他目錄 (例如 `05` 的 `shared/fixtures/dataset/`) 不在範圍內。
- 每個模組的對照測試只計自己的主題：測試報告的案例數等於該模組各主題案例數的總和。原文的產生器讀整個目錄、只輸出到 `:domain`，`05` 加的主題會被 `:domain` 誤收而讓案例數對不上，`:data` 也取不到 fixture (依架構審查建議 M5)。
- `commonTest` 以 `kotlinx-serialization-json` 解析 (只加在測試相依)，每個主題一個測試類別，逐案例比較所有欄位，失敗訊息寫出主題、案例名與第一個不同的欄位路徑；公式拋出例外時同樣寫出主題與案例並繼續執行其他案例，沒有案例的對照檔算失敗。
- 每個主題的對照測試都在 Android host 與 `iosSimulatorArm64` 執行。
- 決策來源：主對話代定；convention plugin 與對應表依架構審查建議 M5，寫法由主對話代選。替代方案見 proposal。

### `02` 審查移交的項目

- **`:domain` 不可出現在 Swift 介面**：`checkSwiftInterface` 目前擋第三方套件、`BigDecimal`、`StateFlow` 與失去型別的泛型；公開宣告提到 `:domain` 的型別時，會多出名稱符合前綴的 `BuyLedgerSharedDomain` 模組而通過。本 change 加入 `:domain` 時把這個模組列為違規。
- **移除 `normalizeDecimalString`**：它只為了讓 Swift 測試比對兩端的正規化字串而公開。`decimal-arithmetic` 接上後，兩端各自以同一份對照資料比對字串，不需要這個入口；`:bridge` 只放組裝與轉呼叫的入口。
- **發版前先演練打包**：`02` 只驗證過 Release 建置，沒有實際執行 archive。出 2.6.0 之前先在 feature branch 執行一次 `upload-testflight.sh --export-only`，確認含 Kotlin 程式碼的 App 可以封存與匯出。
- 決策來源：依 `02` 的架構審查與程式碼審查建議，寫法由主對話代選。

### 新增 order-mutation 與 fee-entry-editing 主題

- `order-mutation`：訂單合併 (同付款方式、一方無卡、雙方無卡、費用同名合併與不同名並列、比例費用合併後的費率捨入 (含 P 10,000,001 × 3.66% 與 S 9,999,999 × 3.67% 得 `0.0366`，抓二次捨入)、兩筆費率相同與只有一筆有計費基準時沿用 3.666%、開團與類別聯集、備註合併的四個分支、照片串接的順序)、`rebuilt` 只覆寫指定欄位、各種改名與移除開團、付款方式旗標套用 (含頭尾有空格的對帳狀態)。`now` 與 `isCardless` 以輸入資料表示 (`nowEpochMillis`、`cardlessPaymentMethods` 名稱清單)；備註與照片沿用 `01` 的 `ParityOrder` 代號 (短字串與幾個 byte 的 Base64 代號)。
- `fee-entry-editing`：`combined(with:on:)`、`replacingValue(withPercentage:)` (含小數第三位為 5 的正負值)、`clampedToValidRange()`，以及負數金額套用三種捨入。
- 兩個主題由 Swift 在 `apps/ios/BuyLedgerTests/Parity/` 以 `01` 的錄製機制錄製與比對，規則與 `01` 的 10 個主題相同 (名稱只用 ASCII、Swift 公式改動時同一個 PR 重錄)。
- 決策來源：主對話代定；備註、照片與空白的案例依架構審查建議 I5。理由：`05` 的 repository 以這些變換寫入，`07` 的雙寫比對要求兩端寫入結果相同；沒有共同基準時，比對不符要到影子期才會發現。

### 報價與客戶列從呈現層抽成純函式

- Swift 的報價計算在 `QuoteFeature.State` 的計算屬性、客戶列在 `CustomerRow` 與 `CustomerRank`；Kotlin 端寫成 `:domain` 的純函式 (`QuotePricing.calculate(input)`、`CustomerRows.build(orders, collator)`)，輸入與輸出的欄位對應 `01` 錄製時使用的形狀。報價的外幣換算與建議售價的除法依「十進位運算以公式層的捨入為準」。
- Swift 端本 change 不重構 (維持現況)；`10` 與 `09` 換成共用 Store 時改呼叫 Kotlin 版本。
- 決策來源：主對話代定。

### Phase 1 收尾與 2.6.0

- 依 `kmp-migration-governance` 的「Each phase closes in a fixed order」(依架構審查建議 I10；原本先 archive、合併並刪除 phase branch，再改版號、上傳與實機確認，體積另開 PR，與 Spectra archive 的前提矛盾，實機確認失敗時也沒有承接的 change)：
  1. 本 change 的 PR (`kmp/phase-1-shared-foundation-04` → `features/kmp-3.0.0`) 最後一個提交改版號：`MARKETING_VERSION` 改為 `2.6.0`、`CURRENT_PROJECT_VERSION` 改為最大的 build tag 加 1 (先 `git fetch --tags`；續期用掉的 build 號只留在 tag；App 與兩個測試 target 同步)。PR 的 CI (含 `shared-tests`) 通過後合併，刪除 phase branch，Phase 1 結束。
  2. 在 `features/kmp-3.0.0` 以 `apps/ios/scripts/upload-testflight.sh` 上傳 (上傳前取得使用者確認；`01` 起腳本檢查分支與 `shared/` 的未提交變更)，在該提交標腳本印出的 `ios-v2.6.0-b<build>` tag。
  3. App Store Connect 處理完成後，確認沒有缺少 API 申報 (ITMS-91053) 的回報；有的話依回報更新 `PrivacyInfo.xcprivacy`，走修正分支 (依架構審查建議 M10：Kotlin runtime 與 Koin、`kotlinx-datetime` 可能用到需要申報理由的 API)。
  4. 2.6.0 不需要安裝前的裝置備份 (使用者決定 (2026-12-22)：沒有改 schema，只有之後新合併的訂單與新輸入的主檔費率精度不同)。使用者在有正式資料的手機上安裝，確認各分頁資料與 2.5.0 相同。
  5. 量測 (見下一點) 後，從 feature branch 切出短命分支，提交量測結果與 archive，以自己的 PR 合併。
- 實機確認失敗或要補隱私清單時，修正走 `kmp/phase-1-fix-<m>`，版號維持 2.6.0、只遞增 build 號；修好的 build 確認後才 archive。
- 量測：
  - App 體積：App Store Connect 該 build 的「App Store 檔案大小」頁，同一機型 (iPhone 17，頁面沒有時選最接近的機型並寫明) 2.5.0 (422) 與 2.6.0 的下載大小與安裝大小。
  - 啟動時間：`BuyLedgerUITests` 的 `LaunchPerformanceTests` 在同一台 iPhone 17 模擬器上，對 `ios-v2.5.0` (以 `git worktree add` 取出) 與 2.6.0 的提交各跑一次，記錄 `XCTApplicationLaunchMetric` 的平均值 (依架構審查建議 M10：`initKoin()` 在 `BuyLedgerApp.init` 同步執行，會帶進 Kotlin runtime 的初始化)。
  - 結果補進 `shared/README.md`「Swift Export 互通實測」表 (含日期、build 號與機型)。
- 回退目標是 2.5.0 (422)。開工閘門依「Every rollback target build stays installable」記錄它的上傳日與到期日 (上傳後 90 天)，預計 Phase 2 結束前會過期時依該需求續期。
- 決策來源：收尾順序與回退目標的期限是 `01` 的規格；體積與啟動時間的量法、隱私清單的檢查時點由主對話代選。

## Implementation Contract

- **對照結果**：`cd shared && ./gradlew :core-model:allTests :domain:allTests` (含 Android host 與 `iosSimulatorArm64`) 0 失敗；`:core-model` 執行的對照案例數等於 `decimal-arithmetic` 的案例數，`:domain` 等於其餘 11 個主題的案例總數 (以測試報告的數字與 `jq '[.cases[]] | length'` 加總比對)。
- **變異驗證**：暫時讓 Kotlin `OrderSummary` 的成本加總少加一項，`order-summary` 的對照測試失敗並指出案例與 `totalCost`；暫時把 `LedgerDecimal.ratio` 改成截斷，`decimal-arithmetic` 的 `2/3` 案例失敗；改成 10 位有效數字時 `7/3` 失敗；改成中點取偶數時 `12345678905/100000000000` 失敗；暫時讓加權費率經 `ratio`，`order-mutation` 的二次捨入案例失敗；還原後轉綠。
- **除法結果不帶模式**：`LedgerDecimal.ratio(2, 3)` 的結果乘以 `123456789012.3456` 等於 `82304526012.34562630041152`；`quotient(1, 3)` 加 `100000` 仍保留 50 位小數。
- **名稱排序與比對**：`iosSimulatorArm64` 的對照測試以 `LocalizedStandardNameCollator` 執行並通過；`compareCodePoints` 對 U+FF21 與 U+1F600 (前者 code point 較小) 給出前者在前；`nameKey` 對「が」的兩種寫法相同。
- **fixture 改動追蹤**：修改任一 fixture JSON 後重跑，對應模組的 `generateParityFixtures` 重新執行 (不是 up-to-date)，沒改動時為 up-to-date；在 `shared/fixtures/parity/` 暫放一個沒有對應的 JSON 檔，`./gradlew checkParityFixtures` 失敗並指出檔名。
- **大檔內嵌**：`generateParityFixtures` 的輸出沒有任何一段字串常數超過 30,000 位元組，`insights-stats` 在 Android host 編譯並讀回的內容與原檔逐位元組相同。
- **Swift 端**：`ParityFixtureTests` 含新的兩個主題，比對模式 0 失敗。
- **Swift 可見面**：`./gradlew :bridge:checkSwiftInterface` 通過，`shared/bridge/api/BuyLedgerShared.swift-api.txt` 除了移除 `normalizeDecimalString` 的 2 行以外與開工前相同 (沒有任何 `:domain` 或 `:core-model` 的宣告)。
- **注入、除法與去空白**：`grep -rn "Clock.System\|currentTimeZone\|currentSystemDefault\|Uuid.random" shared/domain/src/commonMain shared/core-model/src/commonMain` 沒有結果 (`kotlinx-datetime` 0.9 以 `TimeZoneContext.System.currentTimeZone()` 讀系統時區，舊名稱 `currentSystemDefault` 已棄用但還在) (Koin module 只在 `:bridge`)；`grep -rn "DecimalMode(\|\.divide(\|\.trim()" shared/domain/src/commonMain` 沒有結果，`shared/core-model/src/commonMain` 只在 `LedgerDecimal` 內出現 `DecimalMode(` 與 `.divide(`；`BigDecimal` 的 `/` 運算子由審查逐一確認沒有出現在 `LedgerDecimal` 以外。
- **2.6.0**：依固定順序完成：版號在本 change 的 PR 內；TestFlight 上有 2.6.0 build，提交有 `ios-v2.6.0-b<build>` tag；App Store Connect 沒有 ITMS-91053 的回報 (或已補隱私清單)；體積與啟動時間寫進 `shared/README.md`；archive 在使用者實機確認之後。
- **失敗模式**：Kotlin 解析 fixture 遇到未知的列舉值時，測試失敗並寫出主題、案例與值，不略過該案例；`CurrencyCode` 遇到預設五種以外的代碼時照常建構。
- **範圍外**：iOS 畫面、寫入規則、repository、Swift 可呼叫的公式 API (含 `07` 的診斷入口)。

## Risks / Trade-offs

- [未經捨入的除法中間值兩端位數不同] → 公式層已明訂捨入 (`01`)，以匯率換算的金額依 `01` 的錄製規則捨入到 4 位比較；比對時仍遇到未涵蓋的中間值不同，就停下來請使用者決定，不自行放寬。
- [`localizedStandardCompare` 與 ICU 的中文排序不完全相同] → 中文排序不做跨平台比對；iOS 的 iosMain 實作與 Swift 呼叫同一個 API，使用者看到的順序與 2.5.0 相同。
- [平台的名稱排序在同分比較上與 fixture 不同] → fixture 名稱限 ASCII 英數，測試用的 `NaturalAsciiCollator` 與 Swift 同向；中文名稱的同分順序由各平台的排序實作決定，不做跨平台比對。
- [公式搬到 Kotlin 後兩份實作並存到 Phase 4，期間 Swift 公式被修改] → `financial-formula-parity` 規定 Swift 公式改動須同一個 PR 重錄 fixture，Kotlin 測試會在同一個 PR 失敗，迫使兩邊一起改。
- [`kotlinx-datetime` 的時區資料與 iOS 系統時區資料版本不同] → fixture 只用 `Asia/Taipei` 與 `America/Los_Angeles`，不用歷史時區規則變動的日期；兩邊最可能不同的是 `America/Los_Angeles` 跨日光節約的 30 天區間與月底往回推整月，`01` 的涵蓋清單已有這兩類案例，以 fixture 實測。
- [某個公式漏用 `nameKey`、直接以原字串分組] → 審查時逐一核對分組與名稱比較的位置，並以含兩種寫法的單元測試涵蓋客戶列、費用合併與類別彙總；`06` 的掃描會顯示實際資料有沒有這類名稱。
- [去空白的字元集合與 Apple 文件描述不符] → 常見字元 (空格、tab、換行) 由 `order-mutation` 的備註案例守，其餘字元由 `:core-model` 的 iOS 測試逐一和系統的字元集合比對；失敗時以 iOS 實際包含的字元修正 Kotlin。
- [Kotlin runtime 讓啟動變慢] → 2.6.0 量測前後的啟動時間並寫進 README；是否在 `09` 之前處理由使用者決定。
- [App Store Connect 回報缺少 API 申報] → 依回報補 `PrivacyInfo.xcprivacy`，走 `kmp/phase-1-fix-<m>` 出新 build 號。

## Migration Plan

- 合併順序：本 change 的 PR (含版號) 合併後，Phase 1 的分支刪除，Phase 1 結束；2.6.0 從 feature branch 出，使用者實機確認後才 archive (以短命分支的 PR 合併)。
- 回退：revert 本 change 的 PR；2.6.0 有問題時使用者從 TestFlight 裝回 2.5.0 (422) (閘門已確認未過期)。資料不受影響：2.6.0 期間新合併的訂單與新輸入的主檔費率最多 4 位小數，2.5.0 照常讀取。

## Open Questions

沒有待決定的項目。客戶列與類別的同分依名稱排序、總覽與分析固定以西曆計算由使用者決定 (2026-12-22)；開團毛利排行的同分依名稱、再依編號，也已由使用者決定 (2026-12-23)。
