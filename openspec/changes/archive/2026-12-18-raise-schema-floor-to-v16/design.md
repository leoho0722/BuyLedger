## Context

- `BuyLedgerMigrationPlan.schemas` 目前是 V15 (floor) 至 V19 (target)。V15 → V16 是 `rename-verification-to-reconciliation` 留下的 `.custom` 階段：訂單欄位以 V16 shadow 的 `@Attribute(originalName: "verificationStatus")` 改名，主檔因 SwiftData 沒有 entity 級 originalName (2026-12-17 以 Apple Documentation Search 確認 `@Model` 沒有參數)，由 `willMigrate` 讀 `BuyLedgerSchemaV15.VerificationStatusRecord` 存進 `ReconciliationStatusRenameMigration.carriedNames`，`didMigrate` 寫成 `ReconciliationStatusRecord`。
- V16 自帶全部凍結型別 (`OrderRecord`、`PaymentMethodRecord`、`OrderSourceRecord`、`SyncMeta`、`SyncQueueItem`)，其餘引用 top-level，沒有引用 V15 的任何型別：刪除 V15 不會改變 V16 至 V19 的定義。
- V15 的引用只在：`BuyLedgerSchema.swift` (V15 enum、計畫、暫存型別)、`SchemaMigrationTests` (V15 起點的三個測試、`seedV15Store`、`makeV15Order`、`MigrationPlanThroughV16`、`SchemaRoleCase` 與 `SchemaModelCase` 的 V15 案例)、`SchemaShapeGuardTests` (`expectedV15` 與其案例)、`PersistenceRecoveryTests` 的註解 (以版本 14 的假 schema 模擬 floor 以下)、`StoreConstructionSamples` 的一個樣本字串，以及 `.claude/rules/ios-data-layer.md`、`.claude/rules/ios-unit-tests.md`、`swiftdata-schema-migration` SKILL、`apps/ios/README.md` 與主規格 `schema-migration-plan` (兩處例表)。
- 2026-12-17 先規劃了「V15 與 V16 之間加過渡版本」，經 `opus-xhigh-reviewer` 與 `fable-arch-reviewer` 審查。審查提出提高 floor 的替代方案，使用者選定提高 floor，並確認所有裝置都已開過 v1.6.0 (2026-07-19，第一個含 V16 的版本，含它共 13 個 tag) 之後的版本、沒有資料停在 V15。

## Goals / Non-Goals

**Goals:**

- 版本鏈只剩 V16 至 V19，專案內不再有 `carriedNames` 與 `nonisolated(unsafe)`。
- V16 至 V19 的指紋與既有 store 的開啟行為不變。
- 規格、規則與 skill 不再指定以記憶體暫存跨階段資料，改成並存版本加「只補缺」的通則，並以費率遷移為現存實例。

**Non-Goals:**

- 不改 V16 至 V19 的任何定義、階段與 `FeeBackfillRecords`。
- 不為「停在 V15 的 store」新增遷移或匯出：交給既有復原流程 (`PersistenceFailureFeature` 保留檔案、退到記憶體容器)。
- 不加掃描可變 `static` 的守門測試：違規來源是規則與 skill 的指定寫法，本 change 已改掉來源，違規由 ios-dev-kit style 閘門把關。
- 不清理主規格中 V10 → V11 的既有殘留需求與情境 (V10 早已不在計畫內)，只在改到的需求內不再往上加內容。
- 不跑 UI 測試：UI 測試的 store 是 in-memory，或由 `BLUITestHarness` 以 target 版本建立 (沿用時也是先前測試建立的 target 版本 store)，走不到被刪除的階段；遷移計畫本身若壞掉，單元測試會先全面失敗 (主對話判斷；要跑時由使用者決定)。
- 不必與自訂費用 02 至 04 綁同一次 TestFlight。

## Decisions

### 提高 migration floor 到 V16，刪除 V15 與 carriedNames

**Supersedes**: schema-v17-storage-cleanup / **不抬 migration floor。** 產品已發版，無法排除仍有裝置停在 V15；抬 floor 會讓那些 store 失去遷移路徑。
**Supersedes**: schema-v17-storage-cleanup / 不抬 migration floor、不移除任何既有版本
**Supersedes**: rename-verification-to-reconciliation / Decision 6：新增 V16 後，順帶把 migration floor 由 V13 收斂到 V15

- 刪除 `BuyLedgerSchemaV15` (含全部凍結型別)、V15 → V16 階段與 `ReconciliationStatusRenameMigration`；`schemas` 為 V16、V17、V18、V19，`stages` 為 V16 → V17 `.lightweight`、V17 → V18 `.custom`、V18 → V19 `.custom`。
- 依據：規格「Removing pre-floor schema versions is a one-way operation」要求「only be performed when no installed store can be at or below the removed versions」，前提由使用者 2026-12-17 確認。08-15 的「不抬 floor」是在 V16 發布不到一個月時做的判斷，這次由使用者明確推翻。
- 不採用：在 V15 與 V16 之間加過渡版本並在資料庫內搬移 (本 change 的前一版計劃)。可行，但版本鏈永久多一版，並新增遷移專用 Records、錯誤型別、一組形狀字面值與測試，保護的只是 v1.6.0 之後沒開過 App 的裝置。
- 決策來源：使用者 2026-12-17 在計劃審查後選定，並確認推翻 08-15 的決定。

### V16 的凍結型別原樣保留，只改註解

- 刪除只動 V15 enum、計畫與暫存型別。V16 至 V19 的 `@Model` 宣告 (含 `@Attribute(originalName: "verificationStatus")`) 不動，符合規格「Schema-version removal preserves the target fingerprint」；`SchemaShapeGuardTests` 的 V16 至 V19 字面值不改，即為證據。
- 註解提到 V15 或「V15 → V16」的地方 (例如計畫 `stages` 的說明) 改成現況；改註解不影響指紋。
- 主對話代定。

### 遷移測試改以 V16 為起點

- 刪除 `stages_V15資料庫升至V16_保留對帳狀態與主檔()` (階段已不存在) 與 `stages_V15資料庫升至V17_保留對帳狀態照片與主檔()` (`stages_V16資料庫升至V17_保留訂單照片與對帳主檔()` 已涵蓋 V16 → V17)。
- `stages_V15帶主檔資料列升至V19_保留訂單來源與付款方式記錄與旗標()` 改成從 V16 出發 (V16 的付款方式影子同樣有三個旗標)，對應規格範例「an order and its master data survive V16 to V19 migration」，也是規格「On-disk migration regression coverage」要求的 floor 到 target 回歸測試。V16 的種子輔助函式依需要擴充以寫入訂單來源與付款方式。
- 刪除只剩 V15 用的輔助函式與 `MigrationPlanThroughV16`；其餘三個測試專用計畫的前綴各減一。
- 每個測試專用計畫加一條斷言：最後一個版本等於計畫名稱指的版本，且階段數等於版本數減一 (依 `opus-xhigh-reviewer` 建議：前綴算錯時，SwiftData 可能為未登記的輕量改動自動推導遷移而讓測試照樣通過)。
- `SchemaRoleCase` 刪 V15 案例、位置各減一、`planIDs.count` 改 4；`SchemaModelCase` 刪 V15；`SchemaShapeGuardTests` 刪 `expectedV15` 與其案例。
- `PersistenceRecoveryTests` 的版本 14 假 schema 仍低於 floor，只改註解；`StoreConstructionSamples` 的樣本字串與 `ios-unit-tests.md` 的對應說明改用仍存在的 `seedV16Store(`。
- 主對話代定。

### 搬移中的值留在資料庫，取代 dump-and-restore 指引

**Supersedes**: add-order-merge / SwiftData V11 custom migration
**Supersedes**: rename-verification-to-reconciliation / Decision 3：VerificationStatusRecord @Model 類別改名需明確遷移對策

- 規格新增通則「Carried values stay in the store between migration closures and stages」：值不離開資料庫、新舊形式先在一個並存版本共存、寫入只補缺、舊形式在離開並存版本的階段移除；以費率遷移 (V18 並存、V19 移除並補救) 為現存實例。型別變更的需求拿掉 dump-and-restore、改指向通則。
- 通則只寫不變式，不規定「逐值確認後刪列」等細節：依兩位審查者的必修意見，原計劃把 entity 改名的機制寫成通則，會讓費率遷移的「已有費用項目就不重跑」被判違規。
- 規則與 skill 的寫法：
  - 「改 `@Model` 類別名」：新增並存版本同時列新舊 entity (加表)，離開時在 `willMigrate` 以遷移專用 Records 補缺、`save()`、確認後刪舊列，同一階段丟棄已清空的舊 entity；刪除 V15 後專案內沒有實例，以落地 store 測試判定階段種類。
  - 「改既有欄位型別」：指向既有的「回填衍生資料」與「移除欄位且要讀舊欄位」兩條 (新名稱的新欄位並存，下一版移除)，費率是實例；同名欄位直接改型別沒有實例，以落地 store 測試判定。不寫成「與 entity 改名同一模式」。
  - 並存版本的編號：在鏈尾新增時取下一個整數 (V18 即是)；只有要補插在已發布的整數版本之間時才用次版號，型別名不用底線 (依 `fable-arch-reviewer` 建議)。
  - 並存版本的發版條件寫進規則：並存版本與移除舊形式的版本同一次發版、沒有 App 停留 (V18 與 V19 即是；沒有發行版以 V18 為 target，最新的 `ios-v2.4.0` 仍是 V17)，補值至少在離開階段做一次，進入階段也回填時，離開階段的「未完成」判定只在並存版本不單獨發版時成立；並存版本要單獨發版的作法沒有實例，寫明動手前要先決定的事 (分辨「還沒搬」與使用者刪改、停留期間以哪一邊為準)。
- 主規格情境「Reconciliation-status rename migration preserves values」隨 V15 → V16 階段一起移除；「Data preservation across retained migrations」條文中欄位與主檔改名時保留值的要求仍適用於之後的改名，目前沒有對應的階段與測試。
- `rename-verification-to-reconciliation` Decision 3 的方案 B (dump 後 restore 進新 entity) 隨 V15 → V16 階段一起刪除，之後的類別改名改依上述規則；`add-order-merge`「SwiftData V11 custom migration」的「型別改變走 dump-and-restore」政策改由通則取代。
- 主對話代定，依據兩份審查意見，使用者 2026-12-17 同意全部照修；實作後審查 (3.2) 的修正由主對話取捨，見 tasks.md 的審查紀錄。

## Implementation Contract

**行為**

- 已在 V16 至 V19 的 store：開啟結果與現在相同，V16 起點的落地 store 測試照舊通過。
- 停在 V15 的 store：沒有遷移路徑，`ModelContainer` 初始化丟錯，由既有復原流程保留檔案並顯示復原畫面 (規格「Removing pre-floor schema versions is a one-way operation」)。

**介面與資料形狀**

- `BuyLedgerMigrationPlan.schemas`：`BuyLedgerSchemaV16`、`BuyLedgerSchemaV17`、`BuyLedgerSchemaV18`、`BuyLedgerSchemaV19`。
- `BuyLedgerMigrationPlan.stages`：V16 → V17 `.lightweight`、V17 → V18 `.custom` (`didMigrate` 回填)、V18 → V19 `.custom` (`willMigrate` 補救)，與現在的後三個階段相同。
- 刪除的型別：`BuyLedgerSchemaV15` (含巢狀型別)、`ReconciliationStatusRenameMigration`。

**驗收**

- `SchemaMigrationTests`：先改測試 (刪 V15 起點的測試、floor 回歸改從 V16、位置與數量改成四個版本、各測試專用計畫加斷言)，在 V15 仍存在時跑出預期的失敗 (`planIDs.count == 4`、前綴斷言)，刪除 V15 後全數通過。
- `SchemaShapeGuardTests` 全數通過，V16 至 V19 的字面值未改。
- `PersistenceRecoveryTests` 全數通過 (floor 以下的 store 保留且退到記憶體容器)。
- iPhone 17 (iOS 27.2) 模擬器完整單元測試 0 失敗 (已知失敗照實記錄)。
- `grep -rn "BuyLedgerSchemaV15\|carriedNames\|nonisolated(unsafe)" apps/ios` 沒有結果。
- 規則、skill、README 不再出現 `nonisolated(unsafe)` 與 dump-and-restore 的指定寫法，floor 寫 V16。

**範圍**

- 範圍內：上述程式、測試、規則、skill、README 與規格 delta。
- 範圍外：見 Non-Goals。

## Risks / Trade-offs

- [仍有裝置停在 V15] → 使用者已確認沒有。若真的發生，檔案會被保留 (規格「A later release can still open the preserved store」)，救援版要處理三件事：
  - 使用者若在復原畫面選擇改用空白資料庫，store 會被搬到隔離目錄 (`BuyLedgerDatabase.quarantine(in:)` 的 `Recovered-<n>`)，救援版在原位置只會找到新的空白 store，要另外搬回與合併。
  - 依「Carried values stay in the store between migration closures and stages」，對帳狀態主檔的改名要在 V15 與 V16 之間補一個次版號的並存版本搬移，不把舊的記憶體暫存階段貼回。
  - 從 git 歷史取回的 V15 定義引用當時的 top-level 型別 (`CategoryRecord`、`CurrencyMetadataRecord`、`CampaignRecord`、`CampaignReminderRecord`)，這些型別之後若改過形狀，要先凍結成 V15 的 shadow，並以刪除前的 `expectedV15` 字面值確認指紋；最後一個含 V15 的 commit 是 `568e41f1`。
- [單向不可逆] → 只影響 V15 store，V16 以上不受影響；救援路徑同上。
- [刪除時誤動 V16 的宣告] → `SchemaShapeGuardTests` 的 V16 字面值與 V16 起點的落地 store 測試會失敗。
- [entity 改名的規則失去程式內實例] → 規則寫明沒有實例、以落地 store 測試判定；費率遷移仍是並存版本模式的實例。

## Migration Plan

- 不需要部署步驟；與一般版本一起發布。發布說明不必提及 (使用者已確認沒有裝置停在 V15)。
- 回復：發布前可直接 revert；發布後若要恢復 V15，依「Risks / Trade-offs」第一項的三件事處理。
