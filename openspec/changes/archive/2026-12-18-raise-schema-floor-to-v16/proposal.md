## Summary

把 SwiftData 遷移的 floor 從 V15 提到 V16：刪除 `BuyLedgerSchemaV15`、V15 → V16 階段與跨階段暫存主檔名稱的 `nonisolated(unsafe) static var carriedNames`；規格、規則與 skill 改成「搬移中的值留在資料庫」，不再指定以記憶體暫存。

## Motivation

- V15 → V16 的 `.custom` 階段在 `willMigrate` 把 `VerificationStatusRecord` 的名稱讀進 `ReconciliationStatusRenameMigration.carriedNames`，`didMigrate` 再寫成 `ReconciliationStatusRecord`。名稱在兩個 closure 之間只存在記憶體，`didMigrate` 中途崩潰或丟錯時舊表已丟棄，名稱無從找回。ios-dev-kit 5.1.0 判這個可變 `static` 違規、不開例外 (見 `02-fee-items-and-lookups` design「依 ios-dev-kit 5.1.0 對齊 `static` 用法」)。
- 2026-12-17 先規劃「V15 與 V16 之間加過渡版本、在資料庫內搬移」，經 `opus-xhigh-reviewer` 與 `fable-arch-reviewer` 審查後，使用者改選提高 floor：過渡版本要讓版本鏈永久多一版並新增 Records、錯誤型別與測試，保護的只是 v1.6.0 (2026-07-19，V16 首次發布) 之後再也沒開過 App 的裝置；使用者確認所有裝置都已開過 v1.6.0 之後的版本，沒有資料停在 V15。
- `.claude/rules/ios-data-layer.md`「改 `@Model` 類別名」、`swiftdata-schema-migration` skill「改既有欄位型別」與規格「Type-changing migrations preserve values through a custom stage」都指定以記憶體暫存 (dump-and-restore)，照做會再寫出同樣的違規。

## Proposed Solution

- 刪除 `BuyLedgerSchemaV15` (含其凍結型別)、V15 → V16 階段與 `ReconciliationStatusRenameMigration`；`BuyLedgerMigrationPlan.schemas` 從 V16 開始。V16 至 V19 的定義不動，指紋不變，已在這些版本的 store 開啟時行為相同。
- 停在 V15 的 store 不再有遷移路徑，由既有的復原流程處理 (保留檔案、退到記憶體容器、顯示復原畫面)。
- 遷移測試改以 V16 為起點：刪掉 V15 起點的測試與輔助函式，floor 到 target 的落地 store 回歸測試改從 V16 出發，測試專用計畫的前綴與版本位置跟著調整並加上斷言。
- 規格新增「搬移中的值留在資料庫」的通則，以費率遷移 (V17 → V18 → V19) 為現存實例；型別變更的需求拿掉 dump-and-restore；floor 改為 V16 的例表與資料保留範例同步。
- 規則、skill 與 README 改寫成同一套指引：新舊形式先在一個並存版本共存，補入只補缺，舊形式在離開並存版本時移除。

## Impact

- Affected specs: schema-migration-plan
- Affected code:
  - Modified:
    - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/SchemaMigrationTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/SchemaShapeGuardTests.swift
    - apps/ios/BuyLedgerTests/Core/Persistence/PersistenceRecoveryTests.swift
    - apps/ios/BuyLedgerTests/Guards/StoreConstructionSamples.swift
    - .claude/rules/ios-data-layer.md
    - .claude/rules/ios-unit-tests.md
    - .claude/skills/swiftdata-schema-migration/SKILL.md
    - apps/ios/README.md
  - New: none
  - Removed: none
