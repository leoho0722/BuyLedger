把 migration floor 從 V15 提到 V16，移除違反 ios-dev-kit 5.1.0 的 `carriedNames` (使用者 2026-12-17 在計劃審查後選定，並確認沒有裝置停在 V15)。**前置**：自訂費用 04 已隨 PR #23 合併進 main (`568e41f1`，2026-12-17)。工作分支從 main 開 `features/raise-schema-floor-to-v16` (主對話代選)。本 change 不必和自訂費用 02 至 04 同一次發版 (見 design「Migration Plan」)。

**沿革**：本 change 原名 `rename-migration-intermediate-schema`，原計劃在 V15 與 V16 之間加過渡版本。`opus-xhigh-reviewer` 與 `fable-arch-reviewer` 審查後，使用者改選提高 floor 並要求審查意見全部照修，主對話以 `spectra rename` 改名並重寫四份文件。只適用於過渡版本的意見 (錯誤型別、Records、中斷狀態例表等) 隨方案一起不再適用；仍適用的已寫進 design「遷移測試改以 V16 為起點」「搬移中的值留在資料庫，取代 dump-and-restore 指引」與規格 delta。

平行組與分工 (2026-12-17 `hc ls` 只有主對話 t16，沒有 BuyLedger 的實作與審查終端；依使用者 2026-12-15 定下的作法派給子代理，各任務的實作者由主對話代選)：

- **角色**
  - 實作者：`sonnet-xhigh-implementer` (1.1、2.1)、`haiku-max-implementer` (1.2)。
  - 審查者：`opus-xhigh-reviewer` 審正確性並逐檔逐條做 style 閘門，`fable-arch-reviewer` 審架構；兩者都沒有參與本 change 的實作。
- **組 A (程式與測試)**：1.1 改 `apps/ios/BuyLedgerTests/Core/Persistence/SchemaMigrationTests.swift`、`SchemaShapeGuardTests.swift`、`PersistenceRecoveryTests.swift` 與 `apps/ios/BuyLedgerTests/Guards/StoreConstructionSamples.swift`；1.2 改 `apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift`，排在 1.1 之後 (先讓測試在 V15 仍存在時跑出預期的失敗)。
- **組 B (文件)**：2.1 改 `.claude/rules/ios-data-layer.md`、`.claude/rules/ios-unit-tests.md`、`.claude/skills/swiftdata-schema-migration/SKILL.md`、`apps/ios/README.md`，與組 A 沒有重疊的檔案，可同時進行。
- **組 C (收尾)**：3.1 回歸、3.2 審查依序進行，都在組 A、組 B 完成之後。
- **共同規則**：子代理只改檔，唯一允許的檢查是 `swiftc -parse`；建置、測試與勾選由主對話依序執行，同一時間只跑一組測試，測試執行期間不改檔。派工前後比對 `git status --short` 確認改動歸屬。

## 1. 移除 V15 (組 A)

- [x] 1.1 先改測試，讓測試描述「floor 是 V16」的計畫：floor 到 target 的回歸測試符合規格「Data preservation across retained migrations」的 V16 範例，形狀測試符合「Retained schema version shapes are locked by a test」只鎖 V16 至 V19 的例表 (依 design「遷移測試改以 V16 為起點」)。完成時：
  - 刪除 `stages_V15資料庫升至V16_保留對帳狀態與主檔()`、`stages_V15資料庫升至V17_保留對帳狀態照片與主檔()`；
  - `stages_V15帶主檔資料列升至V19_保留訂單來源與付款方式記錄與旗標()` 改成從 V16 出發 (方法名與 `spectra-scenario` 註記改指規格「Data preservation across retained migrations」的範例「an order and its master data survive V16 to V19 migration」)，斷言內容不變；
  - 刪除只剩 V15 用的輔助函式 (`seedV15Store`、`makeV15Order` 等) 與 `MigrationPlanThroughV16`，其餘三個測試專用計畫的前綴各減一，並各加一條斷言 (最後一個版本等於計畫名稱指的版本、階段數等於版本數減一)；
  - `SchemaRoleCase` 刪 V15 案例、位置各減一、`planIDs.count` 改 4；`SchemaModelCase` 刪 V15；`SchemaShapeGuardTests` 刪 `expectedV15` 與其案例，V16 至 V19 字面值不改；
  - 刪除 `Reconciliation-status rename migration preserves values` 的 `spectra-scenario` 註記；`stages_V18回填中斷的store升至V19_補完回填且結果與從V17升級相同()` 加上規格「Carried values stay in the store between migration closures and stages」的情境與範例註記；
  - `PersistenceRecoveryTests` 的版本 14 假 schema 註解改成「低於 floor V16」，`StoreConstructionSamples` 的樣本字串改用 `seedV16Store(`。
  
  驗證：子代理 `swiftc -parse`；主對話在 V15 仍存在時跑 `SchemaMigrationTests`、`SchemaShapeGuardTests`，預期 `planIDs.count == 4` 與前綴斷言失敗 (失敗內容記進本檔尾端)，其餘通過。
- [x] 1.2 [after: 1.1] 刪除 `BuyLedgerSchemaV15` (含全部巢狀凍結型別)、V15 → V16 階段與 `ReconciliationStatusRenameMigration`，完成 design「提高 migration floor 到 V16，刪除 V15 與 carriedNames」與「V16 的凍結型別原樣保留，只改註解」。完成時：
  - `schemas` 為 V16 至 V19，`stages` 為原本的後三個階段，`stages` 的說明改成現況；
  - V16 至 V19 的宣告一字不動，只改提到 V15 的註解。
  
  驗證：主對話跑 `SchemaMigrationTests`、`SchemaShapeGuardTests`、`PersistenceRecoveryTests` 全數通過；`grep -rn "BuyLedgerSchemaV15\|carriedNames\|nonisolated(unsafe)" apps/ios` 沒有結果。

## 2. 規則與文件 (組 B)

- [x] 2.1 改寫遷移指引，讓規則、skill 與 README 符合規格「Carried values stay in the store between migration closures and stages」與修改後的「Type-changing migrations preserve values through a custom stage」，依 design「搬移中的值留在資料庫，取代 dump-and-restore 指引」。完成時：
  - `.claude/rules/ios-data-layer.md`「Schema 與遷移」：「改 `@Model` 類別名」改成並存版本加補缺、確認後刪舊列的寫法並寫明沒有程式內實例；「改既有欄位型別」改成指向「回填衍生資料」與「移除欄位且要讀舊欄位」兩條，並寫明同名改型別沒有實例；補上並存版本的編號規則與兩種並存版本的差別；shadow 條目中「V15、V16 的 `OrderRecord`」改成現況；
  - `.claude/rules/ios-unit-tests.md` 以 `seedV16Store(` 取代 `seedV15Store(` 的說明；
  - `.claude/skills/swiftdata-schema-migration/SKILL.md` 前置確認的三處 V15 敘述 (欄位改名、改型別的 dump-and-restore 與 `nonisolated(unsafe) static`、同步實體的 V15 與 V16 shadow) 改成現況與新指引，升版流程補「並存版本」的作法；
  - `apps/ios/README.md`「Schema 版本化」改成 floor `BuyLedgerSchemaV16`，不再寫 dump-and-restore；
  - 四份文件只寫現行規則與理由，不寫沿革 (依根目錄 `CLAUDE.md`)。
  
  驗證：主對話逐段內容審查 (與 design、規格一致)；`grep -rn "V15\|nonisolated(unsafe)\|dump-and-restore" .claude/rules .claude/skills/swiftdata-schema-migration apps/ios/README.md` 沒有結果。

## 3. 回歸與審查 (組 C)

- [x] 3.1 [after: 1.2, 2.1] 主對話在 iPhone 17 (iOS 27.2) 模擬器跑完整單元測試，0 失敗。若出現已知失敗 (例如 issue #19 的走勢卡)，照實記錄並確認與本 change 無關。依 design「Non-Goals」不跑 UI 測試。驗證：測試摘要 (總數、通過、失敗、略過) 寫進本檔尾端的驗證紀錄。
- [x] 3.2 [after: 3.1] 審查並修正。完成時：
  - `opus-xhigh-reviewer` 審正確性，並附 ios-dev-kit 條文原文逐檔逐條做 style 閘門；
  - `fable-arch-reviewer` 審架構與規則改寫；
  - 主對話同時自行審查並合併取捨；
  - 必修項目修完後，主對話重跑受影響的測試類別 (`SchemaMigrationTests`、`SchemaShapeGuardTests`、`PersistenceRecoveryTests`)。
  
  驗證：審查發現、取捨與決策來源寫進本檔尾端的審查紀錄，受影響類別重跑 0 失敗。

## 驗證紀錄

- **1.1 RED** (2026-12-18，主對話，iPhone 17 iOS 27.2 `03FF6587`，`-only-testing:BuyLedgerTests/SchemaMigrationTests`、`-only-testing:BuyLedgerTests/SchemaShapeGuardTests`，`BuyLedgerSchemaV15` 仍在計畫內)：19 個測試，9 通過、9 失敗、1 略過 (停用的形狀列印測試)。失敗皆為預期：
  - `models_各版本訂單與主檔實體_逐實體對應頂層型別或凍結型別(scenario:)`：`planIDs.count == 4` 不成立 (實際 5)。
  - `schemas_測試專用遷移計畫_最後版本為名稱指的版本且階段數比版本數少一(scenario:)`：最後版本不是計畫名稱指的版本 (前綴仍含 V15)。
  - 使用前綴計畫的 7 個落地 store 測試 (`stages_V16資料庫升至V17_…`、4 個 `stages_V17…升至V18_…`、2 個 `stages_V18回填中斷…升至V19_…`)：計畫少了目標版本，丟 `SwiftDataError.unknownDataStoreSchema` 或 `unknownSchema`。任務原文「其餘通過」漏算這 7 個；它們失敗的原因與前綴斷言相同，刪除 V15 後應一併轉綠。
  - `SchemaShapeGuardTests` (V16 至 V19) 與 floor 回歸測試 `stages_V16帶主檔資料列升至V19_…` 通過。
- **1.2 GREEN** (2026-12-18，主對話，同一台模擬器，`SchemaMigrationTests`、`SchemaShapeGuardTests`、`PersistenceRecoveryTests`)：24 個測試，23 通過、0 失敗、1 略過 (停用的形狀列印測試)。`grep -rn "BuyLedgerSchemaV15\|carriedNames\|nonisolated(unsafe)" apps/ios` 沒有結果。
- **3.1 完整單元測試** (2026-12-18，主對話，iPhone 17 iOS 27.2 `03FF6587`，`-only-testing:BuyLedgerTests`)：2549 個測試，2544 通過、1 失敗、1 略過、3 個預期失敗。唯一失敗是 `SnapshotInsightsTests/insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊()` (Snapshot does not match reference)，即 issue #19 記錄的 iOS 27.2 走勢卡在最大字級下軸標重疊、保留舊基準圖的已知失敗；它是分析頁的畫面測試，與 schema 遷移無關。依 design「Non-Goals」不跑 UI 測試。

## 審查紀錄 (3.2)

審查者：`opus-xhigh-reviewer` (正確性與逐檔 style 閘門)、`fable-arch-reviewer` (架構)，兩者都沒有參與實作；主對話同時自審。審查前後比對檔案雜湊，兩位審查者都沒有改動檔案 (只有主對話自己補記的 tasks.md 不同)。取捨由主對話決定，修正由主對話完成。

- **opus 必修 (style)**：新測試 `schemas_測試專用遷移計畫_…(scenario:)` 的 doc 摘要只複述名稱、理由寫成自由段落 (ios-dev-kit `file-templates.md` 摘要規則、`coding-style.md` 的 `- Note:` 規則)。已改：摘要點出三個受測計畫，理由移到 `- Note:`。
- **opus 建議**：三條斷言共用「版本前綴與階段前綴不一致」，在再次提高 floor 時描述錯誤。已改：各自訊息。
- **opus 觀察／fable 必修**：規則與 design 把 V18 寫成「有發行版停留」的並存版本，與事實相反 (git 紀錄：沒有 tag 含引入 V18 的 commit，`ios-v2.4.0` 的容器仍是 V17；`02-fee-items-and-lookups` design 已規定 V18 不單獨發版)。已改：規則改寫為「並存版本與移除舊形式的版本同一次發版」與「單獨發版沒有實例、動手前要決定的事」兩條；design 同步；skill 改指向規則的發版條件。
- **fable 建議，已採納**：
  - 規格通則加一句：引入搬移的需求要寫明「未完成」的判定與比對鍵；資料庫就地完成的改名 (`originalName`) 不在通則內；費率實例補上判定方式。中文對照版重寫。
  - 同名欄位改型別寫明不能一步完成：先以新名稱並存、移除舊欄位後再以 `originalName` 改回，不以單一 `.custom` 階段加記憶體暫存改型別 (fable 原建議另允許以落地 store 測試確認就地轉換，`/spectra-verify` 指出與規格「型別變更走自訂階段」矛盾，主對話刪除該句)。
  - 欄位改名寫明計畫內已沒有執行階段；V16 至 V18 shadow 與 top-level `OrderRecord` 的 `originalName: "verificationStatus"` 是凍結形狀，不可刪。
  - floor 規則改為「前提由使用者確認，agent 先列出事實，不自行認定也不預設不可行」。
  - skill 的兩條決策縮成指向規則的指標，「需要搬移值時」補上刪舊列步驟與驗收清單 (落地測試、三種中斷狀態、比對鍵)，完成後核對加上「新的測試專用計畫要登記進參數清單」。
  - design 的救援路徑補三件事 (隔離目錄、補插次版號並存版本、以 `expectedV15` 確認指紋)，tag 數改為「含它共 13 個」，並記錄被移除的對帳狀態改名情境。
- **fable 觀察，未採納 (主對話決定)**：版本清單與計畫的交叉檢查、正式計畫 `stages` 的結構斷言、V15 store 開啟失敗的直接證據、次版號的正面命名形式：都不影響本 change 的正確性，留待之後提高 floor 或新增版本時視需要處理。
- **修正後重跑** (2026-12-18，主對話，iPhone 17 iOS 27.2 `03FF6587`)：程式只有 `SchemaMigrationTests.swift` 在審查後有改動，重跑該類別 17 個測試全數通過；`SchemaShapeGuardTests`、`PersistenceRecoveryTests` 與 production 程式在 1.2 GREEN 之後沒有變動，沿用該次結果。

## Verify 與 Review (2026-12-18)

- `/spectra-verify`：沒有 Critical。Warning：修改後的「Type-changing migrations」仍帶 V10 → V11 的 SHALL 與兩個 V10 情境，計畫從 V16 起已寫不出測試 (早於本 change，design Non-Goals 已排除)；未處理，待使用者決定。Suggestion：規則檔允許以 `.lightweight` 就地改型別，與規格矛盾；主對話刪除規則檔該句。
- `/spectra-review`：沒有正確性問題。Suggestion：刪除 V15 起點的測試後，`fetchV16Orders`、`fetchV17Orders`、`fetchReconciliationStatuses` 只剩一個呼叫處且未達 15 行 (kit「函式拆分」)；主對話寫回呼叫處，V16 → V17 的測試改以同一個 context 讀訂單與對帳狀態。
- 修正後重跑 (主對話，iPhone 17 iOS 27.2 `03FF6587`)：`SchemaMigrationTests` 與守門 `TestSuiteIntegrityTests` 共 23 個測試全數通過，涵蓋最終版測試檔。
