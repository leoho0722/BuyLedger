# 財務公式與寫入結果的對照檔

這個目錄的 JSON 是同一組財務公式與資料寫入規則在兩個平台的共同基準。每個檔案記錄一個主題的多個案例：輸入，以及 Swift 實作的結果。Swift 端的測試以它確認行為沒有被無意改動；Kotlin 端讀同一份檔案，確認移植後逐位相同。Swift 實作已移除的主題只剩 Kotlin 端驗證，檔案保留為基準。

檔案由測試產生，**不要手改**：案例的輸入寫在 Swift 測試內，只改 JSON 會讓測試失敗。Swift 實作已移除的主題不再重錄，修改方式見「修改公式或案例」。

例外是 Swift 實作已經隨畫面或寫入移除的主題 (下表的 Swift 實作寫「已移除」)：期望值是移除當下的 Swift 結果，之後由 Kotlin 驗證，案例與期望值直接在 JSON 修改。其中 `customer-rows` 與 `insights-stats` 另由 iOS 端的 `CustomersStoreParityTests`、`InsightsStoreParityTests` 經共用 Store 讀出同一批案例；`dashboard-stats`、`fee-entry-resolution`、`quote-pricing` 與 `repository-scenarios` 只由 Kotlin 驗證。案例數登記在 `shared/build-logic/` 的 `ParityFixtures`，不符時 `./gradlew check` 失敗，案例才不會無意間變少。

## 主題

| 檔案 | 計算內容 | Swift 實作 |
| --- | --- | --- |
| `decimal-arithmetic.json` | 加、減、乘、除法後捨入到小數 10 位、百分比捨入、金額取整 | `Decimal+Extensions`、`FeeRounding` |
| `order-summary.json` | 收款、成本、費用、獲利與毛利率，含合併後的訂單 | `OrderSummary`、`LedgerOrder` |
| `fee-entry-resolution.json` | 新訂單、換訂單來源、換付款方式與新增費用時帶入的費用 | 已移除，由 Kotlin 的 `OrderFeeEntryResolver` 計算 |
| `revenue-attribution.json` | 哪些訂單計入營收與類別，以及合併後的欄位 | `LedgerOrder` |
| `campaign-summary.json` | 開團的分貨、收款與到貨進度 | 已移除，由 Kotlin 的 `CampaignSummary` 計算 |
| `dashboard-stats.json` | 本月統計、與上月的比較、月目標與近期訂單 | 已移除，由 Kotlin 的 `DashboardStats` 計算 |
| `insights-stats.json` | 走勢、類別、成本結構、下單熱力圖與開團毛利排行 | 已移除，由 Kotlin 的 `InsightsStats` 與 `InsightsHeatmap` 計算 |
| `quote-pricing.json` | 外幣換算、建議售價與預估獲利 | 已移除，由 Kotlin 的 `QuotePricing` 計算 |
| `customer-rows.json` | 客戶名單的彙總與排序 | 已移除，由 Kotlin 的 `CustomerRow` 計算 |
| `order-search-subtotal.json` | 訂單清單的搜尋文字與各項商品的小計 | `LedgerOrder`、`LedgerOrderItem` |
| `campaign-auto-close.json` | 結單日隔天自動轉為已收單 | `Campaign` |
| `order-mutation.json` | 訂單合併、覆寫欄位、各種改名、移除開團與套用付款方式旗標 | `LedgerOrder`、`OrderFeeEntry` |
| `fee-entry-editing.json` | 兩筆費用合併、輸入百分比、夾在有效範圍與金額取整 | `OrderFeeEntry`、`FeeRounding` |
| `repository-scenarios.json` | 訂單、開團與主檔的每個讀寫操作的回傳內容，以及操作後的整份帳本 | 已移除，由 Kotlin 的 `OrderRepository`、`CampaignRepository` 與 `LookupRepository` 計算 |

## 主題與 Kotlin 模組

`decimal-arithmetic` 由 `:core-model` 驗證，`repository-scenarios` 由 `:data` 驗證，其餘主題由 `:domain` 驗證。每個主題由負責模組的一個測試型別計算，型別名稱是主題的大駝峰加上 `Parity`，例如 `order-summary` 是 `OrderSummaryParity`，縮寫的寫法見 `shared/CLAUDE.md` 的「命名」，套件是 `com.leoho.buyledger.shared.parity`；測試類別由建置時產生。

對應寫在 `shared/build-logic/` 的 `ParityFixtures`，新增對照檔時要一起加，沒有對應或對應到兩個模組的檔案會讓 `./gradlew check` 失敗。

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
- ASCII 以外的字元與 U+007F 寫成小寫十六進位的跳脫，例如全形空白是 `\u3000`，超過 U+FFFF 的字元寫成兩個，肉眼才看得出不可見的字元；比對以解析後的內容進行。
- `formatVersion` 在既有檔案的讀法改變時加 1，例如改了數值的寫法、欄位改名或移除；只增加案例、主題或結果欄位時不變。

### 輸入怎麼變成結果

公式的定義在 `openspec/specs/` 的 `order-financial-formula`、`order-fee-items`、`order-merge`、`quote-pricing-formula` 與 `analytics-trend-comparison`。輸入含多個步驟的主題，兩個平台要依同樣的順序計算：

- **`order-summary`**：有 `mergingOrder` 時先把它併入 `order` (以 `order` 的日期當作現在，沒有任何付款方式屬於無卡付款；同名費率依收款或刷卡金額加權並捨入到百分比兩位，另一筆沒有這項費用時它的費率視為 0；兩筆費率相同或只有一筆有基準金額時沿用有基準金額那一筆的費率，兩筆都沒有基準金額時用主訂單的；算法不同時改為固定金額並相加)，再套用 `paymentMethodFlags`，最後才算摘要。
- **`order-search-subtotal`**：`searchableText` 是訂單編號、客戶名稱、客戶縮寫、訂單來源、幣別代碼、各個類別與各項商品名稱依序以半形空格連接 (空字串一樣占一格)，再逐字轉成小寫，不依前後文 (字尾的 Σ 也轉成 σ)；`subtotals` 依商品順序，各是單價乘以數量，不捨入。名稱可以是任何文字。
- **`revenue-attribution`**：有 `merge` 時先合併 `primaryID` 與 `secondaryID` 兩筆，兩筆來源改為已合併，結果以 `resultID` 加入清單，再判斷歸屬。`mergedOrder` 是合併結果的全部欄位。
- **`fee-entry-resolution`**：依 `action` 對 `entries` 做一次操作，`target` 是選擇的訂單來源、付款方式或加入的費用項目；兩個名稱清單以操作後的狀態計算。
- **`order-mutation`**：依 `action` 對 `order` 做一次操作，結果的 `order` 是操作後的完整訂單，沒有預期改變的欄位也要相同；用不到的欄位為 `null`。
  - `merge`：`order` 是主訂單，`secondaryOrder` 是副訂單，`nowEpochMillis` 是合併當下的時間，`cardlessPaymentMethods` 是屬於無卡付款的付款方式名稱。費用的合併同 `order-summary` 的 `mergingOrder`；金額相加，商品項目與照片以主訂單在前串接，開團與類別依第一次出現的順序取聯集；結果的編號為空字串，`mergedSourceIDs` 是兩筆訂單的編號。付款方式與對帳狀態只有在副訂單是無卡付款而主訂單不是時取副訂單，其餘取主訂單。備註先去掉頭尾空白再合併：兩邊都有時以獨立一行的 `----------` 連接，只有一邊有時取那一邊，都沒有時為空字串。
  - `rebuild`：只覆寫 `rebuild` 內有值的欄位。
  - `renamePaymentMethod`、`renameOrderSource`、`renameReconciliationStatus`：`name` 是新名稱。
  - `renameCategory`、`renameCampaign`、`renameFeeItem`：把 `oldName` 換成 `newName`；費用改名後撞到同名費用時合併，結果留在保留那筆的位置。
  - `removeCampaign`：`name` 是要移除的開團。
  - `applyPaymentMethodFlags`：依 `paymentMethodFlags` 正規化折抵、補款與對帳狀態。
- **`repository-scenarios`**：先把 `dataset` 寫入空的資料庫，再依序執行 `operations`；鍵是操作的名稱，和 Kotlin 的 repository 函式相同。`results` 是每個操作的回傳內容，`snapshot` 是全部操作之後的整份帳本。
  - 訂單、開團、主檔與提醒以一行 JSON 表示，沒有多餘的空白，也不含換行；欄位的順序與數值、時間的寫法固定，由 `:data` 測試的 `DatasetSerialization.kt` 產生。`snapshot` 依種類分組 (商品類別、付款方式、訂單來源、對帳狀態、費用項目、開團、提醒、訂單)，同一種依名稱或編號的 code point 排序。`results` 的訂單不含照片。
  - 訂單清單與開團保留回傳的順序；連帶更新的訂單與提醒的順序沒有意義，依編號排序後記錄。
  - 不放只差 Unicode 寫法的名稱，也不放寫入時被拒絕的開團與提醒 (基底過期、名稱重複、開團不存在)，由 Kotlin 的單元測試驗證。
- **`fee-entry-editing`**：依 `action` 對費用做一次操作，用不到的欄位為 `null`。`combine` 把 `mergedEntry` 併入 `entry`，兩筆的金額以 `bases` 的國外刷卡支付金額與收款金額計算；`replaceWithPercentage` 以 `percentage` (4.56 代表 4.56%) 換掉 `entry` 的數值，不夾限；`clampToValidRange` 把 `entry` 夾在有效範圍，這三種的結果是 `entry`。`roundAmount` 把 `amount` 依 `rounding` 取整，結果是 `amount`。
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

- 名稱 (含對帳狀態) 只用英數與半形空格，同一個案例內沒有只差大小寫的名稱，排序才不會隨裝置語系改變。
- 備註 (`notes`) 另可含全形空白 (U+3000)，案例才涵蓋去頭尾空白的字元；編號、照片與時區只用 ASCII。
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

重錄 (先重寫 Swift 仍有實作的檔案，再比對一次)：

```bash
mobilebuildmcp simulator test \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedger \
  --simulator-id <模擬器識別碼> \
  --extra-args -only-testing:BuyLedgerTests/ParityFixtureTests \
  --json '{"testRunnerEnv":{"BL_RECORD_PARITY_FIXTURES":"1"}}'
```

Kotlin 端在 `shared/` 執行，Android host 與 iOS 模擬器兩種 target 都會跑：

```bash
cd shared && ./gradlew :core-model:allTests :domain:allTests :data:allTests
```

失敗訊息會指出主題、案例與第一個不同的欄位。

## 修改公式或案例

- **改了 Swift 公式，就在同一個 PR 重錄**，並在 PR 說明列出哪些期望值改變、為什麼。沒有預期的改變表示公式被無意改動。
- **Swift 實作已移除的主題** (`campaign-summary`、`customer-rows`、`dashboard-stats`、`fee-entry-resolution`、`insights-stats`、`quote-pricing`、`repository-scenarios`)：公式的決定有紀錄時才改期望值，Kotlin 實作與 JSON 在同一個 PR 一起改；案例數登記在 `ParityFixtures`，增減案例時一起改。
- **新增案例** (Swift 仍有實作的主題) 寫在 `apps/ios/BuyLedgerTests/Parity/Subjects/` 對應主題的 `cases`，再重錄。
- **新增主題** (Swift 有實作時)：Swift 端新增一個 `ParitySubjectProtocol` 的實作，並在 `ParityFixtureTests` 加一個測試；Kotlin 端在 `ParityFixtures` 的對應表加上它，並在負責的模組寫 `<主題>Parity`。最後更新上面的表格。
