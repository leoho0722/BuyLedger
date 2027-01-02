## Summary

3.0.0 (433) 起，App 與 repo 只剩共用資料庫：移除所有 SwiftData 相關的程式、畫面、測試、規格與文件，把帳本資料庫升到第 2 版以移除遷移用的兩張表，並在確認帳本可用之後刪除手機上留下的舊檔案。

## Motivation

- **已經沒有需要它的裝置**：SwiftData 在 3.0.0 只剩「從 2.x 匯入」一個用途。使用者確認現行沒有 2.x 版本，唯一有真實資料的手機已經改用共用資料庫。
- **維護成本很高**：`Core/Persistence` 與 `Core/Migration` 共約 13,700 行 (量測值)，對應的單元測試約 24,700 行 (量測值)，另有 `:migration` 模組、資料遷移頁、五份規格與一個專用 skill。每次改啟動流程或資料層都要繞過它。
- **現在做最省**：3.0.0 還沒有上架。上架前移除，App Store 的第一個版本就不帶遷移程式，之後不必再為外部使用者保留匯入路徑。

## Proposed Solution

- **啟動**：iOS 的啟動準備改成「開啟或升級帳本 → 完整性檢查 → 清理照片 → 顯示主內容」，舊檔案在之後的啟動於背景刪除。開啟帳本的入口改由共用模組提供，兩個平台共用。帳本打不開時保留現有的處理方式：說明原因、再試一次、確認後移開並保留。
- **升級失敗與毀損分開**：升級之前先檢查毀損；帳本升級失敗時只提供再試一次，兩個平台都不提供移開。
- **帳本資料庫第 2 版**：移除 `MigrationMeta` 與 `MigrationIssue` 兩張表，其他資料表與照片不變。兩個平台使用同一份升級。
- **畫面**：移除「更多 > 設定 > 資料遷移」頁與它的入口、遷移用的阻擋畫面、中英文文字。Android 原本就沒有這個入口。
- **連續三次中斷的保護**：iOS 現有的保護保留，Android 也加上：連續三次在開啟帳本途中被中斷時，不再自動開啟，由使用者選擇再試一次或移開帳本。
- **帳本遺失**：曾經使用過的帳本不見時，兩個平台都說明找不到帳本，由使用者確認後才從空白帳本開始；Android 原本會直接建立空的帳本。
- **舊檔案**：帳本通過檢查、有訂單、照片檔都在，而且之前已經有一次啟動符合時，依固定清單刪除 SwiftData 資料庫、冷備份、切換期間移開的帳本與狀態檔。有問題時一個檔案都不刪。
- **程式與工具**：刪除 `Core/Persistence`、`Core/Migration`、`:migration` 模組、資料集 checksum、`legacy-store-audit.sh` 與 `swiftdata-schema-migration` skill，規則與文件同步改寫。

### 資料安全條件

- 安裝 433 之前，iPhone 要有當天的 Finder 備份，而且確認備份裡的共用資料庫打得開、有訂單、照片都在；並在 432 的資料遷移頁確認沒有移開的帳本，有的話先停下來由使用者決定。
- 升級在一次交易內完成，失敗時檔案維持第 1 版的內容。
- 刪除只在上述條件成立之後進行，清單以外的檔案不刪。

### 回退方式

- 帳本升到第 2 版之後**不能裝回 432 或更早的 build**，那些 build 會回報資料庫的版本太新。問題以新的 build 修正。
- 最後的退路是把安裝前的 Finder 備份還原到手機；備份之後記錄的內容不會在裡面。

## Impact

- Affected specs:
  - 整份移除：`legacy-store-import`、`migration-diagnostics`、`schema-migration-plan`、`ledger-dataset-checksum`、`primary-store-switch`
  - 修改：`persistence-failure-recovery`、`persistence-error-contract`、`shared-ledger-database`、`shared-presentation-store`、`kmp-shared-module`、`kmp-migration-governance`、`android-app`、`android-backup-and-transfer`、`app-layer-boundaries`、`app-lock`、`honest-state-feedback`、`order-payment-receipt-status`、`order-photo-attachments`、`order-write-integrity`、`swift-export-interop`、`telemetry-transparency`、`ui-test-launch-harness`
- Affected code:
  - New:
    - apps/ios/BuyLedger/Core/Launch/
    - apps/ios/BuyLedgerTests/Core/Launch/
    - shared/data/src/commonMain/sqldelight/migrations/1.sqm
    - shared/data/src/commonMain/sqldelight/databases/2.db
    - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/LedgerMaintenance.sq
  - Modified:
    - apps/ios/BuyLedger/App/
    - apps/ios/BuyLedger/Features/App/
    - apps/ios/BuyLedger/Features/Settings/Presentation/Root/
    - apps/ios/BuyLedger/Features/More/Presentation/
    - apps/ios/BuyLedger/Core/Currency/
    - apps/ios/BuyLedger/Core/Telemetry/TelemetryService.swift
    - apps/ios/BuyLedger/Core/SharedBridge/
    - apps/ios/BuyLedger/Shared/SharedStore/AppDestination.swift
    - apps/ios/BuyLedger/Resources/Localizable.xcstrings
    - apps/ios/BuyLedgerAccessibilityIDs/
    - apps/ios/BuyLedgerTests/
    - apps/ios/BuyLedgerUITests/
    - apps/ios/BuyLedger.xcodeproj/project.xcproj
    - apps/ios/CLAUDE.md
    - apps/ios/README.md
    - apps/android/app/src/main/kotlin/com/leoho/buyledger/launch/
    - apps/android/app/src/main/kotlin/com/leoho/buyledger/ui/launch/
    - apps/android/app/src/main/kotlin/com/leoho/buyledger/backup/
    - apps/android/app/src/main/kotlin/com/leoho/buyledger/ui/app/
    - apps/android/app/src/main/kotlin/com/leoho/buyledger/ui/settings/SettingsScreen.kt
    - apps/android/app/src/main/kotlin/com/leoho/buyledger/ui/navigation/AppCoordinator.kt
    - apps/android/app/src/test/
    - apps/android/app/src/androidTest/
    - apps/android/app/src/screenshotTest/
    - apps/android/README.md
    - shared/fixtures/platform/navigation-cases.json
    - apps/android/CLAUDE.md
    - shared/data/
    - shared/capabilities/
    - shared/presentation/
    - shared/bridge/
    - shared/debug-support/
    - shared/build-logic/
    - shared/settings.gradle.kts
    - shared/CLAUDE.md
    - shared/README.md
    - .claude/rules/
    - .github/workflows/ci.yml
    - openspec/config.yaml
    - CLAUDE.md
    - README.md
  - Removed:
    - apps/ios/BuyLedger/Core/Persistence/ (`PersistenceError` 與 `CurrencyMetadataPersistenceError` 先搬到 `Core/Currency/`)
    - apps/ios/BuyLedger/Core/Migration/
    - apps/ios/BuyLedger/App/Migration/
    - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/
    - apps/ios/BuyLedger/Features/App/Data/PersistenceRecoveryService.swift
    - apps/ios/BuyLedger/Core/Currency/SwiftDataCurrencyCache.swift
    - apps/ios/BuyLedger/Core/Extensions/ModelContext+Extensions.swift
    - apps/ios/BuyLedger/Core/SharedBridge/SharedRecordDecoder.swift
    - apps/ios/BuyLedger/Features/App/Presentation/PersistenceFailure/
    - apps/ios/BuyLedger/App/Testing/Seed/
    - apps/android/app/src/main/kotlin/com/leoho/buyledger/ui/launch/RelaunchRequiredScreen.kt
    - apps/ios/BuyLedger/Shared/SharedStore/LegacyDataState.swift
    - apps/ios/scripts/legacy-store-audit.sh
    - shared/migration/
    - shared/fixtures/dataset/
    - shared/capabilities/src/commonMain/kotlin/com/leoho/buyledger/shared/capabilities/LegacyDataState.kt
    - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/MigrationState.sq
    - .claude/rules/ios-data-migration.md
    - .claude/skills/swiftdata-schema-migration/
