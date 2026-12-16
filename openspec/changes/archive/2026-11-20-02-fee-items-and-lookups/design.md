## Context

自訂費用項目 (原 change `custom-fee-items`) 依 Spectra v3.1.0 的規模檢查拆成四個依序串接的 change，使用者 2026-11-17 選定：

| change | 內容 |
| --- | --- |
| `01-fee-prep-refactor` | 行為不變的整理 (訂單重建、旗標、合併、主檔服務與管理 Feature 拆分、保留版本的形狀守門) |
| `02-fee-items-and-lookups` (本 change) | 費用型別與金額計算、V18 遷移、主檔資料與管理畫面、種子資料 |
| `03-order-quote-fee-entries` | 訂單公式、成本圖表、合併、訂單編輯與報價改用費用清單 |
| `04-remove-legacy-fee-fields` (由 `custom-fee-items` 改名) | 移除貨到付款旗標與舊費率欄位、V19 |

本 change 在 `01-fee-prep-refactor` archive 之後開始，假設它已完成：`LedgerOrder` 只在一個重建輔助內逐欄建構；三個付款方式旗標以 `PaymentMethodFlags` 整體傳遞；合併回傳訂單值；`LookupService` 的讀寫依種類分到 `Features/Lookups/Data/` 的三個輔助型別 (`LookupRecordDispatch`、`NameLookupRecords`、`PaymentMethodRecords`，無 case enum、只放接收 `ModelContext` 的 static func)，啟動讀取回傳「目錄＋讀取失敗的種類集合」(`LookupCatalogReadResult`)，目錄讀取對 `LookupCatalogKind` 窮舉 (`LookupRecordDispatch.readItems`)，每筆寫入回傳完整目錄；付款方式與訂單來源各有管理 Feature，`LookupManagementFeature` 只管商品類別與對帳狀態；V15、V16 的三個 record 是以原始值建立的 shadow，`SchemaShapeGuardTests` 鎖住 V15 至 V17 的字面值。派工前主對話以 `git log` 與上述檔案確認這些前提仍成立 (2026-11-18 主對話確認：`01-fee-prep-refactor` 已 archive 並提交為 `80d8aa1f`，上述型別與檔案都在)。

現況 (`01` 之前的 2026-11-17 實測，`01` 不改這些)：訂單費用是 `LedgerOrder` 上的三個比例欄位 `cardFeeRate`、`platformFeeRate`、`paymentFeeRate`，由 `OrderSummary` 以「收款 × 比例」計算，平台費無條件進位到整數；三種運費只在 `isCashOnDelivery` 為真時計入成本。付款方式主檔 (`PaymentMethodInfo`) 只有名稱和三個旗標，訂單來源主檔 (`OrderSourceRecord`) 只有名稱。

下列決策原本寫在 `custom-fee-items` 的 design：需求經過 `/spectra-discuss` 釐清，使用者逐項拍板了模型與公式；提案期間 t1x (fable-arch-reviewer) 唯讀審查現有架構，t1w (opus-xhigh-reviewer) 唯讀審查提案文件，兩者各四輪、三輪，缺口都已併入。本 change 只收費用模型、主檔與遷移的部分，決策來源沿用原紀錄。限制條件：

- 資料形狀直接寫在 `Core/Domain/<Type>.swift` 的手寫型別；存進記錄的值形狀與落盤 enum 的 raw value 由 `PersistedValueShapeTests` 以字面值鎖住，新的內嵌值型別要在同一個 change 加進去 (`.claude/rules/ios-data-layer.md`「Schema 與遷移」)。這延續 `remove-data-model-codegen` 的「持久化形狀先以測試鎖住」；該 change 的 Non-Goal「不為內嵌值型別預先凍結各版本副本」只限它自己不改形狀，本 change 新增內嵌型別時照規則處理。
- SwiftData 的 target 目前是 V17，floor 是 V15；改 top-level `@Model` 前必須先把 V17 凍結成 shadow。CloudKit 為 `.disabled`。
- 主檔只有名稱比對，沒有唯一性約束；改名會連動訂單上的引用。
- 時間、locale 一律走依賴注入。

## Goals / Non-Goals

**Goals:**

- 費用改由使用者自訂：名稱、固定金額或比例、比例基準、尾數處理、預設值、新訂單是否自動帶入。
- 平台費跟著訂單來源，金流費跟著「訂單來源 + 付款方式」組合，刷卡費等採購成本放在其他成本，各自在主檔設定一次。
- 費用金額、帶入與切換、名稱排序與同名合成都只有一份純函式，給 `03-order-quote-fee-entries` 的訂單、報價、合併與成本圖表共用。
- 既有資料在更新後馬上可用：自動建立主檔與組合，既有訂單帶著自己的費用清單。

**Non-Goals:**

- 不改訂單公式、訂單編輯、報價、合併與成本圖表 (`03-order-quote-fee-entries`)；本 change 期間獲利仍由舊費率欄位計算。
- 不移除舊費率欄位與貨到付款旗標 (`04-remove-legacy-fee-fields`)。
- 不做費用的時間版本管理 (例如「某天起改費率」)：主檔改費率只影響之後帶入的訂單，舊訂單靠快照保留。
- 不追溯套用主檔變更：沒有「把新費率套用到既有訂單」的批次功能。
- 不改無卡、銀行匯款旗標的語意與既有回溯重算規則。
- 不開放第三種比例基準，也不支援費用項目之間互相引用 (例如「平台費的 10%」)。
- 不處理 CloudKit 同步啟用後的遷移評估。

## Decisions
### 費用項目主檔與訂單費用快照

新增費用項目主檔，每一項記錄：名稱、算法 (`fixedAmount` 或 `rate`)、比例基準 (`foreignCardPayment` 或 `chargedAmount`，只在 `rate` 時有意義)、尾數處理、預設值、新訂單是否自動帶入。訂單改存 `feeEntries`，每一筆是帶入當下的完整快照 (名稱、算法、基準、尾數處理、數值、來源)，計算時不回頭讀主檔。

決策來源：共用一份主檔、每項自選算法、尾數處理逐項設定由使用者決定；快照欄位的組成由主對話決定。

替代方案：訂單只存「費用項目名稱 + 數值」，計算時讀主檔的算法與尾數設定。這樣主檔一改，舊訂單的金額就會跟著變，違反下一條決策，所以不採用。

每筆快照的來源 `origin` 是 `orderSource` (由訂單來源帶入)、`paymentMethod` (由組合帶入) 或 `other` (手動加入或自動帶入)；本 change 只定義並保存它，`03-order-quote-fee-entries` 依它把編輯畫面分成「手續費」與「其他成本」兩區。

### 主檔變更不回溯既有訂單

主檔改費率、改算法、刪除項目，都不改既有訂單；只有之後帶入的訂單會用新設定。理由：平台換金流業者、銀行調整費率時，舊訂單當時就是照舊費率收的。

決策來源：主對話提出建議，使用者未提出異議；使用者另外確認了「平台換金流服務時費率會變」這個情境由此涵蓋。

### 費用的歸屬：刷卡費是採購成本，平台費跟訂單來源，金流費跟組合

- 刷卡費是在國外刷卡採購時產生的，跟客人用什麼方式付款無關，因此放在其他成本，由「新訂單自動帶入」帶入。
- 平台費由銷售平台決定，設在訂單來源上。
- 金流費由平台採用的金流業者決定，同一種付款方式在不同平台費率會不同，因此設在「訂單來源 + 付款方式」組合上。

決策來源：使用者。替代方案「把付款方式依平台拆開 (蝦皮信用卡、官網信用卡)」會讓名稱重複、統計分散，使用者選擇了組合。

### 訂單來源設定存在訂單來源記錄上

訂單來源的費用與接受的付款方式，以 Codable 陣列存在 `OrderSourceRecord` 上 (元素是持久層自有的 struct，見「持久層以自有的 Codable 型別存費用快照與訂單來源設定」；domain 端對應 `FeeItemValue`、`AcceptedPaymentMethod`)，不另開組合資料表。每筆費用只存費用項目名稱與數值，帶入時再和主檔的算法設定組成快照。同一個費用項目不能同時出現在訂單來源的自身費用與任何一個組合裡，每個清單內也不重複；不同組合可以各自設定同一個費用項目 (例如信用卡與蝦皮錢包各有金流手續費)。帶入時一次只套用自身費用加上一個組合，所以不會有兩個來源 (主對話代選；原本寫成「在自身費用與所有組合中最多出現一次」，會擋掉每個組合各有金流費的核心情境，t1w 第二輪指出後修正)。

決策來源：主對話。理由：一個訂單來源的設定一次讀寫，改名與刪除只要改一筆記錄裡的陣列；資料表沒有唯一性約束，另開組合表反而要處理重複列。`OrderRecord.items` 已經用同樣方式存 `[LedgerOrderItem]`。

### 尾數處理逐項設定

尾數處理有四種：`unrounded` (不處理)、`roundUp` (無條件進位到整數)、`roundHalfUp` (四捨五入到整數)、`roundDown` (無條件捨去到整數)，每個費用項目各自設定。固定金額項目也套用同一設定。命名避開 `none`，以免和 `Optional.none` 混淆。

決策來源：四種方式與逐項設定由使用者決定；case 命名由主對話決定。

### 帶入與切換規則

本 change 把下列規則寫成 `Core/Domain` 的純函式並以單元測試涵蓋；訂單編輯與報價在 `03-order-quote-fee-entries` 呼叫它們，選擇器新增付款方式的單一寫入由本 change 的服務提供。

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

### 費用金額計算集中在 Core/Domain

單筆費用金額 (含尾數處理)、國外刷卡支付金額、帶入與切換規則都放在 `Core/Domain` 的純函式，訂單 (`OrderSummary`)、報價、合併、成本圖表都呼叫同一組函式，不各自實作。帶入規則以「目前的費用清單 + 費用項目清單 + 訂單來源設定清單 + 訂單來源 + 付款方式」為輸入 (不引用 `Features/Lookups/` 的 `LookupCatalog`，避免 Core 依賴 Features)、回傳新的費用清單，方便以單元測試覆蓋。

決策來源：主對話。理由：四處各算各的，正是現況報價與訂單算法不一致的成因。

本 change 先提供這組函式與它們的測試；`OrderSummary`、報價、合併與成本圖表在 `03-order-quote-fee-entries` 改成呼叫它們。

### 主檔改名與刪除的連動

- 費用項目改名：同步改訂單費用清單裡的名稱，以及所有訂單來源設定裡引用的名稱；數值和算法不動。
- 費用項目刪除：從所有訂單來源設定中移除；既有訂單保留該筆費用。
- 付款方式改名與刪除：同步改或移除所有訂單來源的接受清單 (改名也沿用現行規則，同步改訂單的引用)。
- 訂單來源刪除：它的設定一併刪除；既有訂單保留原本存的費用。

決策來源：主對話，沿用現行「改名連動訂單、刪除保留訂單上的值」的慣例。

### Schema V18 以單一自訂階段遷移並建立初始主檔

V18 新增欄位與資料表並完成資料轉換，舊欄位保留；等所有讀寫端都改用費用清單後，`04-remove-legacy-fee-fields` 的 V19 再移除舊欄位。V18 的形狀定義在本 change 定案後不再改；`04-remove-legacy-fee-fields` 凍結 V18 為 shadow 時，V17 → V18 階段內的讀寫改引用 V18 shadow。

- **凍結 V17**：`01-fee-prep-refactor` 已把 V15、V16 的三個 record 凍結成以原始值建立的 shadow，並在 `SchemaShapeGuardTests` 鎖住 V15 至 V17 的字面值。target 的 `models` 必須引用 top-level 型別，所以 V17 只能在它不再是 target 的本 change 凍結。各版本的凍結分工如下：

  | 版本 | `OrderRecord` | `OrderSourceRecord` | `PaymentMethodRecord` | `FeeItemRecord` |
  | --- | --- | --- | --- | --- |
  | V15、V16 | `01` 已凍結 | `01` 已凍結 | `01` 已凍結 | 不存在 |
  | V17 | 本 change 凍結 | 本 change 凍結 | 本 change 凍結 | 不存在 |
  | V18 | `04` 凍結 | 與 V19 同形狀，引用 top-level | `04` 凍結 | 本 change 新增，與 V19 同形狀，引用 top-level |
  | V19 | top-level | top-level | top-level | top-level |

  守門裡 V15 至 V17 的字面值不得修改，凍結漏抄 (例如 `#Index`) 時守門會轉紅；V18 成為 target 後，由主對話印出 V18 的字面值補進守門。
- **V17 → V18 (`.custom`)**：這個階段要從既有資料回填衍生資料，lightweight 做不到，所以事先選 `.custom`；`.claude/rules/ios-data-layer.md` 補上這個情形。
  - V18 保留舊的費率欄位，所以只用 `didMigrate`：讀 V18 的訂單列 (id、日期、訂單來源、付款方式、三個費率，不載入照片) 與主檔列，呼叫回填用的純函式，再把結果寫回。不需要跨階段暫存。
  - 回填邏輯是 `Core/Persistence/` 的純函式：輸入是原始值的列，輸出是持久層自有 struct 表示的費用項目、訂單來源設定與每張訂單的費用清單，名稱與列舉原始值都用字面值，不引用會演進的 domain 型別或 record 對映，歷史遷移的結果才不會因之後的改動而變。規格「migrated values」範例表可以不經 SwiftData 直接以單元測試重現。
  - 純函式依序產生：
    1. 三個費用項目：刷卡手續費 (比例、國外刷卡支付金額、不處理尾數、自動帶入、預設值取最近一張訂單的刷卡費率，沒有訂單時為 0)、平台手續費 (比例、收款、無條件進位、預設值 0、不自動帶入)、金流手續費 (比例、收款、不處理尾數、預設值 0、不自動帶入)。
    2. 訂單用過、但主檔已經刪掉的訂單來源與付款方式 (非空字串)，重建主檔記錄 (付款方式旗標全關)，設定才有地方放。
    3. 每個出現在訂單上的訂單來源，平台手續費取該來源最近一張訂單的費率。
    4. 每一組出現過的「訂單來源 + 付款方式」，金流手續費取該組合最近一張訂單的費率。
    5. 每張訂單的費用清單：刷卡費 (`other`)、平台費 (`orderSource`)、金流費 (`paymentMethod`)。
  - 轉換只把費率搬進快照，不呼叫 `OrderSummary`。既有訂單照新公式重算是使用者確認過的結果 (4b)，不另外凍結舊公式。
  - 寫回抽成一個「只補空的」函式：只寫入沒有費用清單的訂單、沒有設定的訂單來源，主檔記錄只補缺的。`04-remove-legacy-fee-fields` 的 V18 → V19 階段在偵測到回填沒有完成時重用同一個純函式與寫回函式。
  - 新增非 optional 陣列欄位能否由 lightweight 部分補上預設值沒有實測過，以本 change 的落地 store 測試為準。
- **資料規則**：
  - 費率為 0 的費用不建立。訂單來源或付款方式是空字串時，不建立組合。
  - 「最近一張」以訂單日期最晚為準，同日期時取 id 較大者，結果才會固定。
  - 貨到付款旗標在 V18 保留，不轉成費用清單；`04-remove-legacy-fee-fields` 的 V19 移除它。
- **名稱與全新安裝**：主檔名稱用正體中文寫入 (刷卡手續費、平台手續費、金流手續費)，和現行介面文字一致；主檔名稱是使用者資料，之後可以改名。全新安裝不走遷移，主檔是空的，顯示空狀態。
- **同一次發版**：本 change 到 `04-remove-legacy-fee-fields` 之間不出 TestFlight。V18 → V19 的補救條件「沒有任何費用項目記錄」只在 V18 不單獨發版時，才等同「回填沒有完成」：成功的回填一定會建立三個費用項目。

決策來源：
- **使用者**：自動建立主檔與組合、費率取最近一張訂單、重建訂單用過但已刪除的主檔記錄。
- **主對話採納審查建議**：分 V18／V19 兩版、凍結矩陣、回填抽成純函式且只用 `didMigrate` (t1x 第二輪)；V18 → V19 以 `.custom` 補救未完成的回填 (t1x 第三輪)；補救條件只看費用項目記錄、寫回只補空的 (t1w 第三輪)。
- **使用者 (2026-11-17)**：拆成四個 change，V18 與 V19 分屬本 change 與 `04-remove-legacy-fee-fields`，兩者同一次發版。
- **主對話**：寫入順序、名稱語言、同日期的判定、沒有訂單時與另兩項的預設值。

### 持久層以自有的 Codable 型別存費用快照與訂單來源設定

`OrderRecord.feeEntries` 與 `OrderSourceRecord` 的設定陣列，存的是持久層自己宣告的 Codable struct，和 domain 型別 (`OrderFeeEntry`、`FeeItemValue`、`AcceptedPaymentMethod`) 在 record 的對映處互轉。struct 內的列舉存原始字串，不引用 domain 的 enum。這些 struct 的編碼鍵與 stored property 列表，以及四個費用列舉的 raw value，都加進 `PersistedValueShapeTests` 以字面值鎖住；之後要增加欄位屬於形狀變更，依 `.claude/rules/ios-data-layer.md`「Schema 與遷移」的內嵌 struct 流程處理。這樣 domain 的費用型別之後要演進，不會連帶改變 schema 指紋。

決策來源：主對話採納審查建議。替代方案是直接內嵌 domain 型別 (`OrderRecord.items` 的做法)，少一層對映，但 domain 型別的鍵或 stored property 一改，所有保留版本讀取既有資料列的方式會同時改變。

### 移除 codegen 後的資料形狀寫法

使用者指示把 main (含 `remove-data-model-codegen`) 合併進來並更新本 change，以下由主對話代選。新型別直接手寫在 `Core/Domain/<Type>.swift`。`LedgerOrder` 沿用合成的 memberwise init：擴充期間把 `feeEntries` 宣告成帶預設值 `[]` 的 `var`，既有建構點不用改；`04-remove-legacy-fee-fields` 移除舊欄位時改成沒有預設值的 `let`，由編譯器找出所有建構點。替代方案是寫一個帶預設參數的顯式 init，但 `apps/ios/CLAUDE.md` 只在需要驗證、轉換或相依注入時才允許顯式 init。持久層 struct 與四個費用列舉的形狀加進 `PersistedValueShapeTests`，取代原本另寫的 payload 解碼測試，符合 main 的規格「Value shapes stored in persisted records are locked by a test」。

### 名稱作為主檔之間的關聯鍵

訂單來源設定以名稱引用費用項目與付款方式，沿用現有「主檔以名稱識別、訂單以名稱引用」的做法，不引入識別碼。所有改名與刪除的連動集中在 `Features/Lookups/Data/` 依種類的輔助型別 (見「`01-fee-prep-refactor` 收尾帶入的調整」)，由 `LookupService` 在同一個 `write` closure 內呼叫，與主檔寫入一起完成。遇到下列情況時改用穩定識別碼：出現第三種跨主檔關聯，或要啟用 CloudKit 同步 (名稱鍵在多裝置合併時風險更高)。

決策來源：主對話採納審查建議。

### 帶設定的主檔改名就地更新，撞名時詢問是否合併

訂單來源與費用項目改名時，就地更新 `name`，不走純名稱主檔的「刪舊插新」，設定才不會在改名時消失。新名稱已經存在時，先說明名稱已存在並詢問是否合併，不合併就什麼都不改：

- **訂單來源合併**：訂單改引用既有名稱；接受的付款方式與費用取兩邊聯集，兩邊都有的費用以既有名稱的數值為準；兩邊都接受的付款方式，底下的費用也逐筆聯集 (既有那邊有的保留其數值，缺的補上被併入那邊的)；同一個費用項目一邊在訂單來源本身、另一邊在某個付款方式底下時，保留既有名稱那邊的位置與數值，捨棄被併入那邊的，維持「訂單來源設定存在訂單來源記錄上」的不變式。這個規則寫在確認文字裡，不再多問一步。
- **費用項目合併**：兩筆算法不同、且任一邊被訂單來源設定引用時，拒絕合併並列出引用的訂單來源 (和「被訂單來源引用的費用項目不能改算法」同一個原則)。表單可以在同一次編輯改名又改算法，所以分兩步判斷：先照一般編輯檢查「被改名那筆被引用時，送出的算法必須等於它已存的算法」；合併時再以「送出的算法」與「既有名稱那筆已存的算法」比較，任一邊被引用且不同就拒絕。表單以主檔目錄預檢同一套判斷，被拒時留在表單顯示原因，不出確認框；確認後才由服務回傳的拒絕，走與 `destination` 分開的通知狀態。其他情況以單一確認框說明名稱已存在，讓使用者選「合併並保留既有設定」、「合併並改用新設定」或「取消」(原本是先問是否合併、再問保留哪邊；確認框關閉動畫期間接著呈現下一個確認框會卡住，見 `ios-navigation.md`)；訂單來源設定裡的引用改成既有名稱：同一個清單兩者並存時保留既有名稱的數值；同一個訂單來源內一邊在自身費用、另一邊在某個組合時，比照訂單來源合併，保留既有名稱那邊的位置與數值。
- **訂單上的同名費用**：任何費用項目改名 (不論是否合併) 讓同一張訂單出現兩筆同名費用時，合成一筆：算法與基準相同且不處理尾數時數值相加，否則改成固定金額 (不處理尾數)，金額是兩筆已算出金額的合計，訂單總成本不變；合成後的那一筆沿用原本就是這個名稱那一筆的來源與位置。有尾數處理時直接相加數值會改變總成本 (例：基準 1760、兩筆都無條件捨去時，0.5% → 8、2% → 35 合計 43，相加成 2.5% → 44)，所以只在不處理尾數時相加。
- **付款方式改名**：實際的改名路徑是付款方式編輯 (`applyPaymentMethodEdit`，權威覆寫旗標)，不是純名稱主檔的改名；連動接受清單要掛在這條路徑上，接受清單因此出現兩筆同名付款方式時，保留既有名稱的費用。
- **商品類別與對帳狀態**：維持現行的改名行為。

付款方式的合併邏輯目前在持久層與記憶體各寫一份，收成一處：交易回傳合併後的主檔值，目錄直接採用。

決策來源：
- **使用者**：撞名先詢問；訂單來源以聯集合併、衝突以既有名稱為準；費用項目兩種設定都提供；訂單上的同名費用合成一筆，只在不處理尾數時相加數值 (t1w 指出原規則在有尾數處理時總成本會變)。
- **主對話採納 t1w 建議**：一般改名也套用同名合成；付款方式連動掛在 `applyPaymentMethodEdit`。
- **使用者 (t1x 第二輪)**：算法不同且被引用時拒絕合併。
- **使用者 (t1x 第三輪)**：費用項目的合併詢問合成一個確認框、三個動作。
- **主對話**：因為訂單來源只有一種合併方式，把說明併入確認文字；付款方式撞名時接受清單保留既有名稱；聯集的跨位置衝突保留既有名稱那邊；合成後沿用原本那一筆的來源與位置；改名服務以參數明示撞名時拒絕或合併，不沿用純名稱主檔撞名即合併的隱性行為。
- **主對話 (t1w 第二輪，延伸使用者「聯集、衝突以既有名稱為準」的原則)**：兩邊都接受的付款方式，底下費用逐筆聯集；費用項目合併在同一個訂單來源內的跨位置衝突，比照訂單來源合併保留既有名稱那邊。
- **主對話採納 t1w 第三輪建議**：改名又改算法時的兩步判斷、表單預檢與拒絕的呈現位置。
- **主對話採納審查建議**：就地改名、付款方式合併邏輯收成一處。

### 帶設定的主檔各自擁有管理 Feature

付款方式與訂單來源已在 `01-fee-prep-refactor` 拆成各自的管理 Feature (仍在 `Features/Lookups/`，共用 `LookupService` 與 `.lookupCatalog`)；本 change 新增費用項目管理 Feature，並把訂單來源管理的動作改成「編輯」。每個帶設定的主檔，表單、驗證、撞名規則與回溯確認都各自獨立。

- **`LookupKind` 的定位**：只涵蓋訂單以名稱引用、改名以名稱替換的四種 (訂單來源、商品類別、付款方式、對帳狀態)，記憶體側的改名 cascade 與表單內新增仍以它為鍵；費用項目不加入，它的改名與合併要合成費用，走交易回傳的訂單。`01-fee-prep-refactor` 建立的 `LookupCatalogKind` (涵蓋全部主檔種類的列舉) 補上費用項目 case 與它的文字 (讀取失敗追蹤、入口標題、圖示、新增按鈕與空狀態)；`MoreFeature.Entry` 依管理 Feature 列 case，所以補文字與建立費用項目入口分屬兩個任務。訂單來源管理改用整筆寫入後，服務的 `renameItem` 收窄成共用管理 Feature 的兩種，訂單來源與付款方式只能經各自編輯的寫入改名，不留會刪舊插新、丟掉設定的入口。spec「Adding a lookup kind is a compile-time obligation」據此改寫。
- **編輯是一筆寫入**：訂單來源與費用項目的編輯表單一次送出名稱與設定，服務各提供一個整筆寫入的操作 (`updateOrderSource(originalName:edited:onCollision:)`、`updateFeeItem(originalName:edited:onCollision:)`)，改名是名稱不同時的特例；分兩次呼叫的話，中途失敗會留下「已改名、設定是舊的」。撞名合併時，「被改名那筆的設定」取表單送出的值。

決策來源：拆分由使用者決定 (審查者建議方向二)；`LookupKind` 定位由主對話採納 t1x 第二輪建議；`renameItem` 收窄、編輯是一筆寫入、UI 文字歸屬由主對話採納 t1x 第三輪建議。

### 主檔異動後以交易結果更新記憶體內的訂單與目錄

`01-fee-prep-refactor` 已讓每一筆主檔寫入在同一個 `write` closure 結尾讀出完整目錄並回傳，管理端整份採用；本 change 新增的寫入 (費用項目、訂單來源設定、選擇器新增付款方式的單一寫入) 沿用同一個做法，所以跨種類的連動 (例如刪除訂單來源接受的付款方式、付款方式改名同步接受清單) 都不需要記憶體側的對應邏輯。

記憶體內的訂單只在兩種情況要改寫：

- **回傳改寫後的訂單**：費用項目改名與合併會合成訂單上的同名費用，付款方式編輯 (現行) 會回溯重算旗標。這兩種交易回傳改寫後的訂單，管理 Feature 以 delegate 交給 Root，由 Root 原樣替換，不重做合成規則。沿用現行付款方式回溯的替換請求 (`OrdersRootRequest.paymentMethodFlagsApply` → `OrderWritesFeature.paymentMethodFlagsApplyRequested` → `OrdersCascadeOperations.applyPaymentMethodFlags`)，三者改成不指涉付款方式的名稱 (例如 `storedOrdersApply`)，Root 從兩處送出。
- **名稱替換**：訂單來源的改名與合併只替換訂單上的名稱，沿用現行以 `LookupKind` 為鍵的改名 delegate。

刪除 (費用項目、付款方式、訂單來源) 保留訂單上的值，不改寫記憶體內的訂單。

決策來源：主對話採納 t1w 建議 (原規劃只寫了持久層的連動)；回傳訂單的範圍限縮由主對話採納 t1w 第二輪建議。

### 費用項目依名稱排序

費用項目清單、新訂單自動帶入的順序、其他成本區可加入的清單，以及成本圖表的區塊與配色，都依費用項目名稱排序，和其他主檔一致，不新增排序欄位。訂單詳情與分析頁依名稱即可決定順序，不需要讀主檔目錄。名稱比較函式放在 `Core/` 一處 (以 `localizedStandardCompare` 為準，與現行主檔清單一致)，`LookupCatalog`、`OrderCostBreakdown`、`InsightsStats` 都呼叫它，不各自寫 `sorted()`，否則中文名稱的順序會和主檔清單不同。

決策來源：使用者。

本 change 提供名稱比較函式並讓 `LookupCatalog` 與 `LookupService` 改用它；成本圖表在 `03-order-quote-fee-entries` 呼叫同一個函式。

### 被訂單來源引用的費用項目不能改算法

訂單來源設定只存數值，算法由費用項目決定。費用項目被任何訂單來源設定引用時，拒絕修改算法，並列出引用它的訂單來源；要改算法，得先從訂單來源移除。

這條規則、合併時的兩步判斷 (見「帶設定的主檔改名就地更新，撞名時詢問是否合併」) 與訂單來源設定的不變式，服務與表單都要判斷。三者寫成 `Features/Lookups/Domain/` 的純函式 (輸入 `FeeItemInfo`、`OrderSourceInfo`，回傳結果列舉)：服務在 `write` closure 內把 record 轉成 domain 值後呼叫，表單以主檔目錄呼叫同一組，兩邊才不會一個放行、一個拒絕。

決策來源：規則由使用者決定；服務與表單共用純函式由主對話採納 t1x 第四輪建議。

### 中途只要求建置與單元測試全過

每個任務結束時，要求建置成功、受影響的單元測試全過。本 change 只在主檔管理新增費用項目入口、把訂單來源的動作改成「編輯」，訂單公式與其他畫面不變；既有 UI 測試 `LookupManagementUITests` 的案例都是商品類別，`LookupManagementInputFocusUITests` 是商品類別與付款方式 (2026-11-17 讀檔確認)，本 change 不改這兩種的行為，預期不會失敗。收尾回歸若有既有 UI 測試失敗，在本 change 修正，不留給後面的 change。

決策來源：中途的要求由主對話採納 t1w 建議；「每個 change 收尾時 UI 測試要全綠」由使用者 2026-11-17 決定拆分時一併確認。

### 字串目錄與 identifier 由主對話統一寫入

`Localizable.xcstrings` 只有一個檔，主檔管理的 identifier 也放在同一個 `BLAccessibilityID+More.swift`，好幾條平行的任務都要改它們。實作者在回報裡列出新的 key 與中英文、identifier 名稱，由主對話統一寫入，避免平行任務撞檔。刪除也一樣：實作者移除某個 key 或 identifier 常數的最後一處使用時在回報裡列出，主對話 grep 確認沒有其他引用後刪除。`.claude/rules/` 與 `CLAUDE.md` 也比照辦理：2.1 與 4.2 都要改 `.claude/rules/ios-data-layer.md`，實作者在回報裡列出改寫文字，由主對話寫入。`LocalizationCatalogTests` 只看 `extractionState`，命令列建置不會把不再使用的 key 標成 stale，留著不刪的話，下次用 Xcode 建置才會轉紅。

決策來源：主對話採納 t1x 第二輪建議；規則文件比照辦理採納 t1x 第三輪建議。

### 種子資料與 UI 驗收跟著功能放

- **UI 驗收**：使用者 2026-11-17 決定，新行為的 UI Automation 驗收放在引入行為的 change。本 change 驗收主檔管理：新增費用項目、設定訂單來源的費用與接受的付款方式、改名撞名時的合併詢問。
- **種子資料**：費用項目與訂單來源設定屬於主檔資料，`03-order-quote-fee-entries` 的訂單編輯與報價 UI 測試也要用，所以放在本 change。種子訂單的費用清單由 `03-order-quote-fee-entries` 把種子的舊費率轉成費用清單時一併處理。
- **種子內容** (沿用既有的訂單來源 `蝦皮`、`Instagram`、`官方網站`、`代購社團` 與付款方式 `信用卡`、`銀行轉帳`、`LINE Pay` 等名稱)：
  - 費用項目：`刷卡手續費` (比例、國外刷卡支付金額、不處理尾數、自動帶入)、`平台手續費` (比例、收款、無條件進位)、`金流手續費` (比例、收款、不處理尾數)、`包材費` (固定金額、不自動帶入)。
  - `蝦皮` 有 `平台手續費`，接受 `信用卡` (帶 `金流手續費`)；`官方網站` 也接受 `信用卡`，但 `金流手續費` 的數值不同；`Instagram` 只接受 `銀行轉帳`。這三者分別給 `03` 的「換到接受同一付款方式的來源時保留」與「換到不接受的來源時清空」使用。

決策來源：UI 驗收的位置由使用者決定；種子資料移到本 change 與種子內容由主對話決定。

### `01-fee-prep-refactor` 收尾帶入的調整

`01-fee-prep-refactor` 的 4.3、4.4 審查 (正確性 t17 `opus-xhigh-reviewer`、架構 t1p `fable-arch-reviewer`) 把下列事項留給本 change，原文在 `openspec/changes/archive/2026-11-18-01-fee-prep-refactor/tasks.md` 4.3 的「留給 `02-fee-items-and-lookups`」。2026-11-18 依使用者「開始 02 change」ingest，取捨由主對話代定：

- **規格**：lookup-management delta 刪除「Compilation errors are confined to the lookups feature」、「An unresolvable management screen is visibly failed, not blank」與後者的 SHALL 句 (正體中文審閱譯本同步)。這是延續使用者 2026-11-18 在 01 回覆的「好，刪掉，在 01 修」：兩者與程式不符 (Orders 也有 `LookupKind` 的窮舉 switch；管理畫面由 `MoreFeature.Path` 的 case 決定，沒有解析失敗的路徑)，01 已從主規格刪除，本 change 是整段取代，留著會在 archive 時寫回。
- **新讀寫的位置**：費用項目的讀寫放進新的 `FeeItemRecords`，訂單來源設定的整筆寫入與連動放進新的 `OrderSourceRecords`，付款方式接受清單的連動放在 `PaymentMethodRecords`；都比照 01 的輔助型別規則 (`apps/ios/CLAUDE.md`「Feature 目錄」)。訂單來源的純名稱新增與刪除留在 `NameLookupRecords`。目錄讀取在 `LookupRecordDispatch.readItems` 補費用項目的 case，讀取與寫入後的完整目錄才會對種類窮舉 (01 的 t1p A1)。
- **改名判斷**：兩個整筆寫入在寫入前先去除名稱前後空白，正規化後為空白就回傳拒絕、不寫入 (`updateFeeItem` 以 `FeeItemRules.normalized` 修剪並回 `.invalidValue(.emptyName)`，`updateOrderSource` 由服務修剪後回 `OrderSourceRejection.emptyName`)，表單的同一條預檢只是提早擋下；名稱是否改變以正規化後的名稱與原名稱比較，`OrderSourceRecords.updateOrderSource` 只收名稱已正規化的整筆設定，不另收第二個名稱。只含名稱的主檔 (`renameItem`) 仍以 `LookupItemRename.normalizedNewName` 判斷。6.3 審查 (t1p) 指出原本訂單來源把空白名稱當成沒改名並回傳成功，與費用項目不一致，主對話代定改成兩者都拒絕。
- **`renameItem` 收窄的型別名稱**：4.2 把 `renameItem` 改吃商品類別與對帳狀態的窄型別時，`LookupManagedKind` 這個名稱描述的是「共用管理 Feature 管的種類」；依服務端的資料語意 (只有名稱、改名以名稱替換) 改名，或在型別的 doc 寫明兩種用途相同的理由。
- **呈現轉接** (01 的 t1p B1)：目前寫入失敗通知與表單關閉的次序已由 `LookupPresentationQueue` 共用，但「表單關閉期間暫存確認框」只有付款方式管理的 `pendingAlert` 一份，通知也只有 `LookupWriteFailure` 這種不帶資料的種類。4.1 的費用項目管理若在表單關閉後才呈現合併確認框，就把暫存確認框收進 `LookupPresentationQueue` (以泛型暫存待呈現的目的地)，付款方式管理在同一個任務改用；服務確認後回傳的拒絕要列出引用的訂單來源，通知改成可以帶資料。合併確認框改由表單自己呈現而不必暫存時，不改佇列，並把 `.claude/rules/ios-navigation.md` 照現況寫。
- **列表動作** (01 的 t1p B2)：`LookupItemList` 以 `if kind == .paymentMethod` 決定顯示「編輯」或「重新命名」與頁尾說明；4.1 改成由呼叫端傳入列的動作種類 (互斥模式用 enum)，費用項目與 4.2 的訂單來源才不會顯示「重新命名」卻開啟編輯表單。
- **訂單建構點** (01 的 t1p B4)：1.1 把 `OrderDraft.makeOrder` 的既有訂單分支改成 `existingOrder.rebuilt(...)`，`feeEntries` 才不會在以草稿更新既有訂單時被清空。
- **守門與遷移測試** (01 的 t17 建議 4、5 與 t1p 建議)：2.1 讓 `SchemaShapeGuardTests` 比對屬性的預設值 (`Schema.Attribute.defaultValue`，實作前以 Apple 文件確認能讀出)；印出 V18 字面值的擷取程式留在測試檔並預設停用；`SchemaMigrationTests` 三處逐欄建構 shadow 的程式收成一個 helper，並補一個帶主檔資料列 (訂單來源、付款方式) 的遷移案例。
- **`LookupCatalogKind.entrySubtitle`**：沒有 production 呼叫端 (01 之前也沒有)；3.1 補費用項目 case 時一併決定刪除或接上入口，在紀錄寫明。

### 依 ios-dev-kit 5.1.0 對齊 `static` 用法

ios-dev-kit 在 6.3 審查之後升到 5.0.0 (2026-11-18)，新增鐵則 12「`static` 的使用時機」：能直接寫、寫成區域 `let` 或 instance 成員就不用 `static`；確實需要時，要說得出「沒有可用的實例」、「由多個型別共用」或「同型別多個成員共用的常數」其中一項，並符合用途表。01 與本 change 都在 4.2.4 下通過 style 閘門。

2026-11-19 兩位審查者唯讀盤點 01 (`80d8aa1f`) 與本 change 新增或改動的 `static` (t17 審正式程式碼 136 檔、t1p 審測試 125 檔，皆為實際計數)，接著補審修正時會改到的檔案內其餘既有的 `static`：
- 正式程式碼：新增或改動的 162 個中違規 52 個 (01 佔 3 個)；補審 5 檔的 26 個中違規 7 個。
- 測試：新增或改動的 144 個中違規 64 個 (01 佔 4 個)；補審 23 檔的 61 個中違規 40 個。
- 強制解包、可變的 `static var` (`carriedNames` 除外，見範圍外)、以 `static` 持有 actor 或建立 Service，皆為 0。
- 另有幾類寫法依 5.0.0 字面判斷不明，送 kit 維護 session 請使用者裁決。使用者裁決後發布 5.1.0 (2026-11-19，ios-dev-kit commit `bdc98e8`)：
  - 只使用呼叫端 `context` 的 `<Name>Records` 放行，內部 helper 仍走判斷順序。
  - 遷移 stage 呼叫鏈內的純函式 (`FeeBackfill.backfill`) 合格。
  - 以自訂 `static` 工廠建立的測試固定資料不算字面值常數。
  - 只有一個呼叫型別的 `*Operations` 違規。

**使用者 2026-11-19 的決定**：
- 在本 change 內修正 01 與本 change 的違規。另兩個選項是「本 change 先收尾、另開 change 修」與「只修本 change 的違規」。
- 5.1.0 草案提出後，選擇等 5.1.0 定案再一次規劃與派工。另兩個選項是「先修確定的部分，定案後追加」與「02 只修 5.0.0，5.1.0 另開 change」。
- 修正範圍包含 5.1.0 新判定的違規：Records 的內部 helper、UI 測試種子、Orders 的輔助 enum、以工廠建立的測試固定資料，以及 `apps/ios/CLAUDE.md` 的兩條規則。

- **範圍內**：
  - 盤點判為違規的成員。
  - 01 與本 change 只改了內文的既有 `static` (t1p 列出 17 個)。
  - 修正時改到的檔案中，其餘既有的 `static` 也一併對齊，依 `apps/ios/CLAUDE.md`「ios-dev-kit 規範與專案差異」的「改到的檔整檔對齊」。
- **機械型改法**：
  - 只在一處或一個函式使用的常數與 helper，改成直接寫、區域 `let` 或 local function。
  - 只被自己型別的測試本體使用的測試 helper，改成 `private func`。
  - 只在測試本體使用、以自訂工廠建立的固定資料：單一測試型別改成 instance `private let` 或 `private func`；多個測試型別共用時放 `<TypeUnderTest>TestSupport` 的 `static func`，每次重新建立。`@Test(arguments:)` 的不可變資料維持 `private static`。
  - 一兩行就能組裝的受測物件不抽 helper，在 Given 直接建立。
  - 建構 alert 的方法，以及只在實例建立後才呼叫的函式，改成 instance 方法。
- **換持有者的改法** (主對話代定，依 t17 建議與 5.1.0 條文)：
  - `OrderFeeEntryCombination`：`combined`、`fixedAmount` 改成 `OrderFeeEntry` 的 instance 方法；`renaming` 改成 `LedgerOrder` 的 instance 方法，基準用自己的 `feeBaseAmounts`。03 的合併訂單合成同名費用時也走這組方法。
  - `FeeItemReferences`、`PaymentMethodReferences` 的 `renaming`／`removing`，以及 `OrderSourceMerging.merged`，改成 `OrderSourceInfo` 的 instance 方法。方法放進 `Core/Domain/OrderSourceInfo.swift`。7.2 原本放在 `Features/Lookups/Domain/` 的 `OrderSourceInfo+<行為>.swift`，7.7 審查後依下方「跨檔 extension」併回主檔。
  - `FeeBaseAmounts.foreignCardPayment(itemCost:foreignDomesticShipping:)` 改成 `FeeBaseAmounts` 的 `init(itemCost:foreignDomesticShipping:chargedAmount:)`，03 的報價也用這個 init。
  - `FeeItemRejectionMessage.resource` 改成 `FeeItemRejection` 的 instance 方法 (`localizedMessage(locale:)`)，放在 `Features/Lookups/Domain/FeeItemRejection.swift`。
  - 01 的 `OrderMerge.merged` 改成 `LedgerOrder` 的 instance 方法，只被它使用的 helper 隨之改成 local function。
  - **只有一個呼叫型別的 Orders 輔助 enum 收回 Feature**：
    - `OrdersCascadeOperations` 的函式收回 `OrderWritesFeature`，被多個型別使用的 `Request` 移成獨立型別。
    - `OrdersMergeFlowOperations` 收回 `OrdersFeature`。
    - `OrdersContainerPlan+Presentation.swift` 的 `newOrder`、`mergeConfirmation` 改成 `OrdersFeature.State` 的方法；`mergedOrder` 只是轉呼叫，直接寫在呼叫處。
    - 原本直接測這些函式的測試改經 Feature 驗證；`ProjectionWriteBoundaryGuardsTests` 依新位置改寫，守門範圍不縮小。
    - `OrdersContainerPlan` 在其他檔案的成員不在範圍內。
  - **UI 測試種子改成 init 注入的型別**：`BLUITestSeedData` 以 `static func` 對傳入的容器做 insert 與 save，呼叫者是 UI 測試 harness，不在 5.1.0「資料存取 helper」允許的入口 (Database 實作、Service 正式實作、版本化 migration callback) 內。改成持有 `ModelContext` 的型別，由 harness 建立、呼叫，並決定何時 save。
  - **只給單一測試型別使用的掃描器 enum** (`ActionGroupingScanner`) 收進該測試型別。
  - **跨檔 extension 併回主檔** (7.7 審查後，**使用者 2026-11-19 決定**)：kit「Extension 的使用時機」只允許兩種跨檔 extension 自己的型別：TCA 的 `+Path`／`+Destination` 與 `+Fixture`。本 change 新增的 9 檔併回各自型別的主檔：
    - `OrderSourceInfo+<行為>.swift` 3 檔併回 `OrderSourceInfo.swift`。
    - `FeeItemRejection+Message`、`OrderSourceRejection+Message`、`OrderSourceConfigurationViolation+Message` 併回各自的 Domain 檔。
    - `FeeCalculation+Presentation`、`FeeRateBase+Presentation`、`FeeRounding+Presentation` 併回 `Core/Domain/` 的列舉檔。顯示文字只用 Foundation 的 `LocalizedStringResource`，Domain 可以持有。
    - 此處取代 6.3「`*+Message.swift` 維持」與「費用列舉的顯示文字放 `Presentation/Formatting/`」兩項主對話代定。
    - 專案既有的同型檔記為後續，不在本 change 處理：`OrderStatus+Presentation`、`OrderDraft+WriteResult`、`LedgerOrder+OrderMutation`、`LedgerOrder+Samples`、`OrdersContainerPlan+Writes`／`+Requests`。
  - **命名依 kit** (7.7 審查後，主對話代定)：
    - 遷移專用的資料存取 helper `FeeBackfillMigration` 改名 `FeeBackfillRecords` (`<Name>Records`)。
    - 種子型別統一為 `BLUITestSeed<主題>`。
    - kit 後綴清單沒有 `Builder`，共用的訂單建構型別因此改名 `BLUITestSeedOrderValues`。
- **合格、不改**：
  - 只使用呼叫端 `context` 的 `<Name>Records` 對外函式 (`FeeItemRecords`、`OrderSourceRecords`、`NameLookupRecords`、`PaymentMethodRecords`、`LookupRecordDispatch`、`FeeBackfillRecords.fillMissing`)，內部 helper 依判斷順序處理。
  - `FeeBackfill.backfill`。
  - 以字面值呼叫值型別初始化器的常數 (例如 `PaymentMethodFlags.none`)。
  - 跨多個測試型別共用、在暫存目錄建立磁碟容器的 `ResidueProbeModels.makeDiskFixture`：用途表的「測試支援」沒有禁止 I/O，I/O 禁令的理由 (測試才能替換) 不適用於測試支援本身，主對話代定為合格。
- **行為不變**：受影響的測試只改呼叫方式、helper 宣告與固定資料的寫法，斷言與 `spectra-scenario` 標記保留；改經 Feature 驗證的測試逐條保留原預期值。這組任務不新增可觀察行為，因此不另寫先失敗的測試。
- **範圍外**：
  - `OrderFeeEntryResolver` 的 `newOrderEntries`、`selectingOrderSource`、`selectingPaymentMethod`：production 沒有呼叫端，持有者要等 `03-order-quote-fee-entries` 的訂單草稿形狀決定，帶進 03 的 ingest (主對話代定，依 t17 建議)。只被一個函式使用的 `bringingIn` 照機械型修。
  - 本 change 沒有改到的檔案中既有的 `static` (例如 `OrderEditPickerOperations`、`OrderService`、`CampaignService`、`OrdersContainerPlan` 其他檔的成員)。
  - `BLUITestHarness.swift` 既有的可變 `static var modelContainer` 與三個做 I/O 的 `static func` (`resetPersistedState`、`preparePersistentStoreURL`、`removePersistentStore`)：7.5 只改了種子的呼叫處。要修就得一併重整 `AppLaunchConfigurator` 的啟動持有關係 (01 與本 change 都沒有改過它，它本身也有同類的 `static` 啟動函式)，**使用者 2026-11-19 決定本 change 不修、記為後續**，是「改到的檔整檔對齊」的明記例外。
  - `BuyLedgerSchema` V15→V16 遷移的 `nonisolated(unsafe) static var carriedNames`：
    - 5.1.0 判違規，不開例外。kit 維護 session 以 macOS 自建的同型寫法實測，`didMigrate` 崩潰或丟錯後重開會遺失資料，遷移卻回報成功 (未跑 BuyLedger 本身，iOS 未測)。
    - kit 的建議是跨 stage 的資料留在資料庫，以中間 schema 保留新舊資料，移除舊資料前完成可重跑的回填、`save()` 與驗證。
    - 使用者 2026-11-19 決定在 `03-order-quote-fee-entries` 開始前修正，不在本 change；`.claude/rules/ios-data-layer.md` 改 `@Model` 類別名那條指定此寫法，到時一併改寫。

決策來源：
- 使用者決定：修正範圍、等 5.1.0 定案再派工、`carriedNames` 的時程。kit 條文的四項裁決由使用者在 kit 維護 session 決定。
- 主對話代定：換持有者的改法、`OrderFeeEntryResolver` 移到 03、`makeDiskFixture` 判合格。

### 依 ios-dev-kit 6.0.0 補齊常數與 local function

ios-dev-kit 6.0.0 由使用者在 kit 維護 session 定案，2026-11-19 發布 (ios-dev-kit commit `b461b58`，安裝版已更新)。與本 change 相關的條文：
- 常數：同一型別只被 instance 成員共用的常數寫 instance `let`。只有型別無法或不宜保存 instance 常數時才用 `static`：有 case 的 `enum`、保存後會改變自動合成的遵循或編碼輸出、`@Model`。測試固定資料只被一個測試方法使用時寫區域 `let`；跨測試型別共用、以自訂工廠建立的寫 `static func`。
- local function：只被一個函式使用且達拆分門檻的邏輯，抽成同型別的 private 方法。local function 只用在同一函式內重複、需要捕捉外層區域變數的短邏輯，不可巢狀，也不可逃逸。
- 正式程式碼不以 `static` 建立或保存 Database 與儲存容器 (含 `ModelContainer` 與包著它的值)。

01 與本 change 改到的 272 個 Swift 檔由 t17、t1p 唯讀盤點兩輪 (皆為實際計數)：
- `static let` 198 個：合格 177 個，應改 19 個 (都在測試)，另有 `PersistenceContainer.bootstrap` 判為違規 (見範圍外)。
- local function 24 個：合格 5 個，應改 18 個，判斷不明 1 個。
- 只被一個測試方法使用的測試 helper 21 個：合格 16 個，應改 4 個，判斷不明 1 個；Page Object 另有 2 個應改。
- 已改或要改成 instance 常數的 14 個，所在型別都沒有自動合成 `Equatable`、`Hashable`、`Codable`，也不是 `@Model`。
- 本 change 新增的 `RootFeatureFeeItemTestSupport` 與既有的 `Support/RootFeatureTestSupport.swift` 同屬 `RootFeature`，違反 kit「一個受測型別只有一個 TestSupport」。5.1.0 已有這條，6.3 與 7.7 的審查沒有發現。

**使用者 2026-11-19 的決定**：
- 種子的 5 個常數 (`BLUITestSeedCategoryFilter` 的 `campaignA` 至 `campaignC`、`BLUITestSeedLargeCategoryFilter.campaignName`、`BLUITestSeedData.orderSourceNames`) 改 instance `private let`；`BLUITestSeedData.insertLookups(categoryNames:paymentMethods:)` 的三層 local function 改成 private 方法，只有一行 `filter` 的 `acceptedPaymentMethods` 直接寫回兩個分支。這兩項在 6.0.0 定案前決定，kit 隨後依此修改條文。`BLUITestSeedData.categoryNames` 被當成參數預設值，屬「沒有可用的實例」，維持 `static`。
- 盤點只涵蓋 01 與本 change 改到的檔，應改的全部在本 change 修。另兩個選項是「只修測試與種子」與「全部記後續」。
- `OrderWritesFeatureTestSupport.original`／`other` 以 `LedgerOrder.fixture` 建立卻寫 `static let`，但這個檔不在範圍內，改它會連動 8 至 9 個測試檔，記為後續。
- `PersistenceContainer.bootstrap` 本 change 不動，另開 change 遷移成「由 App 進入點建立一次，以 `prepareDependencies` 注入 Database」；`apps/ios/CLAUDE.md` 改寫容器條目，並列入過渡例外。

**改法** (依盤點判定；分工與 7.10 至 7.13 的切法由主對話代定)：
- 正式程式碼的 local function：只被一個函式使用且達門檻的，改成同型別的 private 方法 (所在函式是 `static` 時跟著 `static`)；本體一兩行、在同一函式內各自求值的，直接寫回各處；捕捉外層變數、在同一函式內重複的短邏輯維持 local function。
- 測試：只在單一測試型別多個測試方法使用的 `private static let` 改 instance `private let`；只用一次的寫回使用處；`RootFeatureFeeItemTestSupport` 以自訂工廠建立的 4 個常數改 `static func`，併入 `RootFeatureTestSupport` 後刪檔；`MoreDestinationIdentifiers` 的 4 個陣列各只有一處使用，搬到使用處後刪檔。
- 判斷不明的 2 個 (`OrderSourceConfigurationRules.violation` 內的 `feeListViolation`、`BLUITestConfigurationUITests.dateSectionTitle`) 送 kit 維護 session 後，使用者在 kit 定案函式拆分的計法 (併入 6.0.0)：只數本體 `{` 與 `}` 之間非空白、非註解的行，門檻是本體達 15 行；排版換行照實際行數；同一函式內重複、本體 3 行以上的抽 private 方法，只有捕捉外層變數且未達 15 行才寫 local function。兩者依此合格不改。
- 主對話依新計法重數 (腳本計數，抽查 3 個)：盤點時判為「改 private 方法」的 `mergedNotes`、`makePhotoData` (各 13 行)、`FeeBackfill.acceptedPaymentMethods` (14 行)、`renameOrderEntries` (13 行) 未達門檻且只呼叫一次，改為寫回原處；判合格的測試 helper 中 `ToolReadableWidthGuardTests.modifierText` (14 行)、`SchemaShapeGuardTests.literal`、`RootFeatureCampaignLoadingTests.suppressCampaignLoadingLookups` (各 12 行) 也改為寫回原處；`orderSourceConfigurations`、`isAttached` 剛好 15 行，維持方法。
- 行為不變的規則同「依 ios-dev-kit 5.1.0 對齊 `static` 用法」。
- 條文以安裝版為準 (目前 6.0.1)；7.10 至 7.13 派工時 6.0.0 尚未發布，由 7.14 審查依安裝版重新核對。

**依新計法另掃的單次 helper** (t17 唯讀判定，主對話以腳本 `count_body.py`、`scan_single_use.py` 找出候選)：01 與本 change 改到的檔中，同檔只有一處呼叫、本體未達 15 行的 private 方法 32 個，加 t17 補列 1 個：豁免 8 個 (子 View 2、TCA case 寫回後超過十行 6)，腳本誤判 4 個 (以函式參照傳給 `Reduce` 的 `releasePendingNotice`)，alert 建構方法 1 個 (依 6.0.0 搬進 `Destination.State`)，應寫回 20 個。

**kit 隨後定案、使用者 2026-11-19 決定在本 change 修的三項**：
- alert 與 confirmationDialog 的建構方法一律寫在 `extension <Screen>Feature.Destination.State` 的 `static func ... -> Self`，不看行數；只有 alert 的畫面也改用 `Destination` 的 alert case。`FeeItemEditFormFeature`、`OrderSourceEditFormFeature` 的 `@Presents var alert` 因此改成 `Destination`，`mergeConfirmation`、`discardConfirmation` 搬進 `Destination.State`。這取代同日「`discardConfirmation` 不收進 `LookupAlerts`」的決定 (那題問的是跨型別共用)。
- 另開的 `@Presents var notice` 原本依 6.0.0 要併入 `Destination`；7.16 確認流程時發現確認框之後的通知沒有 `onDismiss` 可等，而專案 `.claude/rules/ios-navigation.md` 記錄了 TCA 1.26.2 下兩種 alert 接 alert 會失敗的實測。kit 據此改為 6.0.1 (2026-11-19 發布)：延後顯示的通知保留獨立的 `@Presents var notice`，sheet 之後的等 `onDismiss` 的 view action，確認框之後的由收尾 `Reduce` 在 `destination` 清空後設定。5 個 Feature 因此保留獨立 notice，只調整 `body` 的接線、補上主檔四個取消表單時未標記「表單關閉中」的漏洞 (7.19)。使用者另決定在本 change 實測「通知顯示中又到達新通知」(kit 暫不規定)，結果回報 kit。
- 依 6.0.1，`OrdersPresentationFeature` 把延後顯示的通知存進同一個 `destination`，屬違規，確認框之後的部分正是實測會卡住的寫法；它在 01 與本 change 改過的檔內。使用者決定在本 change 修，先補訂單刪除失敗的 UI 測試記錄修正前結果，再改成獨立 notice (7.20)。
- UI 測試 Page Object 的 `static func open(in:)` 做畫面操作，屬 I/O，不符合「純函式與工廠」。改成 init 只保存 `app`、`open` 為 instance 方法 (例如 `try CustomersScreen(app: app).open()`)，範圍是 9 個 Screen、198 處呼叫與 `.claude/rules/ios-ui-tests.md`。Page Object 型別已全部標 `@MainActor`。

**範圍外**：
- 01 與本 change 沒有改到的檔依 6.0.0 對齊，留待全 repo 另案 (與 5.1.0 的範圍外合併處理)。
- `PersistenceContainer.bootstrap` 的遷移 (使用者決定另開 change)。App 進入點先以 `RuntimeEnvironment` 判斷執行環境再開容器：只有正式啟動建立磁碟容器並注入，Preview 沿用 `previewValue`，單元測試不注入，UI 測試依 `-uiTesting` 注入測試資料庫 (`prepareDependencies` 撤不回已開啟或遷移的磁碟資料庫)。遷移要驗證 `BuyLedgerApp.init` 與 `AppDelegate` 設定的執行順序、degraded 時的復原與畫面切換，以及 UI 測試 harness 不重複準備同一個依賴。

決策來源：
- 使用者決定：上列四項；kit 6.0.0 的條文由使用者在 kit 維護 session 定案。
- 主對話代定：7.10 至 7.20 的切法與實作者指派；`OrderService` 寫回後抽共用的取記錄方法、`XCTestCase+PlatformScope` 合併重複方法 (t17 建議，使用者選擇「採 t17 的替代做法」)。
- agent 判定：各成員合格或應改的判定由 t17、t1p 盤點，主對話抽查 `RootFeatureFeeItemTestSupport`、`MoreDestinationIdentifiers` 兩項後採用。

### 合併時讀取被合併訂單失敗的錯誤轉換不另寫測試

7.21 收窄 `OrderService` 為測試開放的讀取接縫後，`mergeOrders` 在交易內的兩處讀取 (查新訂單編號是否已存在、讀出被合併的訂單) 失敗時把錯誤包成 `OrderError.storage` 的 `catch`，沒有測試會執行到 (2026-11-20 `/spectra-verify` 的 Warning)。`OrderServiceMergeFailureMappingTests` 改用 `MockBuyLedgerDatabase` 的 `.writeFailureAfterBody`，在交易主體之後丟出已包好的 `.storage(.fetchFailed)`，只驗證錯誤原樣傳到呼叫端、交易沒有落盤。

**使用者 2026-11-20 決定記為排除，不另寫測試**。理由：
- 這兩處讀取用的是 `database.write` 交給主體的真正 `ModelContext`，`MockBuyLedgerDatabase` 只能讓整個 `read` 呼叫失敗 (不執行主體)，或在 `write` 主體之後注入失敗 (丟錯、存檔失敗)。要讓主體內的讀取失敗，得新增改變交易內 context 的替身模式，也就是 7.21 剛收窄的那類為測試開放的接縫。
- `catch` 內只把錯誤原樣包成 `.storage`；主體丟錯時整筆交易丟棄，由 `BuyLedgerDatabase.write` 的共用路徑處理。

之後替身若能在不新增正式程式碼接縫的前提下讓交易內的讀取失敗，再補「回傳 `.storage(.fetchFailed)` 且沒有寫入」的測試。

決策來源：使用者決定記為排除；排除理由由主對話整理。

## Implementation Contract

**行為**

- 「主檔管理」新增「費用項目」：可以新增、編輯 (名稱、算法、比例基準、尾數處理、預設值、新訂單自動帶入)、刪除；比例的預設值以百分比輸入。
- 訂單來源的動作改成「編輯」，可以改名稱、設定費用 (例如平台手續費 5%)，以及設定接受的付款方式和各自的費用 (例如信用卡的金流手續費 2%)。
- 訂單來源或費用項目改名撞到既有名稱時，詢問是否合併，依「帶設定的主檔改名就地更新，撞名時詢問是否合併」處理。
- 更新 App 後，主檔自動出現三個費用項目與組合，既有訂單帶著自己的費用清單；訂單的獲利、編輯畫面、報價與圖表在本 change 不變。

**介面與資料形狀** (`Core/Domain/` 的手寫型別，名稱為實作基準)

- enum `FeeCalculation`：`fixedAmount`、`rate`
- enum `FeeRateBase`：`foreignCardPayment`、`chargedAmount`
- enum `FeeRounding`：`unrounded`、`roundUp`、`roundHalfUp`、`roundDown`
- enum `FeeEntryOrigin`：`orderSource`、`paymentMethod`、`other`
- struct `FeeItemInfo`：`name`、`calculation`、`rateBase`、`rounding`、`defaultValue` (`Decimal`；比例存小數，例如 5% 存 0.05；固定金額存 TWD)、`appliesToNewOrders` (`Bool`)
- struct `FeeItemValue`：`feeItemName`、`value`
- struct `AcceptedPaymentMethod`：`paymentMethodName`、`fees: [FeeItemValue]`
- struct `OrderSourceInfo`：`name`、`fees: [FeeItemValue]`、`acceptedPaymentMethods: [AcceptedPaymentMethod]`
- struct `OrderFeeEntry`：`name`、`calculation`、`rateBase`、`rounding`、`value`、`origin`
- `LedgerOrder`：新增 `var feeEntries: [OrderFeeEntry] = []`，舊欄位保留
- `LookupCatalog`：新增依名稱排序的 `feeItems` 與帶設定的 `orderSourceInfos`；既有的 `orderSources` 名稱清單改由 `orderSourceInfos` 衍生，只讀名稱的消費端不用改
- `LookupService`：`updateFeeItem(originalName:edited:onCollision:)`、`updateOrderSource(originalName:edited:onCollision:)`、費用項目的讀取、新增、刪除，以及選擇器新增付款方式的單一寫入；`renameItem` 只接受商品類別與對帳狀態 (`LookupManagedKind`，或 4.2 依資料語意改名後的型別)；新的讀寫放在 `Features/Lookups/Data/` 的 `FeeItemRecords`、`OrderSourceRecords`
- 持久化：新增 `FeeItemRecord`；`OrderSourceRecord` 新增 `fees`、`acceptedPaymentMethods` (預設空陣列，元素是持久層自有的 Codable struct)；`OrderRecord` 新增 `feeEntries` (同上)；V18 為 target，V17 凍結為 shadow

**失敗模式**

- 主檔或訂單來源設定寫入失敗：沿用主檔管理現有的一次性錯誤提示，畫面清單不變。
- 業務規則拒絕 (被引用時改算法、算法不同且被引用時合併、設定重複、撞名)：不是持久化錯誤，服務以回傳的結果列舉表示，不用 `PersistenceError`，表單依結果顯示原因。
- 改名、刪除、合併連動訂單與訂單來源設定時，主檔與連動資料必須在同一筆交易內寫入，失敗時兩邊都不變。
- 遷移失敗：沿用現有機制，保留原始 store 檔並顯示阻斷式復原畫面。

**驗收標準**

- 單元測試涵蓋：費用金額計算 (四種尾數處理 × 兩種算法 × 兩種基準)、帶入與切換規則、名稱排序、同名費用合成、改名與刪除連動、撞名合併 (訂單來源聯集、費用項目兩種設定、訂單同名費用合成)、V17 → V18 落地 store 遷移 (含主檔建立、組合費率取最近一張、零費率不建立)、`propertiesToFetch` 守門。
- `PersistedValueShapeTests` 涵蓋新的持久層 struct 與四個費用列舉的 raw value，`SchemaShapeGuardTests` 涵蓋 V18，0 失敗。
- UI Automation 實測：新增費用項目、設定訂單來源的費用與接受的付款方式、改名撞名時的合併詢問，在 iPhone 17 (iOS 26.5) 與 iPad Air 11-inch (M4) 各 0 失敗。
- 文件同步：`.claude/rules/ios-data-layer.md` 的 stage 種類、內嵌型別與落盤 enum 清單、主檔改名段落與 `apps/ios/README.md` 的專案結構反映現況。

**範圍**

- 範圍內：費用型別與純函式、V18 遷移、主檔目錄與服務、費用項目與訂單來源的管理畫面、種子資料、主檔管理的 UI 測試；依 ios-dev-kit 5.1.0 與 6.0.0 對齊 01 與本 change 的 `static` 與 local function 用法 (見「依 ios-dev-kit 5.1.0 對齊 `static` 用法」與「依 ios-dev-kit 6.0.0 補齊常數與 local function」)。
- 範圍外：訂單公式、訂單編輯的費用區與付款方式篩選、報價、合併的費用規則、詳情與分析頁圖表 (`03-order-quote-fee-entries`)；移除舊費率欄位、貨到付款旗標與 V19 (`04-remove-legacy-fee-fields`)；費用的時間版本、追溯套用、CloudKit 同步、主檔改用穩定識別碼。

## Risks / Trade-offs

- [這是專案第一次「讀舊欄位、算出新欄位」的遷移] → V18 以落地 store 測試鎖住結果與 stage 種類，不憑文件推論。
- [遷移時用「最近一張訂單」的費率當預設值，遇到特例訂單時預設值會不對] → 只影響之後的新訂單，使用者可以在主檔修正；舊訂單的費用用的是各自的快照。
- [V18 單獨發版會讓 `04-remove-legacy-fee-fields` 的補救條件失準] → 本 change 到 `04` 之間不出 TestFlight，見「Schema V18 以單一自訂階段遷移並建立初始主檔」。
- [主檔名稱以正體中文寫入，英文介面的使用者會看到中文名稱] → 名稱是使用者資料，可以改名；介面標籤本身仍會在地化。
- [訂單來源從名稱清單變成帶設定的資料，寫入名稱清單的地方都要改] → `orderSources` 保留為由 `orderSourceInfos` 衍生的名稱清單，只讀名稱的消費端不受影響。
- [整份採用回傳的目錄是後到者為準：兩筆寫入的回應順序若與提交順序相反，較舊的目錄會蓋掉較新的] → 目前訂單表單是 modal，管理端與選擇器新增不會同時在途；之後加入背景寫入 (同步、匯入) 時，在回傳值加遞增序號並忽略較舊的。
- [刪除主檔項目後，訂單來源設定引用的名稱可能殘留] → 刪除與改名在同一筆交易內連動訂單來源設定，並有單元測試守住。
- [任務數 15 項，剛好在 Spectra v3.1.0 規模上限內；2.1、3.2、4.1、4.2 與 5.1 估計各超過 1 小時 (未實測，以派工到勾選的時間確認)] → 不再細拆：這幾項各自是一個可獨立驗證的行為，拆開會讓服務與畫面的測試分屬兩個任務。
- [2026-11-19 加入 ios-dev-kit 5.1.0 的 `static` 修正 (第 7 節 7.1 至 7.8) 後任務增為 23 項，未完成的 11 項，仍在 15 項以內；7.5 與 7.6 估計各超過 1 小時 (未實測，以派工到勾選的時間確認)] → 修正依檔案分成六包，各包只改自己的檔案，審查與完整回歸各集中一次，避免兩台 UI 回歸重跑兩次。
- [2026-11-19 再加入 ios-dev-kit 6.0.0 的修正 (7.10 至 7.14) 後任務增為 28 項，未完成的 9 項；條文尚未發布] → 7.10 至 7.13 依檔案分四包同時進行，判斷不明的 2 個等 kit 回覆；發布版若與轉述不同，以發布版重新核對改到的檔。

## Migration Plan

1. 本 change 不單獨發版，與 `03-order-quote-fee-entries`、`04-remove-legacy-fee-fields` 一起出版。V17 → V18 以落地 store 測試驗證；裝置上以 V17 的 store 升級到 V19 的實測在 `04-remove-legacy-fee-fields`。
2. 回滾：V18 → V17 沒有反向遷移；發版前的落地 store 遷移測試是主要防線。
