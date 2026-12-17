## Context

自訂費用項目依 Spectra v3.1.0 的規模檢查拆成四個依序串接的 change，使用者 2026-11-17 選定；本 change 原名 `custom-fee-items`，拆分後只保留最後一段，並改名為 `04-remove-legacy-fee-fields`：

| change | 內容 |
| --- | --- |
| `01-fee-prep-refactor` | 行為不變的整理 |
| `02-fee-items-and-lookups` | 費用型別與金額計算、V18 遷移、主檔資料與管理畫面、種子資料 |
| `03-order-quote-fee-entries` | 訂單公式、成本圖表、合併、訂單編輯與報價改用費用清單 |
| `04-remove-legacy-fee-fields` (本 change) | 移除貨到付款旗標與舊費率欄位、V19 |

本 change 在 `03-order-quote-fee-entries` archive 之後開始，假設前三段已完成：訂單、報價、合併與圖表都只讀 `feeEntries`；V18 是 target，V17 已凍結為 shadow，`SchemaShapeGuardTests` 鎖住 V15 至 V18 的字面值；V17 → V18 的回填計算與「只補空的」寫回可以經 `FeeBackfillRecords.fillMissing(in:)` 重用 (`02-ios-dev-kit-namespace-members` 已把原 `FeeBackfill.swift` 的回填純函式併進 `Core/Persistence/Database/FeeBackfillRecords.swift`，成為它的 private 成員；回填測試改經 `fillMissing(in:)` 驗證，資料列建構集中在 `FeeBackfillRecordsTestSupport`)；`LedgerOrder.feeEntries` 仍是帶預設值 `[]` 的 `var`；貨到付款旗標仍存在但不影響獲利；`LedgerOrder.fixture` 仍接受舊費率參數。派工前主對話以 `git log` 與這些型別確認前提仍成立 (2026-12-17 主對話確認：`03-order-quote-fee-entries` 已 archive 並提交為 `94445ad2`，01 至 03 隨 PR #22 合併進 main `8d13efa9`；上述型別與檔案都在，`LedgerOrder.fixture` 以 `derivedFeeEntries` 把舊費率轉成費用清單)。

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

先移除貨到付款旗標的功能 (1.1、1.2)，再分批把測試的呼叫端改成費用清單 (2.1 至 2.3：`Features/Orders/`、其他 `Features/`、最後是 fixture 與 `Support/` 的簽名)，所有呼叫端改完才移除欄位：先移除 `LedgerOrder` 的欄位 (3.1)，再移除 record 的欄位並升到 V19 (3.2)。每一批結束時建置成功、受影響的測試全過。3.1 同時把 `LedgerOrder.feeEntries` 改成沒有預設值的 `let`：擴充期間的預設值 `[]` 讓漏傳的建構點被靜默清空，改成必填後由編譯器找出所有建構點逐一明確傳入。3.1 與 3.2 之間，`OrderRecord` 仍有四個欄位，寫入時填 0 與 `false`、讀回時不讀；只有 `FeeBackfillRecords` 讀它們，而這個中間狀態不會發版。

決策來源：先擴充後收縮的順序由主對話決定；`feeEntries` 在收縮時改回必填由主對話代選 (使用者指示移除 codegen 後的寫法)。

### 字串目錄與 identifier 由主對話統一寫入

`Localizable.xcstrings` 只有一個檔，identifier 也集中在 `BuyLedgerAccessibilityIDs/`。實作者移除某個 key 或 identifier 常數 (例如貨到付款的開關、徽章文字與 `paymentMethodCashOnDeliveryToggle`) 的最後一處使用時，在回報裡列出，由主對話 grep 確認沒有其他引用後刪除。`.claude/rules/` 與 `CLAUDE.md` 也比照辦理。`LocalizationCatalogTests` 只看 `extractionState`，命令列建置不會把不再使用的 key 標成 stale，留著不刪的話，下次用 Xcode 建置才會轉紅。

決策來源：主對話採納 t1x 第二輪建議；規則文件比照辦理採納 t1x 第三輪建議。

### 拆成四個依序串接的 change

待辦 task 原本共 37 項 (2026-11-17 以 `spectra list` 實測)，超過 Spectra v3.1.0 規模檢查的上限 15 項，且橫跨主檔管理重構、schema 遷移、報價與分析頁，因此拆成上表四個 change。拆分時另外確定：

- **依賴**：01 → 02 → 03 → 04。
- **同一次發版**：02 至 04 之間不出 TestFlight。V18 → V19 的補救條件「沒有任何費用項目記錄」只在 V18 不單獨發版時才等同「回填沒有完成」。
- **UI 測試**：每個 change 收尾時 UI 測試要全綠；各 change 改寫自己弄壞的既有 UI 測試，新行為的 UI Automation 驗收放在引入行為的 change。本 change 只處理貨到付款開關留下的 identifier (Page Object 方法已由 `03-order-quote-fee-entries` 刪除)。
- **種子資料**：原本排在本 change 的種子資料費用設定 (原 8.6) 移到 `02-fee-items-and-lookups`，因為主檔管理與訂單編輯的 UI 測試都要用；種子訂單的費用清單由 `03-order-quote-fee-entries` 轉換。
- **spec**：每條需求只在一個 change 新增；跨 change 修改同一條既有需求時，後面的 change 寫入累積後的全文。V19 的部分改成本 change 新增的「Replaced fee fields and the cash-on-delivery flag are removed after every reader uses fee entries」，不修改 02 新增的遷移需求。
- **估計**：1.1 與 4.2 估計各超過 1 小時 (未實測，以派工到勾選的時間確認)；拆分決策只依實測的任務數，不依賴這個估計。

決策來源：拆成四個由使用者決定 (主對話提出四個與六個兩種拆法)；UI 驗收跟著功能放由使用者決定；種子資料移到 02 與 spec 的分配方式由主對話決定。

### 前三段收尾帶入的調整

2026-12-17 ingest 時，把 01 至 03 留給本 change 的事項分進各任務，並依程式現況調整任務切分。以下除另有註明外由主對話代定。

- **lookup-management 的兩段過時規格**：本 change 的 delta 原本帶著「When a lookup management screen cannot be resolved…」的 SHALL 句與情境「An unresolvable management screen is visibly failed, not blank」。`01-fee-prep-refactor` 已從主規格刪除它們 (使用者 2026-11-18「好，刪掉，在 01 修」)，留在 delta 會在 archive 時加回去，所以本次從 delta 刪除。
- **回填改引用 V18 shadow (`02-fee-items-and-lookups` 架構審查問題 3)**：`FeeBackfillRecords.fillMissing(in:)` 由 V17 → V18 與 V18 → V19 兩個階段共用，兩者的 context 都是 V18 形狀，所以凍結 V18 後它讀寫的 `OrderRecord`、`PaymentMethodRecord` 都要改引用 V18 shadow。`PaymentMethodRecord` 的引用 (`FetchDescriptor` 與 `PaymentMethodRecord(name:)`) 在 V19 移除欄位後仍能編譯，所以 3.2 以 grep 逐處確認。
- **舊費率對映的重複實作 (`03-order-quote-fee-entries` 架構審查)**：V18 的對映規則在 `LedgerOrder+Samples.legacyFeeEntries`、`LedgerOrder.fixture` 的 `derivedFeeEntries` 與 `BLUITestSeedOrderValues` 的刷卡費各有一份。2.3 刪除 `derivedFeeEntries`，3.1 刪除 `legacyFeeEntries`，樣本與種子直接寫費用清單；`LedgerOrder.merged` 的費率加權、`OrderDraft+WriteResult` 寫入的 0 與 `false`、`OrderEditPickerDestination` 的旗標轉送隨欄位一起移除。`OrderFilterPreviewFixtures.makeOrder` 沒傳費用清單，由 3.1 的必填 `feeEntries` 補上。
- **原 3.1 拆成領域層與持久層**：原 3.1 同時移除 `LedgerOrder` 欄位、改所有建構點、凍結 V18 並新增 V19，超過一次派工能完整掌握的範圍。`LedgerOrder` 的欄位可以先移除，讓 `OrderRecord` 暫時保留欄位並寫入 0 與 `false`，所以拆成 3.1 (領域層) 與 3.2 (V19)，兩步各自建置成功、測試全過。凍結 V18 shadow 與 V19 成為 target 必須同時發生 (凍結後 top-level 型別不在 V18 裡，正式程式碼只能讀 V19)，所以持久層不再細分。
- **UI 測試清理縮小**：`PaymentMethodEditorScreen` 的貨到付款開關方法已由 `03-order-quote-fee-entries` 刪除，1.2 只剩刪除 identifier 常數與 UI 回歸，改由主對話進行；UI 類別依目前開啟付款方式編輯器的呼叫端重新列出。
- **派工方式**：使用者 2026-12-15 決定自 03 起依難易度與明確度派給 `haiku-max-implementer`、`sonnet-xhigh-implementer` 子代理，審查用 `opus-xhigh-reviewer` 與 `fable-arch-reviewer`；本 change 沿用，tasks 開頭的角色已改寫。
- **發版**：02、03 已隨 PR #22 合併進 main，「02 至 04 之間不出 TestFlight」的限制不變，本 change 完成前不出 TestFlight。

### 改到的檔整檔對齊的範圍

kit 測試對齊的 06 至 08 (GitHub issue #16、#17、#18) 排在本 change 之後，沿用 `03-order-quote-fee-entries` 的做法：

- 新寫或改寫的程式碼 (含測試方法) 依現行 ios-dev-kit 8.3.0 與專案規則撰寫。
- 只刪除參數、引數、成員或把引數改成 `feeEntries` 的檔是機械修改，不算「改到」，不觸發 `apps/ios/CLAUDE.md`「改到的檔整檔對齊」；改寫或新增測試方法、改寫正式程式邏輯的檔才算。
- 屬 06、07、08 的項目不在本 change 做：借用寫回、一兩行固定資料寫回、三行以上合併、宣告層級、`initialState:`、TestSupport 整理、Guards 工具型別、既有 UI 測試的種子字面值、跨檔 extension 併檔。

決策來源：主對話代定 (2026-12-17 開工時)，沿用 03 design「排在 kit 測試對齊之前時，改到的檔整檔對齊的範圍」。

### 舊費率參數轉成費用清單的對映

2.x 把測試的舊費率參數改成 `feeEntries` 時照下表，順序為刷卡、平台、金流，值為 0 的不建立。這張表原本只寫在 `LedgerOrder.fixture` 的 `derivedFeeEntries` 與 `LedgerOrder+Samples.legacyFeeEntries`，兩者分別在 2.3、3.1 刪除，所以記在這裡。`OrderFeeEntry.fixture` 的預設 (收款基準、不處理尾數、來源其他) 和刷卡費的基準、平台費的進位都不同，不能只給名稱與數值。

| 舊參數 | 名稱 | 算法 | 比例基準 | 尾數處理 | 來源 |
| --- | --- | --- | --- | --- | --- |
| `cardFeeRate` | 刷卡手續費 | `.rate` | `.foreignCardPayment` | `.unrounded` | `.other` |
| `platformFeeRate` | 平台手續費 | `.rate` | `.chargedAmount` | `.roundUp` | `.orderSource` |
| `paymentFeeRate` | 金流手續費 | `.rate` | `.chargedAmount` | `.unrounded` | `.paymentMethod` |

決策來源：對映規則沿用 `02-fee-items-and-lookups` 的回填；寫進本 design 由主對話採納規劃審查 (`fable-arch-reviewer`) 的建議。

### 規劃審查的修正

2026-12-17 ingest 後，使用者指示送 fable 審查；Herdr 沒有開 fable 終端，使用者選定改用 `fable-arch-reviewer` 子代理。審查確認 3.1／3.2 的切分、V18 → V19 在 `willMigrate` 補救與「沒有任何費用項目記錄」的條件都成立，另提出 6 項必修、6 項建議與 5 項觀察。使用者 2026-12-17 決定必修與建議都修，具體做法由主對話代定：

- **轉送舊欄位的測試留到 3.1**：3.1 之前 memberwise `LedgerOrder(` 必須傳四個舊欄位，逐欄複製既有訂單的 helper 改經 fixture 會讓舊欄位歸零，以樣本為輸入的預期值會和正式程式不相等。所以 2.x 只轉換以字面值建立的訂單，轉送行、fixture 本體與 `LedgerOrderRebuildTests.makeOrder` 由 3.1 隨欄位刪除；2.x 的 grep 排除轉送行，3.1 列出測試端清單並加一條掃 `apps/ios/BuyLedgerTests` 的 grep。
- **斷言舊欄位行為的測試**：`LedgerOrderMergeTests` 的四條費率加權測試在 2.3 刪除 (fixture 不再接受舊費率，規格情境已由 03 取代)；`OrderDraftTests` 的兩條改寫成只驗費用清單。
- **既有 V18 遷移測試**：四條 V17 → V18 測試以新增的 `MigrationPlanThroughV18` 留在 V18，因為 02 的「The old fields are kept at V18」只能在 V18 驗；floor 到 target、全新 store、bootstrap 重開改到 V19。
- **回填測試的 top-level 引用**：`readContent` 與兩處直接插入的付款方式資料列在 V19 之後仍能編譯，和正式程式的陷阱相同，所以 3.2 的 grep 擴到三個測試檔。
- **規格**：補上「Data preservation across retained migrations」(範例改到 V19)、「Retained schema version shapes are locked by a test」(範例表從 02 起停在 V17 為 target，改成 V15 至 V19 的現況) 與 condition-readability 的「Targeted multi-clause conditions use named rule boundaries」(三個旗標改兩個)。
- **付款方式管理頁的說明**：`orders.lookup.message.paymentMethodGuide` 仍解釋「貨到付款」標籤並寫「獲利會自動扣除三種運費」，在 03 的新公式下已不成立；1.1 刪除那一句。
- **`FeeBackfillRecords` 的 Note 改寫而不刪**：`OrderSourceRecord`、`FeeItemRecord` 仍由 V18 與 V19 共用 top-level，之後改動這兩個型別時會重演同一個陷阱。另一個做法是在 `BuyLedgerSchemaV18` 內為四個型別各留一個名字、回填一律寫 `BuyLedgerSchemaV18.X`，能在編譯期綁定，但沒有驗證能否編譯，本次不採用。
- **建議項**：1.1 補 `PaymentMethodRecord.flags` 與新增表單、驗證改跑完整單元測試；1.2 的建置與掃描守門排在派出 2.1、2.2 之前；4.1 列出 README 的 target、`ios-data-layer.md` 與 schema 遷移 skill 要新增的移除欄位做法，原本的 grep 現在就是 0 行，改加 `BuyLedgerSchemaV18` 的檢查；3.2 的遷移測試以 V17 store 經不帶 `didMigrate` 的計畫產生中斷狀態，「已有費用項目不重跑」的 fixture 留下重跑會改動的缺口，`willMigrate` 在回填後存檔；proposal 同步 1.2 縮小後的範圍。
- **觀察**：補救條件在開發裝置上的觸發範圍寫進風險；「V18 不單獨發版」與發版說明記在 roadmap，不加程式面的防護。

## Implementation Contract

**行為**

- 付款方式編輯畫面與選擇器內嵌的編輯器不再有「貨到付款」開關，主檔列不再顯示貨到付款徽章。
- 更新 App 後，既有 store 升級到 V19：獲利與費用清單不變，舊費率與貨到付款旗標的資料被移除；從 V17 直接升級、或停在回填沒做完的 V18，結果都相同。

**介面與資料形狀**

- `PaymentMethodInfo`、`PaymentMethodFlags`：移除 `isCashOnDelivery`。
- `LedgerOrder`：移除 `cardFeeRate`、`platformFeeRate`、`paymentFeeRate`、`isCashOnDelivery`；`feeEntries` 改成沒有預設值的 `let`。
- 持久化：V19 為 target；`OrderRecord` 移除四個舊欄位，`PaymentMethodRecord` 移除 `isCashOnDelivery`；V18 的這兩個 record 凍結為 shadow。
- `LedgerOrder.fixture` 與 `Support/` 的 helper 不再接受舊費率與 `isCashOnDelivery`；`LedgerOrder+Samples.legacyFeeEntries` 與 fixture 的 `derivedFeeEntries` 刪除。
- `FeeBackfillRecords.fillMissing(in:)` 讀寫 V18 shadow 的 `OrderRecord` 與 `PaymentMethodRecord`。

**失敗模式**

- 遷移失敗：沿用現有機制，保留原始 store 檔並顯示阻斷式復原畫面。
- V17 → V18 的回填沒有完成就中斷：store 可能已是 V18，下次啟動由 V18 → V19 的 `willMigrate` 偵測並重跑回填。

**驗收標準**

- `grep -rnE 'cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 只剩 `BuyLedgerSchema.swift` 的 shadow 與遷移階段、`FeeBackfillRecords.swift` (回填輸入列沿用舊欄位名)，以及測試的 `SchemaMigrationTests.swift`、`FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift`、`SchemaShapeGuardTests.swift`。
- `SchemaMigrationTests` 涵蓋 V17 → V19、未完成回填的 V18 store (含費率全為 0)、已有費用項目的 V18 store 不重跑，`SchemaShapeGuardTests` 涵蓋 V19。
- 完整單元測試 0 失敗；兩台模擬器跑受影響的 UI 類別 0 失敗 (使用者決定不跑完整 UI 回歸)；以 V17 的 store 實測升級到 V19。

**範圍**

- 範圍內：移除貨到付款旗標、測試呼叫端改用費用清單、V19、文件同步、完整回歸與審查。
- 範圍外：前三段的功能 (費用項目、主檔畫面、訂單公式、訂單編輯、報價、合併、圖表)；CloudKit 同步；主檔改用穩定識別碼。

## Risks / Trade-offs

- [移除欄位的 stage 種類沒有既有證據] → V19 以落地 store 測試鎖住結果與 stage 種類，不憑文件推論。
- [既有訂單的獲利在這次發版會改變 (03 的新公式)] → 這是使用者確認過的修正；02 至 04 一起發版，發版說明寫明原因。
- [回填重跑的條件在開發裝置上可能誤觸 (跑過 V18 版本又手動刪光費用項目，或全新安裝在 V18 版本、從未建立費用項目)] → 重跑只補空的，不會蓋掉已編輯的費用清單；後者升到 V19 會多出三個費用項目與訂單來源設定，只影響開發裝置。4.2 的升級實測要用 V17 寫入的 store。

## Migration Plan

1. 發版前在測試裝置以 V17 的 store 升級到 V19 驗證：主檔出現三個費用項目、組合與費率正確，既有訂單的費用清單和重算後的獲利符合預期。
2. 回滾：V19 → V17 沒有反向遷移；發版後如需回滾，只能修正後再發新版本。發版前的落地 store 遷移測試是主要防線。
3. 發版說明寫明：獲利會照新公式重算 (運費一律計入、刷卡費改基準)，以及主檔的預設費率取自最近一張訂單。
