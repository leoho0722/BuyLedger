## Summary

清理 `prune-untestable-migration-scenarios` 的 Non-Goals 留下的三項規格殘留：
- 移除 `order-photo-attachments` 的「Order photo bytes live outside the order row」，其中有落實的部分 (費用項目改名時改寫訂單的讀取以共用清單排除照片) 併入「Order collection reads exclude photo bytes」；
- 移除 `schema-migration-plan` 的「CloudKit sync invalidates per-device removal safety」；
- 移除同一規格的情境「A later release can still open the preserved store」。

既有測試只補 `spectra-scenario` 標註 (註解)，不改測試邏輯，也不改 production code。

## Motivation

`prune-untestable-migration-scenarios` 把這三項列為 Non-Goals「需要逐條判斷，另開 change」。使用者 2026-12-18 要求接著處理，並逐項選定作法：照片需求併入既有需求並收窄到已落實的讀取路徑、CloudKit 需求移除、保留 store 的情境移除。

- **「Order photo bytes live outside the order row」**：主句要求照片以外部儲存放在訂單列之外，但 `schema-v17-storage-cleanup` 的「D3 propertiesToFetch 為唯一保險 (外部儲存實測不成立)」實測 `@Attribute(.externalStorage)` 對 `[Data]` 陣列不生效，`OrderRecord.photos` 一直存在訂單列內，主句描述的狀態不存在。
  - 退路條款要求「讀取路徑明確排除照片欄位」，App 執行期實際只在兩條讀取落實：讀全部訂單 (`OrderService.fetchOrders`) 與費用項目改名時改寫訂單 (`FeeItemRecords` 的改名流程)。執行期以外，遷移時回填費用的讀取 (`FeeBackfillRecords.fillMissing(in:)`) 也自行列出 V18 欄位、不讀照片，它屬於遷移、不在本需求範圍。兩者共用 `OrderRecord.propertiesToFetchExcludingPhotos`，由 `OrderServicePropertiesToFetchTests` 守門。
  - 其他讀訂單、但不需要照片的路徑都讀整列，沒有排除照片：主檔改名 (`NameLookupRecords` 的 `renameOrderSourceReferences`、`renameCategory`、`renameReconciliationStatus`)、付款方式編輯 (`PaymentMethodRecords.applyPaymentMethodEdit`)、開團改名與刪除 (`CampaignService`)、批次儲存 (`OrderService.saveOrders`)。規則檔「照片位元組不隨訂單列常駐」只要求高頻的整表或多筆讀取不碰照片，並寫明共用清單給上述兩條讀取用。
  - 讀全部訂單已由同一規格的「Order collection reads exclude photo bytes」涵蓋：照片為空陣列 (`OrderServiceReadsTests.fetchOrders_讀取清單_不載入照片位元組`)，照片依訂單編號另外讀回且位元組與順序不變 (`OrderServiceReadsTests.fetchOrderPhotos_多張照片_保留儲存順序`)。費用項目改名的讀取沒有對應的規格。
  - 因此本 change 把退路條款收窄成已落實的兩條讀取，屬於需求範圍縮小。審查者指出這點後，使用者 2026-12-18 知情選定收窄；要讓其他讀取也排除照片需改 production code，不在本 change。
- **「CloudKit sync invalidates per-device removal safety」**：要求啟用 CloudKit 同步前重新評估移除舊版本的安全性。這是開發者的作業規則，不是 App 的可觀察行為；CloudKit 目前沒有啟用 (`apps/ios/README.md` 寫明同步介面只預留)，沒有測試能驗證。同一條規則已寫在 `.claude/rules/ios-data-layer.md`「移除舊版本會抬高 floor」(「已在 target 就安全」是單一裝置的結論，建立在 CloudKit `.disabled` 上；啟用同步前要重新評估)。
- **情境「A later release can still open the preserved store」**：描述日後的版本補回遷移路徑時，被保留的 store 能正常遷移，是假設性的未來版本。
  - App 端可觀察的部分 (開不起來的 store 檔案原封不動、不重置) 已由同一需求的「Persistence fallback preserves an unmigratable store」與 `PersistenceRecoveryTests.makeBootstrapForTesting_資料庫無法遷移_原地保留資料庫` 驗證。
  - 經 App 啟動流程測「之後能開」，需要讓 `PersistenceContainer` 的啟動流程能注入遷移計畫 (目前寫死 `BuyLedgerMigrationPlan`)，會動到 production code。只在 SwiftData 層用測試專用計畫可以不改 production code 測，但那驗的是 SwiftData 換計畫重開同一個檔案的行為，見 Alternatives。
  - 需求本文「A store that cannot be migrated SHALL be preserved in place rather than reset」保留不變。

這三項留在規格裡，每個修改到這些需求的 change 在 verify 時都會回報同樣的覆蓋缺口，照片需求還會讓讀者以為照片存在訂單列外。

## Proposed Solution

- **`order-photo-attachments` delta**：
  - REMOVED「Order photo bytes live outside the order row」。
  - MODIFIED「Order collection reads exclude photo bytes」：原文三句逐字保留，加一句「費用項目改名時改寫訂單的讀取，同樣宣告與讀全部訂單相同的欄位清單來排除照片」，並加一條對應情境 (讀全部訂單、篩出用到該費用項目的訂單改寫)。原有三條情境逐字保留。
- **`schema-migration-plan` delta**：
  - REMOVED「CloudKit sync invalidates per-device removal safety」。
  - MODIFIED「Removing pre-floor schema versions is a one-way operation」：只刪情境「A later release can still open the preserved store」，需求本文與另外兩條情境逐字保留。
- **測試標註**：MODIFIED 需求帶進 delta 的情境都要有測試標註，archive 前的覆蓋檢查才不會列為缺口。在下列既有測試上方各加 `spectra-scenario` 註解行，不改測試內容：
  - `OrderServiceReadsTests` 的三個測試對應「Order collection reads exclude photo bytes」原有的三條情境。
  - `OrderServicePropertiesToFetchTests` 的守門測試對應新增的情境：它斷言共用清單等於目標 schema 的 `OrderRecord` 全部屬性扣掉 `photos`，並比對原始碼確認 `FeeItemRecords.swift` 以這份清單宣告讀取欄位。已知限制：它只確認該檔內出現這行宣告，該檔目前只有一處讀取訂單，日後若新增第二處讀取，守門測試分辨不出宣告屬於哪一處。
  - `PersistenceRecoveryTests.makeBootstrapForTesting_資料庫無法遷移_原地保留資料庫` 對應「Removing pre-floor…」保留的兩條情境。測試以只含一個 `LegacyRecord`、版本號標為 14 (低於 floor V16) 的替身 schema 建立 store，呼叫 `PersistenceContainer.makeBootstrapForTesting(storeURL:)`，斷言狀態不是 `.healthy`、store 檔案逐位元組不變、沒有產生 `Recovered-` 備份。
    - 「ModelContainer 初始化拋錯」是間接驗證：`PersistenceContainer.makeBootstrap` 只在建立磁碟容器拋錯時回報 `.degraded`，測試沒有檢查錯誤原因是否為沒有遷移路徑。

## Non-Goals

- 不改 production code，不新增或修改測試邏輯，只加標註註解。
- 不讓主檔改名、付款方式編輯、開團、批次儲存等其他讀訂單的路徑排除照片：需改 production code，要做另開 change。
- 不改 `.claude/rules/ios-data-layer.md`、`apps/ios/README.md` 或 SKILL：CloudKit 的重新評估規則與照片排除規則都已在規則檔。
- 不處理其他沒有測試標註的情境。全部主規格 1135 條情境中有 997 條沒有標註 (2026-12-18 以腳本比對 `spectra-scenario` 註解實測)，多數是加標註的慣例出現前就有測試，不代表測不到；要整理需另案逐條判斷。
- 「Persistence fallback preserves an unmigratable store」的 THEN 有兩處本 change 標註的測試沒有直接驗到，不在本 change 補：
  - 「falls back to an in-memory container」：測試沒有斷言降級時的容器只存在記憶體，只能由 `PersistenceContainer.makeBootstrap` 的程式碼推論；補斷言屬於修改測試邏輯。
  - 「the app surfaces to the user」：畫面呈現屬於 `persistence-failure-recovery` 規格與 `PersistenceFailureFeature` 的測試，不在這裡重複。

## Alternatives Considered

- **照片需求改名並改寫成獨立需求**：使用者原先選定此作法，主對話之後查到「Order collection reads exclude photo bytes」已涵蓋大部分內容，使用者 2026-12-18 改選併入既有需求，避免兩條需求重複。
- **新句寫成通用規則 (每一個不需要照片的訂單讀取都排除照片)**：否決，主檔改名、付款方式編輯、開團、批次儲存的讀取都讀整列，套用後主規格會多出現行程式碼違反的 SHALL；要成立需改 production code。(主對話與審查者各自查到，使用者 2026-12-18 選定收窄)
- **照片需求整條移除、不補改寫訂單路徑**：否決，費用項目改名時的讀取路徑會沒有規格依據，只剩規則檔與守門測試。(使用者 2026-12-18 選定併入)
- **保留 CloudKit 需求**：否決，verify 會一直回報它沒有測試，規則已在規則檔。(使用者 2026-12-18 選定移除)
- **經 App 啟動流程為「A later release…」補測試**：讓 `PersistenceContainer` 的啟動流程可注入遷移計畫，先以較高 floor 開啟失敗並保留，再以完整計畫開啟成功。否決，要動 production code，而 App 不重置 store 已有測試。(使用者 2026-12-18 選定移除情境)
- **在 SwiftData 層用測試專用計畫為「A later release…」補測試**：仿 `SchemaMigrationTests` 的 `MigrationPlanThroughV17`，先以去掉 V16 的計畫開啟 V16 store，預期拋錯且檔案不變，再以完整計畫開啟，預期遷移成功；不改 production code。否決，這只驗證 SwiftData 換計畫重開同一個檔案的行為，App 不重置 store 已由 `PersistenceRecoveryTests` 驗證。(主對話最初以「要測就必須改 production code」為依據請使用者選擇，審查者指出依據過強；使用者 2026-12-18 得知修正後仍選定移除情境)

## Impact

- Affected specs: order-photo-attachments, schema-migration-plan
- Affected code:
  - Modified: apps/ios/BuyLedgerTests/Features/Orders/OrderServiceReadsTests.swift, apps/ios/BuyLedgerTests/Guards/OrderServicePropertiesToFetchTests.swift, apps/ios/BuyLedgerTests/Core/Persistence/PersistenceRecoveryTests.swift (都只加註解)
  - New: none
  - Removed: none
