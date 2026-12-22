# 財務公式對照檔

這個目錄的 JSON 是同一組財務公式在兩個平台的共同基準。每個檔案記錄一個公式主題的多個案例：輸入，以及 Swift 現行實作算出的結果。Swift 端的測試以它確認公式沒有被無意改動；Kotlin 端 (`04-kmp-domain-parity` 之後) 讀同一份檔案，確認移植後逐位相同。

檔案由測試產生，**不要手改**：案例的輸入寫在 Swift 測試內，只改 JSON 會讓測試失敗。

## 主題

| 檔案 | 計算內容 | Swift 實作 |
| --- | --- | --- |
| `decimal-arithmetic.json` | 加、減、乘、除法後捨入到小數 10 位、百分比捨入、金額取整 | `Decimal+Extensions`、`FeeRounding` |
| `order-summary.json` | 收款、成本、費用、獲利與毛利率，含合併後的訂單 | `OrderSummary`、`LedgerOrder` |
| `fee-entry-resolution.json` | 新訂單、換訂單來源、換付款方式與新增費用時帶入的費用 | `OrderFeeEntryResolver` |
| `revenue-attribution.json` | 哪些訂單計入營收與類別，以及合併後的欄位 | `LedgerOrder` |
| `campaign-summary.json` | 開團的分貨、收款與到貨進度 | `CampaignSummary` |
| `dashboard-stats.json` | 本月統計、與上月的比較、月目標與近期訂單 | `DashboardStats` |
| `insights-stats.json` | 走勢、類別、成本結構、下單熱力圖與開團毛利排行 | `InsightsStats`、`InsightsHeatmap` |
| `quote-pricing.json` | 外幣換算、建議售價與預估獲利 | `QuoteFeature.State` |
| `customer-rows.json` | 客戶名單的彙總與排序 | `CustomerRow` |
| `campaign-auto-close.json` | 結單日隔天自動轉為已收單 | `Campaign` |

## 檔案形狀

```json
{
  "cases" : [
    {
      "expected" : { "margin" : "0.1062015504" },
      "input" : { "order" : { "chargedAmount" : "1290" } },
      "name" : "margin that does not terminate"
    }
  ],
  "formatVersion" : 1,
  "subject" : "order-summary"
}
```

- 物件的欄位依名稱排序，重錄時只有真的改變的值會出現在 diff。
- 欄位名與 Swift 型別相同，列舉用 raw value。
- 商品項目不含識別碼，它不影響任何結果。
- `photos` 是照片內容的 Base64 字串。
- `formatVersion` 在既有檔案的讀法改變時加 1，例如改了數值的寫法、欄位改名或移除；只增加案例、主題或結果欄位時不變。

### 輸入怎麼變成結果

公式的定義在 `openspec/specs/` 的 `order-financial-formula`、`order-fee-items`、`order-merge`、`quote-pricing-formula` 與 `analytics-trend-comparison`。輸入含多個步驟的主題，兩個平台要依同樣的順序計算：

- **`order-summary`**：有 `mergingOrder` 時先把它併入 `order` (以 `order` 的日期當作現在，沒有任何付款方式屬於無卡付款；同名費率依收款或刷卡金額加權並捨入到百分比兩位，另一筆沒有這項費用時它的費率視為 0；兩筆費率相同或只有一筆有基準金額時沿用有基準金額那一筆的費率，兩筆都沒有基準金額時用主訂單的；算法不同時改為固定金額並相加)，再套用 `paymentMethodFlags`，最後才算摘要。
- **`revenue-attribution`**：有 `merge` 時先合併 `primaryID` 與 `secondaryID` 兩筆，兩筆來源改為已合併，結果以 `resultID` 加入清單，再判斷歸屬。`mergedOrder` 是合併結果的全部欄位。
- **`fee-entry-resolution`**：依 `action` 對 `entries` 做一次操作，`target` 是選擇的訂單來源、付款方式或加入的費用項目；兩個名稱清單以操作後的狀態計算。
- **`quote-pricing`**：外幣金額直接除以匯率，不可以先算匯率倒數再相乘；國外刷卡支付金額是商品與當地運費先相加再除一次，費用以它計算。兩種寫法的差別只有 1e-36，但尾數捨去的費用會差 1 元。`base` 是匯率表的基準幣別，`rates` 是 1 元基準幣別可換多少各幣別；基準是來源幣別時改為乘上新台幣匯率。小計用相加後換算的金額，成本拆解的商品與當地運費各自換算。
- **費用的取整** (所有含費用的主題)：會取整的費用先捨入到小數 10 位再取整，`unrounded` 照原值；換算除不盡時才不會少 1 元。
- **`decimal-arithmetic`**：`roundPercentage` 的輸入與結果都是百分比 (`3.666` 代表 3.666%)，`roundAmount` 依 `rounding` 取整。

### 欄位的意義

- **成本區塊的 `id`**：`itemCost`、`domesticShipping`、`internationalShipping`、`foreignDomesticShipping`，費用為 `fee:<費用名稱>`；排列順序就是畫面的順序。
- **`heroMessage`** (報價)：依序判斷 `rateUnavailable` (沒有可用匯率)、`marginTooHigh` (費用與毛利用盡可用比例)、`noEstimate` (建議售價為 0)，都不是時為 `estimate`。
- **熱力圖**：`week` 為 0 到 7，7 是本週；`weekday` 為 0 到 6，0 是週一。每週固定從週一開始，不受 `firstWeekday` 影響。
- **`ratio`**：相對於第一名的比例，夾在 0 到 1；第一名沒有獲利時全部為 0。

### 數值

- **金額、費率與比例是字串**：一般記數法、`.` 為小數點、負數前綴 `-`，不用指數與千分位，不留尾端的 0，零與負零都寫 `0`。
- **讀取時整個字串都要符合** `-?[0-9]+(\.[0-9]+)?`，有效數字不超過 38 位；不符合就要失敗，不可以只取開頭能解析或放得下的部分。
- **毛利率與成長率**捨入到小數 10 位，剛好一半時遠離零。
- **報價中由外幣換算出的金額**捨入到小數 4 位再記錄，比對時兩邊都要先做同樣的捨入：外幣除以匯率可能除不盡，位數因實作而不同。`suggestedTWD`、`displayedSuggestedTWD`、`estimatedMarginPercent` 與 `availableShare` 照公式的結果記錄。
- **JSON 數字的比例**只用於進度條與走勢圖 (`goalProgress`、`receivedRatio`、`deliveryRatio`、`ratio`、`sparkline`)，以浮點數計算，不是金額。比對時容許相對誤差 `1e-12`，整數要完全相同。
- **不存在的值**寫 `null`，例如上月營收為 0 時的成長率。欄位一定會出現，不會省略。
- 輸入的金額、費率與匯率最多 5 位小數、12 位整數，兩個平台的加、減、乘才會都是精確值。

### 時間

- 時間點是 Unix epoch 起算的整數毫秒，欄位名以 `EpochMillis` 結尾；不滿一毫秒的部分向下捨去。
- 結果取決於現在時間或曆法的主題，輸入帶 `nowEpochMillis`、`timeZone` (IANA 名稱) 與 `firstWeekday` (1 為週日、2 為週一)，一律以西曆計算。

### 名稱與排序

- 名稱只用英數與空白，同一個案例內沒有只差大小寫的名稱，排序才不會隨裝置語系改變。
- 名稱依數字自然排序：`Item 2` 在 `Item 10` 之前。
- 客戶列、類別與開團毛利排行的金額相同時依名稱排列，開團名稱也相同時依編號；訂單日期相同時依編號。編號以 UTF-8 位元組比較。

## 執行

指令從 repo 根目錄執行，模擬器識別碼以 `mobilebuildmcp simulator list` 查詢。測試直接讀寫 repo 內的檔案，只能在模擬器執行。

比對 (平常與 CI)：

```bash
mobilebuildmcp simulator test \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedger \
  --simulator-id <模擬器識別碼> \
  --extra-args -only-testing:BuyLedgerTests/ParityFixtureTests
```

重錄 (先重寫全部檔案，再比對一次)：

```bash
mobilebuildmcp simulator test \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedger \
  --simulator-id <模擬器識別碼> \
  --extra-args -only-testing:BuyLedgerTests/ParityFixtureTests \
  --json '{"testRunnerEnv":{"BL_RECORD_PARITY_FIXTURES":"1"}}'
```

失敗訊息會指出主題、案例與第一個不同的欄位。

## 修改公式或案例

- **改了 Swift 公式，就在同一個 PR 重錄**，並在 PR 說明列出哪些期望值改變、為什麼。沒有預期的改變表示公式被無意改動。
- **新增案例**寫在 `apps/ios/BuyLedgerTests/Parity/Subjects/` 對應主題的 `cases`，再重錄。
- **新增主題**：新增一個 `ParitySubjectProtocol` 的實作，在 `ParityFixtureTests` 加一個測試，並更新上面的表格。
