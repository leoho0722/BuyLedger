## Summary

讓 App 在啟動後於背景把 SwiftData V19 的全部資料匯入共用資料庫 `BuyLedger-shared.db`：先檢查前提並做一份本機冷備份，掃描異常，以一次讀取的快照在單一交易內寫入，照片以檔案路徑交給共用模組轉成 SHA-256 檔案，最後以 Swift 對匯出快照算的 checksum 與 Kotlin 對匯入結果算的 checksum 相同才標記完成。本 change 同時建立遷移的基礎設施：放在共用資料庫之外的遷移狀態檔 (主要來源標記)、序列化所有遷移操作的遷移引擎、清空或移開共用資料庫的單一入口，以及 UI 測試與單元測試的隔離。設定頁新增「資料遷移」狀態頁，Crashlytics 收到不含個人內容的匯入摘要。App 的畫面與寫入仍只用 SwiftData。

## Motivation

計畫的 Phase 2 要先讓共用資料庫擁有一份與 SwiftData 相同的資料，`07` 才能開始雙寫與定期比對。匯入是整個遷移中唯一一次大量搬動使用者資料的操作，所以要求：

- 失敗不影響 App 使用：匯入在背景進行，SwiftData 仍是唯一來源，失敗只留下紀錄、下次啟動重試。
- 可驗證：兩端用 `ledger-dataset-checksum` 的同一套規則各算一次，相同才算完成。
- 可追查：異常 (重複編號、無法解析的金額、未知列舉值、同名主檔等) 寫進 `MigrationIssue`，在 App 內可看、遠端只收到數量與代碼。
- 可重跑：中途中斷時，下次啟動清掉帳本表重做，不留下半套資料，也不重寫已存在的照片檔。

架構審查 (2026-12-22) 另指出，遷移後段的回退與再升級需要一個不跟著共用資料庫一起消失的主要來源標記，以及一個不會刪掉尚未落地之資料庫的清空入口 (C1 至 C3)。2.7.0 上架後程式碼就凍結，而 2.7.0 是唯一以 SwiftData 為主的回退目標，所以這些基礎設施必須在 `06`、`07` 定案，不能等 `08`。

資料安全條件：匯入只讀 SwiftData，不寫入、不移動、不刪除 SwiftData 的任何檔案；第一次匯入前以 SQLite 線上備份 API 在 App 內另存一份冷備份，這份原始冷備份之後不被覆寫，並納入裝置備份；依 `kmp-migration-governance`，含本 change 的第一個 build 發佈前使用者先做一次 Finder 本機備份。回退方式：從 TestFlight 裝回前一版，SwiftData 資料完整；共用資料庫、遷移狀態檔與冷備份留在 Application Support，不影響舊版。

## Proposed Solution

- 新 Gradle 模組 `:migration` (依 `02` 的模組分層表屬第 3 層，只有 iOS target)：匯入工作階段 `LegacyImportSession` 由 Swift 以「推送」方式使用 (開始、分批加入各實體、逐筆以檔案路徑加入照片、結束時傳入 Swift 對匯出快照算的 checksum)，Swift 不需要實作 Kotlin 介面；匯入在 Kotlin 端一個交易內寫入，照片先以 `PhotoStore.adopt` 就位。`LedgerReset` 是清空或移開共用資料庫的唯一入口：平常的重跑就地清空；移開只在根畫面之前執行，一律先寫狀態檔、後搬檔案，中斷後可以接著做完。
- `initKoin()` 改為 `initKoin(configuration:)`，以值型別 `SharedConfiguration` 傳入資料庫與照片目錄；`makeSharedEnvironment` 加入同樣的目錄參數，讓每個測試有自己的共用資料庫。
- Swift 端 (`apps/ios/BuyLedger/Core/Migration/`)：
  - `MigrationStateStore`：兩個檔案的單一擁有者，以 `Synchronization.Mutex` 同步保護、只提供欄位級更新。`BuyLedger-migration-state.json` 保存主要來源 (`primaryStore`)、寫入它的 build、`everSharedPrimary`、進行中的移開與之後各 change 用到的欄位；`BuyLedger-migration-sequence.json` 保存 `07` 起的兩個寫入序號。讀到較新 build 的未知欄位時原樣保留。狀態檔不在時以共用資料庫的切換與落地時間推斷，無法判斷時視為共用資料庫為主要來源。
  - `MigrationEngine`：持有遷移模式，匯入、重新檢查與之後的比對、重建、切換、對齊都以請求的方式交給它依序執行；狀態頁的按鈕只送請求。
  - `LegacyLedgerExporter`：以 `BuyLedgerDatabase.read` 直接讀 record 取得快照 (訂單不含照片一次讀完)，照片逐筆讀出後寫成暫存檔並交出路徑；`05` 測試目標內的序列化與 `01` 的正規化轉換搬到 App 本體。
- 前提檢查：SwiftData 啟動狀態為 healthy、遷移狀態顯示 SwiftData 為主要來源、可用空間至少是來源資料庫檔案 (含內嵌照片) 大小的兩倍、冷備份已寫入並驗證、共用資料庫沒有完成標記。
- 冷備份：以 SQLite 線上備份 API 把 `BuyLedger.store` 複製到 `Application Support/MigrationBackups/`，先寫暫名、以 `PRAGMA integrity_check` 確認後改名。遷移期間不排除在裝置備份之外；第一次匯入前的原始冷備份另外保留、不被覆寫，之後的冷備份只保留最新兩份。README 寫明還原方式，並在模擬器演練一次。
- 異常處置：重複訂單編號、重複開團編號、未知列舉值、無法轉換的金額、同名開團、名稱完全相同的主檔，以及任何寫入時的約束違反，一律中止匯入並記錄；主檔名稱只差大小寫、引用不存在主檔的訂單、混用 Unicode 正規形式的名稱照樣匯入並記錄。實際資料出現中止類異常時由使用者決定處置。
- 完成判定：Kotlin 以驗證模式 (重算照片檔雜湊) 對匯入後的共用資料庫算 checksum，與 Swift 對匯出快照算的 checksum 比較；相同才寫入完成標記 (來源 checksum、時間、App 版本、各實體筆數)；不同則清空帳本表、記錄兩邊的分項 checksum，連續失敗三次停止自動重試並在狀態頁顯示。
- 設定頁「資料遷移」狀態頁：狀態、各實體筆數、完成時間、異常數量與清單 (只顯示代碼、實體與編號，不顯示姓名、備註或金額)、「重新檢查」按鈕。頁面只讀引擎的狀態並送請求，屬過渡程式碼。
- UI 測試：harness 把共用資料庫、照片、遷移狀態檔與冷備份放在每次啟動的暫存目錄；預設不匯入，以啟動參數指定時在根畫面前同步完成匯入。
- Crashlytics：匯入結束時記錄一次 non-fatal 摘要 (結果、耗時、各實體筆數、異常代碼與數量)，不含任何使用者輸入的內容。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **Swift 實作 Kotlin 的 `LegacyLedgerSource` 介面讓 Kotlin 拉資料**：計畫原本的寫法，`03` 已證實可行，但仍採 Swift 推送：匯入的順序、進度與中途停止都由 Swift 的 `MigrationEngine` 決定，介面只有 Swift 呼叫 Kotlin 的函式，失敗與取消都少一個方向要處理。
- **照片以位元組推送**：Kotlin 的 primitive array 在 Swift 無法建構，`List<Byte>` 會逐元素複製並裝箱 (架構審查 C4)；改以暫存檔路徑交給 Kotlin。
- **匯入時擋住 App 使用 (顯示「資料準備中」)**：保證快照一致，但這是 SwiftData 仍是唯一來源的階段，沒有必要讓使用者等；改以一次讀取的快照為準，快照之後的寫入由 `07` 在匯入提交後依序套用。
- **匯入結束時重讀 SwiftData 比 checksum**：匯入期間的任何寫入都會讓整次匯入作廢，使用者開 App 多半就是為了記帳，容易連續失敗三次 (架構審查 I2)。
- **主要來源標記只放在 `MigrationMeta`**：資料庫打不開、被隔離或被重建時標記一起不見，App 分不出「從未匯入」與「已切換但資料庫出事」(架構審查 C3)。
- **以檔案複製做冷備份**：SwiftData 使用 WAL，複製三個檔案的瞬間可能不一致；SQLite 線上備份 API 讀到的是一致的快照。
- **冷備份排除在裝置備份之外**：原本的做法，但 TestFlight 安裝無法用 Xcode 下載 container、App 又沒有還原功能，冷備份等於取不回來 (架構審查 I10)；使用者決定遷移期間納入裝置備份。

## Impact

- Affected specs: `legacy-store-import` (新)、`migration-diagnostics` (新)、`shared-ledger-database` (只把 `05` 的兩句話寫清楚，行為不變)、`telemetry-transparency`、`ui-test-launch-harness`
- Affected code:
  - Modified: `shared/settings.gradle.kts`、`shared/data/` (Swift 看得到的帳本值型別、複製遷移狀態的操作)、`shared/build-logic/` (`@LedgerLifecycleApi` 使用者的檢查)、`shared/bridge/` (`initKoin(configuration:)`、`makeSharedEnvironment` 的目錄參數、匯出 `:migration` 的入口)、`shared/bridge/api/BuyLedgerShared.swift-api.txt`、`apps/ios/BuyLedger/App/BuyLedgerApp.swift`、`apps/ios/BuyLedger/App/` (引擎與匯入的接線)、`apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift`、`apps/ios/BuyLedger/Features/App/Presentation/` (啟動後送出匯入請求)、`apps/ios/BuyLedger/Features/Settings/Presentation/Root/` (狀態頁入口)、`apps/ios/BuyLedger/Core/Telemetry/TelemetryService.swift`、`apps/ios/BuyLedger/Resources/Localizable.xcstrings`、`apps/ios/BuyLedgerTests/Parity/` (正規化轉換與序列化改用 App 本體的實作)、`shared/README.md`、`shared/CLAUDE.md`、`apps/ios/README.md`、`apps/ios/CLAUDE.md`
  - New: `shared/migration/`、`apps/ios/BuyLedger/Core/Migration/` (遷移狀態檔、引擎、匯出器、冷備份、checksum、匯入)、`apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/`、對應的單元測試、snapshot 測試與 `DataMigrationStatusUITests`
  - Removed: 無
