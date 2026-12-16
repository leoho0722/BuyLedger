## Context

自訂費用項目依 Spectra v3.1.0 的規模檢查拆成四個依序串接的 change，使用者 2026-11-17 選定；本 change 原名 `custom-fee-items`，拆分後只保留最後一段，並改名為 `04-remove-legacy-fee-fields`：

| change | 內容 |
| --- | --- |
| `01-fee-prep-refactor` | 行為不變的整理 |
| `02-fee-items-and-lookups` | 費用型別與金額計算、V18 遷移、主檔資料與管理畫面、種子資料 |
| `03-order-quote-fee-entries` | 訂單公式、成本圖表、合併、訂單編輯與報價改用費用清單 |
| `04-remove-legacy-fee-fields` (本 change) | 移除貨到付款旗標與舊費率欄位、V19 |

本 change 在 `03-order-quote-fee-entries` archive 之後開始，假設前三段已完成：訂單、報價、合併與圖表都只讀 `feeEntries`；V18 是 target，V17 已凍結為 shadow，`SchemaShapeGuardTests` 鎖住 V15 至 V18 的字面值；V17 → V18 的回填計算與「只補空的」寫回可以經 `FeeBackfillRecords.fillMissing(in:)` 重用 (`02-ios-dev-kit-namespace-members` 已把原 `FeeBackfill.swift` 的回填純函式併進 `Core/Persistence/Database/FeeBackfillRecords.swift`，成為它的 private 成員；回填測試改經 `fillMissing(in:)` 驗證，資料列建構集中在 `FeeBackfillRecordsTestSupport`)；`LedgerOrder.feeEntries` 仍是帶預設值 `[]` 的 `var`；貨到付款旗標仍存在但不影響獲利；`LedgerOrder.fixture` 仍接受舊費率參數。派工前主對話以 `git log` 與這些型別確認前提仍成立。

下列決策原本寫在 `custom-fee-items` 的 design，經過四輪提案審查 (t1w 為 opus-xhigh-reviewer、t1x 為 fable-arch-reviewer)；拆分後屬於前三段的決策已移到各自的 design，這裡只留收縮與 V19 的部分，決策來源沿用原紀錄。

## Goals / Non-Goals

**Goals:**

- 付款方式不再有沒有作用的貨到付款旗標。
- 訂單不再保留被費用清單取代的三個費率欄位，schema 由 V19 移除，回填沒做完的 store 也不會遺失費率。
- 所有建構點都明確給出費用清單，由編譯器把關。

**Non-Goals:**

- 不改無卡、銀行匯款旗標的語意與既有回溯重算規則。
- 不改費用項目、訂單公式、報價與圖表 (前三段已完成)。
- 不處理 CloudKit 同步啟用後的遷移評估。

## Decisions

### 移除貨到付款旗標

貨到付款旗標唯一的作用是決定運費要不要計入成本。運費改成一律計入之後，這個旗標就沒有作用了，因此從付款方式主檔、訂單、付款方式編輯畫面與回溯重算中移除。無卡與銀行匯款旗標維持不變。

決策來源：使用者。

`03-order-quote-fee-entries` 改用新公式後，旗標已經不影響獲利；本 change 移除旗標、開關、徽章與回溯重算的貨到付款部分，資料欄位由 V19 移除。

### Schema V19 移除舊欄位並補救未完成的回填

V18 的 `OrderRecord` 與 `PaymentMethodRecord` 先凍結為 shadow (`OrderSourceRecord`、`FeeItemRecord` 在 V18 與 V19 同形狀，維持引用 top-level)，`SchemaShapeGuardTests` 裡 V15 至 V18 的字面值不得修改；新增 V19 為 target 並移除舊欄位；V17 → V18 階段內的讀寫改引用 V18 shadow，`PersistenceContainer` 指向的 schema 改到 V19。

- **V18 → V19 (`.custom`)**：移除 `OrderRecord` 的三個費率與 `isCashOnDelivery`，以及 `PaymentMethodRecord.isCashOnDelivery`。回填的 `save()` 和 V17 → V18 的形狀變更不在同一筆交易：回填失敗或 App 在回填中被終止時，store 可能已是 V18 (未實測)，下次啟動只剩 V18 → V19，會直接移除來源欄位，而且不會有任何錯誤。所以這個階段用 `.custom`，`willMigrate` (仍讀得到舊欄位) 在「沒有任何費用項目記錄」時重跑同一個回填純函式，再移除欄位。成功的回填一定會建立三個費用項目，V18 也不單獨發版，所以在使用者裝置上這個條件等同「回填沒有完成」，訂單費率都是 0 的 store 也涵蓋在內。兩個階段寫回時都只補空的：只寫入沒有費用清單的訂單、沒有設定的訂單來源，主檔記錄只補缺的。開發裝置上跑過 V18 版本又手動刪光費用項目時會重跑，但只補空的，不會蓋掉已編輯的費用清單。新增非 optional 陣列欄位能否由 lightweight 部分補上預設值沒有實測過，以 `02-fee-items-and-lookups` 的落地 store 測試為準。

決策來源：分 V18／V19 兩版由主對話採納 t1x 第二輪建議；V18 → V19 以 `.custom` 補救未完成的回填由主對話採納 t1x 第三輪建議；補救條件只看費用項目記錄、寫回只補空的由主對話採納 t1w 第三輪建議；V18 與 V19 分屬 `02-fee-items-and-lookups` 與本 change、兩者同一次發版由使用者 2026-11-17 決定。

### 收縮階段的順序：先改呼叫端，最後移除欄位

先移除貨到付款旗標的功能 (1.1、1.2)，再分批把測試的呼叫端改成費用清單 (2.1 至 2.3：`Features/Orders/`、其他 `Features/`、最後是 fixture 與 `Support/` 的簽名)，所有呼叫端改完才移除 `LedgerOrder` 與 record 的欄位 (3.1)。每一批結束時建置成功、受影響的測試全過。3.1 同時把 `LedgerOrder.feeEntries` 改成沒有預設值的 `let`：擴充期間的預設值 `[]` 讓漏傳的建構點被靜默清空，改成必填後由編譯器找出所有建構點逐一明確傳入。

決策來源：先擴充後收縮的順序由主對話決定；`feeEntries` 在收縮時改回必填由主對話代選 (使用者指示移除 codegen 後的寫法)。

### 字串目錄與 identifier 由主對話統一寫入

`Localizable.xcstrings` 只有一個檔，identifier 也集中在 `BuyLedgerAccessibilityIDs/`。實作者移除某個 key 或 identifier 常數 (例如貨到付款的開關、徽章文字與 `paymentMethodCashOnDeliveryToggle`) 的最後一處使用時，在回報裡列出，由主對話 grep 確認沒有其他引用後刪除。`.claude/rules/` 與 `CLAUDE.md` 也比照辦理。`LocalizationCatalogTests` 只看 `extractionState`，命令列建置不會把不再使用的 key 標成 stale，留著不刪的話，下次用 Xcode 建置才會轉紅。

決策來源：主對話採納 t1x 第二輪建議；規則文件比照辦理採納 t1x 第三輪建議。

### 拆成四個依序串接的 change

待辦 task 原本共 37 項 (2026-11-17 以 `spectra list` 實測)，超過 Spectra v3.1.0 規模檢查的上限 15 項，且橫跨主檔管理重構、schema 遷移、報價與分析頁，因此拆成上表四個 change。拆分時另外確定：

- **依賴**：01 → 02 → 03 → 04。
- **同一次發版**：02 至 04 之間不出 TestFlight。V18 → V19 的補救條件「沒有任何費用項目記錄」只在 V18 不單獨發版時才等同「回填沒有完成」。
- **UI 測試**：每個 change 收尾時 UI 測試要全綠；各 change 改寫自己弄壞的既有 UI 測試，新行為的 UI Automation 驗收放在引入行為的 change。本 change 只處理貨到付款開關留下的 Page Object 方法與 identifier。
- **種子資料**：原本排在本 change 的種子資料費用設定 (原 8.6) 移到 `02-fee-items-and-lookups`，因為主檔管理與訂單編輯的 UI 測試都要用；種子訂單的費用清單由 `03-order-quote-fee-entries` 轉換。
- **spec**：每條需求只在一個 change 新增；跨 change 修改同一條既有需求時，後面的 change 寫入累積後的全文。V19 的部分改成本 change 新增的「Replaced fee fields and the cash-on-delivery flag are removed after every reader uses fee entries」，不修改 02 新增的遷移需求。
- **估計**：1.1 與 4.2 估計各超過 1 小時 (未實測，以派工到勾選的時間確認)；拆分決策只依實測的任務數，不依賴這個估計。

決策來源：拆成四個由使用者決定 (主對話提出四個與六個兩種拆法)；UI 驗收跟著功能放由使用者決定；種子資料移到 02 與 spec 的分配方式由主對話決定。

## Implementation Contract

**行為**

- 付款方式編輯畫面與選擇器內嵌的編輯器不再有「貨到付款」開關，主檔列不再顯示貨到付款徽章。
- 更新 App 後，既有 store 升級到 V19：獲利與費用清單不變，舊費率與貨到付款旗標的資料被移除；從 V17 直接升級、或停在回填沒做完的 V18，結果都相同。

**介面與資料形狀**

- `PaymentMethodInfo`、`PaymentMethodFlags`：移除 `isCashOnDelivery`。
- `LedgerOrder`：移除 `cardFeeRate`、`platformFeeRate`、`paymentFeeRate`、`isCashOnDelivery`；`feeEntries` 改成沒有預設值的 `let`。
- 持久化：V19 為 target；`OrderRecord` 移除四個舊欄位，`PaymentMethodRecord` 移除 `isCashOnDelivery`；V18 的這兩個 record 凍結為 shadow。
- `LedgerOrder.fixture` 與 `Support/` 的 helper 不再接受舊費率與 `isCashOnDelivery`。

**失敗模式**

- 遷移失敗：沿用現有機制，保留原始 store 檔並顯示阻斷式復原畫面。
- V17 → V18 的回填沒有完成就中斷：store 可能已是 V18，下次啟動由 V18 → V19 的 `willMigrate` 偵測並重跑回填。

**驗收標準**

- `grep -rnE 'cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 只剩 `BuyLedgerSchema.swift` 的 shadow 與遷移階段、`FeeBackfillRecords.swift` (回填輸入列沿用舊欄位名)，以及測試的 `SchemaMigrationTests.swift`、`FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift`、`SchemaShapeGuardTests.swift`。
- `SchemaMigrationTests` 涵蓋 V17 → V19、未完成回填的 V18 store (含費率全為 0)、已有費用項目的 V18 store 不重跑，`SchemaShapeGuardTests` 涵蓋 V19。
- 完整單元測試與兩台模擬器的完整 UI 測試 0 失敗；以 V17 的 store 實測升級到 V19。

**範圍**

- 範圍內：移除貨到付款旗標、測試呼叫端改用費用清單、V19、文件同步、完整回歸與審查。
- 範圍外：前三段的功能 (費用項目、主檔畫面、訂單公式、訂單編輯、報價、合併、圖表)；CloudKit 同步；主檔改用穩定識別碼。

## Risks / Trade-offs

- [移除欄位的 stage 種類沒有既有證據] → V19 以落地 store 測試鎖住結果與 stage 種類，不憑文件推論。
- [既有訂單的獲利在這次發版會改變 (03 的新公式)] → 這是使用者確認過的修正；02 至 04 一起發版，發版說明寫明原因。
- [回填重跑的條件在開發裝置上可能誤觸 (跑過 V18 版本又手動刪光費用項目)] → 重跑只補空的，不會蓋掉已編輯的費用清單。

## Migration Plan

1. 發版前在測試裝置以 V17 的 store 升級到 V19 驗證：主檔出現三個費用項目、組合與費率正確，既有訂單的費用清單和重算後的獲利符合預期。
2. 回滾：V19 → V17 沒有反向遷移；發版後如需回滾，只能修正後再發新版本。發版前的落地 store 遷移測試是主要防線。
3. 發版說明寫明：獲利會照新公式重算 (運費一律計入、刷卡費改基準)，以及主檔的預設費率取自最近一張訂單。
