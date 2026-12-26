## Summary

Phase 3：2.8.0 起共用資料庫成為 App 讀寫的主要來源，SwiftData 改為反向寫回的次要目標 (含照片有變動時)。切換由 build 常數與 `06` 的遷移狀態共同決定、不給 UI 開關；切換程序在根畫面前完成，兩邊一致才切換。回退時 2.7.0 以 `07` 的落地程序把 SwiftData 對齊共用資料庫，再升級時本 build 重跑切換程序，兩個方向都不遺失資料。UI 測試、照片讀取、持久層失敗與 schema 凍結的規格隨之調整。

## Motivation

影子期證明了 Kotlin repository 的寫入語意與 SwiftData 相同，下一步是讓使用者看到的資料來自共用資料庫，這是 Phase 4 共用表現層與 Phase 5 Android 的前提。

切換是整個遷移風險最高的一步：從這個 build 起，使用者的新資料先寫進共用資料庫。架構審查 (2026-12-22) 指出原設計的回退路徑有三個缺口：SwiftData 落後時 2.7.0 會清掉共用資料庫 (C1)、回退後再升級會跳過比對並刪掉回退期間的寫入 (C2)、切換後仍可能清空主要來源 (C3)。`06`、`07` 已建立遷移狀態檔、單一清空入口、引擎與落地程序；本 change 讓切換、寫回與對齊都建立在這些機制上：

- 只有遷移狀態記錄共用資料庫為主要來源、而且它有匯入完成標記時才跳過切換程序，否則重跑或停在失敗畫面。
- 寫回以持久化序號偵測遺失，啟動時就對齊，不等隔天；回退完整性由 2.7.0 的落地程序保證，寫回只是縮小差異。
- 切換後任何不符都只以共用資料庫對齊 SwiftData，不清空、不重建共用資料庫。
- 寫回停止前，共用資料庫的 schema 與兩邊持久化值的形狀都不變，保證 2.7.0 能讀。

資料安全條件：切換前兩邊一致 (checksum、逐筆雜湊、控制總額與讀取結果)；切換後每次寫入反向寫回 SwiftData，寫回遺失在啟動時對齊，每天比對，不符時以共用資料庫對齊 SwiftData (對齊前先做冷備份，原始冷備份不被覆寫)；依 `kmp-migration-governance`，2.8.0 發佈前使用者先做一次 Finder 本機備份。進場條件：依 `kmp-migration-governance`「A change is developed ahead of its gate」，先自 `kmp/phase-2-shadow` 切出 `kmp/phase-3-primary-switch` 實作、測試與審查；合併、上傳與裝到有正式資料的裝置之前，才核對影子期走完一輪完整代購 (開團、接單、對帳)，並涵蓋新增與更換照片、修改訂單、改狀態、合併與刪除訂單，最後一個操作之後的比對兩邊相同、每次比對都零不符或每個不符都有記錄的原因與修正、`07` 已合併並 archive，以及回退目標 2.7.0 在觀察期內不會過期。回退方式：從 TestFlight 裝回 2.7.0，它的落地程序以共用資料庫對齊 SwiftData 後繼續使用。切換後 2.7.0 是唯一的回退目標：2.6.0 以下不認得遷移狀態，裝回後的寫入會在之後的對齊被刪除，所以上傳 2.8.0 時把它們設為過期。

## Proposed Solution

- 主要來源：`PrimaryLedgerStore` build 常數 (2.8.0 為 `.shared`) 加上遷移狀態檔。常數為 `.shared` 時，狀態記錄 `shared` 才直接以共用資料庫為主，否則在根畫面前執行切換程序；常數切回 `.swiftData` 的 build 執行 `07` 的落地程序。
- 切換程序：在 `07` 的準備中畫面執行。匯入未完成先匯入；清空佇列後比對兩邊；相同則依序複製幣別快取、寫狀態檔、寫 `MigrationMeta.primarySwitchedAt`；不同則經 `LedgerReset` 就地清空重建後再比一次，仍不同就維持 SwiftData 為主並記錄 `primarySwitchAborted`。中止後每次冷啟動重試一次，來源 checksum 沒變時不重建。
- 反向寫回：三個 Service 的 `mirrored` 方向由 `LedgerWriteCoordinator` 保存，在一般介面出現之前依狀態檔設定一次，執行期間不變 (共用資料庫為主要來源時共用資料庫在前)；序號沿用 `07`，啟動時不等就立刻對齊。帶照片的寫入由 Swift 把照片寫成暫存檔交給共用資料庫，寫回 SwiftData 時用 Swift 手上同一份位元組。
- 切換後的不符：以 `07` 的 `ReverseAlignment` 對齊 SwiftData (分批、照片依雜湊)，對齊前寫冷備份並從 SwiftData 補回缺少的照片檔；刪除的記錄留下編號；不清空、不重建共用資料庫。
- 失敗處置：共用資料庫不在、打不開或沒有匯入完成標記時，以 `07` 的阻擋畫面 (`LaunchBlock`) 擋住一般介面，使用者確認後先寫狀態檔、再移開並從 SwiftData 重建；切換後 SwiftData 打不開時不擋介面，停用寫回、狀態頁標示回退不可用 (`persistence-failure-recovery` 的修改)。
- 持久層的建立：`PersistenceContainer.bootstrap` 改由 App 進入點建立並注入，根畫面在第一次繪製前取得兩個來源的狀態。
- 幣別快取：改寫狀態檔之前把 SwiftData 的幣別快取複製到共用資料庫，之後由 Swift 經 `05` 的資料原語維護。
- 回退演練：出 2.8.0 之前，以 2.7.0 的 tag 建出的 App 與候選 build 在模擬器互相覆蓋安裝，確認落地與再切換後資料相同；安裝後從 Finder 備份確認共用資料庫與狀態檔都在備份內。
- 規格用語：`persistence-error-contract` 的幣別快取與 `campaign-calendar-reminder` 的提醒連結改成以主要來源描述，不再只寫 SwiftData。
- UI 測試在 `06` 的遷移目錄完成匯入與切換後再顯示根畫面；`order-photo-attachments` 的整批讀取需求改寫成與儲存方式無關；`schema-migration-plan` 的凍結改成「寫回停止之後」才能新增資料形狀。
- Phase 3 收尾：版號 2.8.0，依固定順序合併、上傳、標 tag、使用者實機確認後才 archive；README 寫明 2.7.0 的到期日與續期方式。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **給使用者一個「改用新資料庫」的開關**：計畫已決定以 build 常數切換、不給 UI 開關；開關會讓支援的組合加倍，也讓回退路徑變成使用者要理解的事。
- **只靠 build 常數與一次寫入的切換標記決定主要來源**：原設計。回退到 2.7.0 再升級時標記還在，會跳過比對並讓回退期間的寫入消失 (架構審查 C2)。
- **切換後不再寫回 SwiftData**：最簡單，但裝回 2.7.0 時落地程序要對齊的差異變大；計畫要求停止寫回要等 Phase 6。
- **切換後的不符以 SwiftData 重建共用資料庫 (與影子期相同方向)**：切換後共用資料庫才是使用者最新寫入的地方，以 SwiftData 覆蓋會遺失寫回失敗的那幾筆；改為以共用資料庫對齊 SwiftData。
- **切換後 SwiftData 打不開時沿用現行的 PersistenceFailure 畫面**：主要來源健康卻擋住使用者；若不擋又沿用記憶體容器，寫回會寫進記憶體而讓比對誤判 (架構審查 I12)。改為不擋、停用寫回並標示回退不可用。

## Impact

- Affected specs: `primary-store-switch` (新)、`order-photo-attachments`、`ui-test-launch-harness`、`persistence-failure-recovery`、`migration-diagnostics`、`shadow-dual-write`、`legacy-store-import`、`schema-migration-plan`、`telemetry-transparency`、`persistence-error-contract`、`campaign-calendar-reminder`
- Affected code:
  - Modified: `apps/ios/BuyLedger/Features/Orders/Data/OrderService.swift`、`apps/ios/BuyLedger/Features/Campaigns/Data/CampaignService.swift`、`apps/ios/BuyLedger/Features/Lookups/Data/LookupService.swift`、`apps/ios/BuyLedger/Core/Currency/CurrencyMetadataService.swift`、`apps/ios/BuyLedger/Core/Persistence/Database/PersistenceContainer.swift`、`apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerDatabase.swift`、`apps/ios/BuyLedger/Features/Orders/Data/OrderMirror.swift`、`apps/ios/BuyLedger/Features/Orders/Data/SharedOrderAdapter.swift`、`apps/ios/BuyLedger/Core/SharedBridge/CanonicalDecimal.swift`、`apps/ios/BuyLedger.xctestplan`、`apps/ios/scripts/embed-kotlin-shared.sh`、`.github/workflows/ci.yml`、`apps/ios/BuyLedger/Core/Migration/` (引擎的切換與對齊模式)、`apps/ios/BuyLedger/App/` (進入點、組裝根、`AppLaunchConfigurator.swift`)、`apps/ios/BuyLedger/Features/App/Presentation/Root/`、`apps/ios/BuyLedger/Features/App/Presentation/LaunchBlock/`、`apps/ios/BuyLedger/Features/App/Presentation/PersistenceFailure/`、`apps/ios/BuyLedger/App/Testing/`、`shared/migration/`、`shared/data/src/iosMain/`、`shared/bridge/`、`apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/`、`apps/ios/BuyLedger/Resources/Localizable.xcstrings`、`apps/ios/BuyLedger.xcodeproj/project.xcproj` (版號 2.8.0)、`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`.claude/rules/ios-data-layer.md`、`.claude/rules/ios-data-migration.md`、`.claude/rules/ios-navigation.md`、`.claude/rules/ios-ui-tests.md`、`.claude/rules/ios-unit-tests.md`、`.claude/rules/ios-firebase-privacy.md`、`shared/CLAUDE.md`、`shared/README.md`
  - New: `apps/ios/BuyLedger/App/Migration/PrimaryLedgerStore.swift`、`apps/ios/BuyLedger/App/LaunchPersistence.swift`、`apps/ios/BuyLedger/Core/Migration/Launch/SwitchProcedure.swift`、`apps/ios/BuyLedger/Core/Migration/Alignment/AlignmentProcedure.swift`、`apps/ios/BuyLedger/Core/Currency/SharedCurrencyCache.swift`、`shared/migration/` 的 `SharedPrimaryJournal.kt`、`shared/data/` 的 `CurrencyLedger.kt`、對應的單元測試與 UI 測試
  - Removed: 無
