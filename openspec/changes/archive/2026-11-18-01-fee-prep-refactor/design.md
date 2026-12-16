## Context

自訂費用項目 (原 change `custom-fee-items`) 依 Spectra v3.1.0 的規模檢查拆成四個依序串接的 change，使用者 2026-11-17 選定：

| change | 內容 |
| --- | --- |
| `01-fee-prep-refactor` (本 change) | 行為不變的整理 |
| `02-fee-items-and-lookups` | 費用型別與金額計算、V18 遷移、主檔資料與管理畫面、種子資料 |
| `03-order-quote-fee-entries` | 訂單公式、成本圖表、合併、訂單編輯與報價改用費用清單 |
| `04-remove-legacy-fee-fields` (由 `custom-fee-items` 改名) | 移除貨到付款旗標與舊費率欄位、V19 |

下列決策原本寫在 `custom-fee-items` 的 design，經過四輪提案審查 (t1w 為 opus-xhigh-reviewer、t1x 為 fable-arch-reviewer)；本 change 只收行為不變的部分，決策來源沿用原紀錄。現況 (2026-11-17 在 `60a929a7` 以 grep 實測)：

- `LedgerOrder` 沒有顯式 init。production 有 11 處以 memberwise init 逐欄建構訂單：`LedgerOrder.swift` 7 處 (5 個 `renaming*`、`removingCampaign`、`applyingPaymentMethodFlags`)、`LedgerOrder+OrderMutation.swift` 的 `mutated` 1 處、`OrderDraft+WriteResult.swift` 2 處、`OrderRecord` 對映 1 處。另有 V15、V16 `OrderRecord` shadow 的 `init(order: LedgerOrder)` 2 處。
- 付款方式的三個布林逐欄傳遞：production 有 29 個檔案、76 處以 `isCashOnDelivery:` 標籤宣告或傳遞。`OrderMerge.Draft` 與 `PaymentMethodSource` 也帶 `isCashOnDelivery`，production 沒有讀取者，只有 `OrderMergeTests` 的 `makeDraft_僅副訂單為無卡_付款資訊取副訂單` 斷言它。
- `LookupService.swift` 單檔包辦四種主檔。`LookupManagementFeature` 以 `LookupKind` 分流四種主檔的 reducer 與 view。`LookupCatalogFeature` 依 `LookupKind.allCases` 分四次讀取，寫入成功後再以 `LookupCatalog` 的 `add`、`remove`、`rename` 逐項更新記憶體。
- 三個要凍結的 record 都有 `#Index` (`OrderRecord` 是 `id`、`date`，`PaymentMethodRecord`、`OrderSourceRecord` 是 `name`)，`OrderRecord` 另有 `@Attribute(originalName: "verificationStatus")`；現有的 V15、V16 `OrderRecord` shadow 都不帶索引。`PaymentMethodRecord`、`OrderSourceRecord` 從 V15 起一直由各版本共用 top-level 型別。SwiftData 的 target 是 V17，floor 是 V15，CloudKit 為 `.disabled`。

相關的既有決策：`lookups-style-compliance` 的「改動前先錄主檔管理的 snapshot 與 UI 測試」。本 change 拆分主檔管理 Feature 時，同樣以拆分前已存在的 `SnapshotLookupsTests` 與 `LookupManagementUITests` 守住畫面與操作不變。

## Goals / Non-Goals

**Goals:**

- 訂單只在一處逐欄建構，之後新增欄位只需要改一處。
- 付款方式旗標整體傳遞，合併訂單沿用編輯草稿的同一條對映。
- 主檔服務依種類分檔；主檔目錄一次讀出，每筆寫入回傳完整目錄並由管理端整份採用。
- 付款方式與訂單來源各自擁有管理 Feature，共用管理 Feature 只管商品類別與對帳狀態。
- 保留的 schema 版本不再依賴 domain 型別，形狀以字面值守門鎖住。

**Non-Goals:**

- 不改任何使用者看得到的行為、畫面或文字，也不改 schema 形狀與指紋。
- 不新增費用項目、訂單來源設定或費用清單 (`02-fee-items-and-lookups`)。
- 不移除貨到付款旗標的功能與資料欄位 (`04-remove-legacy-fee-fields`)；本 change 只刪除合併草稿上沒有讀取者的那一份。
- 不改訂單來源的改名行為：訂單來源管理拆成自己的 Feature 後，仍維持現行的新增、改名、刪除。

## Decisions

### 訂單重建與付款方式旗標先收斂

- **訂單重建輔助**：`LedgerOrder` 的 7 個重建函式與 `mutated` 改成呼叫同一個「未指定就沿用原值」的重建輔助。`02-fee-items-and-lookups` 新增的 `feeEntries` 在擴充期間帶預設值 `[]`，漏傳會被靜默清空，所以收斂要在新增欄位之前完成。
- **付款方式旗標**：三個布林改成以 `PaymentMethodFlags` 整體傳遞：`PaymentMethodRecord` 提供旗標的讀寫 extension，`PaymentMethodFlags` 提供合併運算，`PaymentMethodInfo` 提供無旗標的工廠，`OrderEditFeature.State` 改成單一 `selectedPaymentMethodFlags`。
- **合併改回傳訂單值**：刪除 `OrderMerge.Draft` 與 `OrdersMergeFlowOperations` 中逐欄複製到編輯草稿的程式碼。合併改成回傳訂單值，再走 `OrderDraft(original:)` 同一條對映。`OrderDraft.resolveWriteResult` 改成草稿的 instance 方法，吃明確的值 (照片狀態、合併來源、付款方式旗標)，不吃整個 `OrderEditFeature.State`。

決策來源：使用者選擇納入 (審查者 t1x 建議)。

### 合併草稿不再帶貨到付款旗標

規格「Merged draft prefill rules」寫著合併草稿的貨到付款旗標跟著提供付款方式的那張訂單，但這個欄位在 production 沒有讀取者：儲存時的旗標由付款方式主檔決定。本 change 刪除這個欄位，規格同步刪除這句，屬於更正無法觀察的描述，不是行為改變。

決策來源：主對話 (拆分時依現況改寫規格)。

### 主檔服務先依主檔種類拆成輔助型別，再改讀寫介面

**Supersedes**: 01-fee-prep-refactor / 主檔服務先純搬移拆檔，再改讀寫介面

- **拆成輔助型別**：`LookupService.swift` 的私有靜態函式依主檔種類搬到同目錄的三個無 case enum，每個型別一檔、只放 internal `static func`：`LookupRecordDispatch` (依 `LookupKind` 分派)、`NameLookupRecords` (純名稱主檔的泛型讀寫與各種類改名)、`PaymentMethodRecords` (付款方式的讀寫、撞名合併、筆數與編輯)。`LookupService` 主檔只留 struct、Nested Types、`DependencyKey` 與 `DependencyValues`，`liveValue` 改呼叫這些型別。函式本體除了跨型別呼叫加上型別名以外不改，簽名不變、測試檔不改，審查時才分得出哪些是原樣搬過去的。輔助型別只接收 `ModelContext` 或 `BuyLedgerDatabase` 參數，不宣告 `DependencyKey`、不以 `@Dependency` 取用資料庫，所以不算新的資料庫服務。`apps/ios/CLAUDE.md`「`Data/` 只平放 Service 主檔」一併改寫，涵蓋只給 Service 內部用的輔助型別。
- **不用跨檔 extension**：原本規劃拆成 `LookupService+<分類>.swift` extension 檔，但 ios-dev-kit `formatting.md` 明列「避免跨檔 extension 自己的型別，包含依子領域拆出的 `<Name>+<Domain>.swift`」，型別過大時要拆責任成獨立型別；本專案沿用既有「重複的讀寫分派收進同域輔助型別」的寫法 (`apps/ios/CLAUDE.md`)。`02-fee-items-and-lookups` 的 tasks 寫到「`LookupService` 的費用項目 extension」「`Features/Lookups/Data/` 的 extension 檔」的地方，在 02 開始實作前改成對應的輔助型別。
- **單次讀取**：主檔目錄改成單次 `database.read` 讀出完整目錄，取得一致的快照，但讀取內仍逐種類容錯：服務回傳「目錄＋讀取失敗的種類集合」，由 Feature 保留失敗種類原本的值，其他種類照常替換。各管理畫面的初次讀取也改用這個單次讀取，以自己的種類是否在失敗集合內決定要不要顯示清單上方的失敗訊息，逐種類的 `fetchItems(kind)` 刪除，不留兩套讀取介面。`hasLoaded` 只由啟動讀取設定。
- **失敗種類的列舉**：讀取失敗追蹤、入口標題、圖示、新增按鈕與空狀態文字，改用一個涵蓋全部主檔種類的列舉 (本 change 為四種，`02-fee-items-and-lookups` 補費用項目)。`LookupKind` 只留訂單引用與改名的對映，`MoreFeature.Entry` 才不會有兩個文字來源。

決策來源：單次讀取與拆檔由使用者選擇納入；拆成輔助型別而非跨檔 extension 由使用者 2026-11-17 決定 (實作 2.1 時發現與 kit 衝突，主對話提出三種處理)；失敗種類集合由主對話採納 t1x 第二輪建議；拆檔與改介面分成兩步、刪除 `fetchItems(kind)`、UI 文字歸屬由主對話採納 t1x 第三輪建議。

### 主檔寫入以交易結尾讀出的完整目錄更新記憶體

`LookupService` 的每一筆寫入 (新增、改名、刪除、付款方式編輯、選擇器新增) 都在同一個 `write` closure 結尾、`save()` 之前讀出完整目錄並回傳 (原本回傳的訂單照舊一起回傳)，管理端一律整份採用。這次讀取不沿用啟動讀取的逐種類容錯：讀取失敗時整筆寫入失敗、丟棄 context，否則整份採用會把讀失敗的種類清空。寫入結尾用的是另一個只會丟錯、回傳型別不含失敗集合的讀取函式，誤用啟動讀取會變成型別不符。不寫入就提早返回的路徑 (新舊名稱相同的改名、空白名稱的付款方式編輯) 回傳 `nil`，表示不採用，避免拿空目錄整份覆蓋。

付款方式編輯的呼叫端 `PaymentMethodCorrectionFeature` 自己持有 `@Shared(.lookupCatalog)`，直接採用回傳值，目錄不經 More 傳到 Root；`PaymentMethodEditPlan` 不帶目錄。改成整份採用後，`LookupCatalog` 的 `add`、`remove`、`rename` 沒有呼叫端，連同它們的測試案例一起刪除，`replaceItems` 保留給部分失敗的讀取。之後 `02-fee-items-and-lookups` 的跨種類連動 (例如刪除付款方式時同步訂單來源的接受清單) 因此不需要記憶體側的對應邏輯。

決策來源：每筆寫入回傳完整目錄由主對話採納 t1x 第二輪建議；讀取失敗的處理與既有種類先改由主對話採納 t1w 第二輪建議；提早返回的 `nil`、`PaymentMethodCorrectionFeature` 直接採用由主對話採納 t1x 第三輪建議；寫入不改變 `hasLoaded` 由主對話決定；結尾讀取用獨立函式由主對話採納 t1w 第三輪建議。

### 付款方式與訂單來源各自擁有管理 Feature

- **共用元件先抽出**：清單 view (`LookupItemList`)、「一次性失敗提示＋表單關閉後才呈現提示或確認」的狀態與操作，以及 `MoreView` 分欄層的呈現宿主 (`LookupManagementPresentations`；依 `ios-navigation.md`，管理畫面本體不掛呈現修飾子，否則 iPad 分欄收合時呈現會失效) 先抽成各管理 Feature 共用的元件，再拆 Feature，不複製多份提示時序邏輯。
- **依序拆出**：先拆付款方式管理 (含編輯表單與回溯確認)，再拆訂單來源管理；訂單來源暫時維持現行的新增、改名、刪除。`LookupManagementFeature` 最後只剩商品類別與對帳狀態，改吃宣告在 `Features/Lookups/Domain/` 的窄型別，建不出其他種類。
- **入口與守門**：`MoreFeature.Entry` 與 `Path` 是手寫列舉，依管理 Feature 列 case (付款方式、訂單來源、共用管理的兩種)，不直接包失敗種類的列舉。服務歸屬守門改成正向規則：只有 `Features/Lookups/` 可以宣告可寫入的 `.lookupCatalog`。
- **測試搬移**：付款方式與訂單來源的案例搬到新 Feature 的測試，搬移前後的案例名稱清單一致 (記進驗證紀錄)。`RootFeaturePaymentMethodRenameTests` 的 `more_付款方式改名_透過委派改寫訂單` 走的共用改名表單在付款方式拆出後不存在 (畫面本來只提供編輯)，直接刪除並記錄。

決策來源：拆分由使用者決定 (審查者建議方向二)；共用元件與正向守門由主對話採納 t1x 第二輪建議；呈現宿主列入共用元件由主對話採納 t1x 第三輪建議。

### 歷史版本先脫鉤與凍結，並以形狀守門鎖住

- **脫鉤**：V15、V16 的 `OrderRecord` shadow 改成只吃原始值，不再以 `init(order: LedgerOrder)` 讀 domain 型別；`SchemaMigrationTests` 改用原始值建立舊 store。
- **凍結**：`PaymentMethodRecord`、`OrderSourceRecord` 凍結成 V15、V16 引用的 shadow。target 的 `models` 必須引用 top-level 型別，所以 V17 留到 `02-fee-items-and-lookups` 新增 V18 時才凍結。
- **形狀守門**：`SchemaMigrationTests` 建出的舊 store 用的是程式內的版本定義，凍結漏了測試仍會全綠。因此新增 `SchemaShapeGuardTests`，對每個保留版本以 `Schema(versionedSchema:)` 取出各 entity 的屬性名稱、型別、是否 optional、屬性選項 (含 `originalName`、unique)、`indices` 與 `uniquenessConstraints`，並以 `NSManagedObjectModel.makeManagedObjectModel(for:)` 取得 `entityVersionHashesByName`，和字面值清單比對。V15 至 V17 的字面值在本 change 取得，此時 V17 仍引用 top-level，取到的就是使用者裝置上的真實形狀；之後凍結 V17 的工作不得修改這些字面值。實作者不能執行程式，字面值由主對話在派工前以暫時的測試在 HEAD 印出 (先以 Apple 文件確認這兩個 API 在 iOS 26 可用)。

決策來源：shadow 脫鉤與凍結、凍結矩陣與歷史形狀守門由主對話採納 t1x 第二輪建議；守門比對範圍擴大到索引與屬性選項由主對話採納 t1w 第二輪建議；字面值的取得時點由主對話採納 t1x 第三輪建議。

### 字串目錄、identifier 與規則文件由主對話統一寫入

`Localizable.xcstrings`、`BLAccessibilityID+*.swift`、`.claude/rules/` 與 `CLAUDE.md` 都只有一份，好幾條任務都要改。實作者在回報裡列出新的字串 key 與中英文、identifier 名稱與規則文件的改寫文字，由主對話統一寫入；移除某個 key 或常數的最後一處使用時也列出，主對話 grep 確認沒有其他引用後刪除。本 change 預期不新增字串，主檔管理拆分若需要新的 identifier 同樣照辦。

決策來源：主對話採納 t1x 第二輪建議；規則文件比照辦理採納 t1x 第三輪建議。

### 審查後的收尾：static 歸屬、無引用的測試掛鉤與兩個不符現況的情境

- **改名目標正規化歸 `LookupItemRename`**：`normalizedRenameTarget(oldName:newName:)` 只處理字串、不接 `ModelContext`，放在 `LookupRecordDispatch` 與 `apps/ios/CLAUDE.md`「輔助型別只放接收 `ModelContext` 或資料庫參數的 static func」矛盾。它的兩個參數正是 `LookupItemRename` 的兩個欄位，改成該型別的 computed property，由 `LookupService.renameItem` 呼叫。
- **`resolveWriteResult` 改成 instance 方法**：宣告在 `extension OrderDraft` 卻以 `draft:` 參數傳入自己，改成 instance 方法，呼叫端寫 `draft.resolveWriteResult(...)`；名稱與其他參數不變。
- **刪除無引用的測試掛鉤**：`BLUITestLoadSource` 的 `orderSources`、`categories`、`paymentMethodInfos`、`reconciliationStatuses` 在 `fetchItems(kind)` 刪除後沒有引用；主檔載入失敗的 UI 測試掛鉤是整份目錄一起失敗。
- **刪除兩個與程式不符的情境**：「Compilation errors are confined to the lookups feature」不成立 (Orders 的 `OrderEditOptions`、`OrderEditDraftOperations` 也對 `LookupKind` 窮舉，加新種類時同樣編譯失敗，`.claude/rules/ios-data-layer.md` 已列出)；「An unresolvable management screen is visibly failed, not blank」與其 SHALL 句描述的解析失敗不會發生 (管理畫面由 `MoreFeature.Path` 的 case 決定)，程式也沒有對應的退路。兩者在 HEAD 已與程式不符，刪除後規格只描述現況。`02-fee-items-and-lookups` (parked) 的 lookup-management delta 仍帶著這兩個情境與 SHALL 句，`04-remove-legacy-fee-fields` 帶著 unresolvable 的 SHALL 句與情境 (04 沒有修改「Adding a lookup kind is a compile-time obligation」)，各自 ingest 時刪除：兩者都是 MODIFIED 整段取代，漏刪會在 archive 時寫回主規格且不會報錯。

決策來源：t17 的 static 審查、`/spectra-verify` 與 `/spectra-review` 提出，使用者 2026-11-18 回覆「好，刪掉，在 01 修」；`LookupItemRename` 的 computed property 為 t17 的首選改法，主對話採用。

## Implementation Contract

**行為**：使用者看得到的一切不變。主檔管理四個入口的清單、新增、改名或編輯、刪除、回溯確認、失敗提示與 iPad 分欄行為都和拆分前相同；訂單編輯、合併與儲存結果不變。

**介面與資料形狀**

- `LedgerOrder`：新增一個「未指定就沿用原值」的重建輔助，`LedgerOrder.swift` 與 `LedgerOrder+OrderMutation.swift` 中直接呼叫 `LedgerOrder(` 只剩這一處。
- `PaymentMethodFlags`：整體傳遞，提供合併運算；`OrderEditFeature.State.selectedPaymentMethodFlags`。
- `OrderMerge`：回傳合併後的 `LedgerOrder`；`OrderMerge.Draft` 刪除。
- `LookupService`：啟動與管理畫面的讀取回傳「目錄＋讀取失敗的種類集合」；每筆寫入回傳完整目錄 (不寫入時為 `nil`)；`fetchItems(kind)` 刪除。讀寫的實作分在 `LookupRecordDispatch`、`NameLookupRecords`、`PaymentMethodRecords` 三個無 case enum，只放接收 `ModelContext` 的 `static func`；改名目標的正規化是 `LookupItemRename` 的 computed property。
- `LookupManagementFeature` 只接受商品類別與對帳狀態的窄型別；付款方式與訂單來源各有自己的管理 Feature (型別名稱由實作者依 ios-dev-kit 命名，回報時列出)。
- 保留版本：V15、V16 的三個 record 都是以原始值建立的 shadow；V17 仍引用 top-level。

**失敗模式**

- 寫入結尾讀取完整目錄失敗：整筆寫入失敗，store 與記憶體目錄都不變，顯示該操作原本的一次性失敗提示。
- 啟動讀取某一種類失敗：保留該種類原本的值，其他種類照常替換，訂單照常載入，下一次訂單載入請求重讀。

**驗收標準**

- 完整單元測試 0 失敗；`SnapshotLookupsTests` 無差異。
- `LookupManagementUITests`、`LookupManagementInputFocusUITests` 在 iPhone 17 (iOS 26.5) 與 iPad Air 11-inch (M4) 各 0 失敗。
- 拆分前後的測試案例名稱清單一致，刪除的案例逐一記錄理由。
- `SchemaShapeGuardTests` 0 失敗；暫時改動 V16 `OrderRecord` shadow 的一個屬性型別、拿掉 V16 `OrderSourceRecord` shadow 的 `#Index`，守門都轉紅，還原後雜湊一致。
- `grep -n 'init(order: LedgerOrder)' apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift` 輸出 0 行。

**範圍**

- 範圍內：上述訂單重建、旗標、合併、主檔服務、主檔管理 Feature 與保留版本 shadow 的整理，以及隨之改寫的規則文件。
- 範圍外：費用項目與費用清單、訂單來源設定、新公式、schema 新版本、貨到付款旗標的移除、訂單來源編輯表單。

## Risks / Trade-offs

- [搬移與改介面混在同一份 diff，審查分不出哪些是原樣搬過去的] → 拆成兩個 task，搬移以 `git diff --color-moved` 確認函式本體一致 (跨型別呼叫的型別名除外)。
- [拆分管理 Feature 時漏搬測試案例] → 搬移前後比對案例名稱清單，清點範圍包含 `Features/Lookups/` 以外以 `.lookupManagement` 或 `LookupManagementFeature.State` 建立狀態的測試。
- [凍結 shadow 時漏抄索引或屬性選項] → 字面值在凍結前從 HEAD 印出，形狀守門比對索引與屬性選項。
- [本 change 合併後、後三段完成前出版] → 本 change 不改行為與 schema 形狀，可以單獨發版；「02 至 04 同一次發版」的限制只約束後三段。
- [訂單、主檔、schema 三塊整理放在同一個 change] → 使用者選四段拆法而非六段 (六段會把三塊各自拆開)；三塊檔案互斥，可以平行，各自以既有測試驗證。
- [2.3、2.4 與 4.2 含兩台模擬器的 UI 測試，估計各超過 1 小時 (未實測，以派工到勾選的時間確認)] → 不再細拆：超出的時間來自驗證，不是實作量；拆分決策只依實測的任務數 11 項。
