## Context

3.0.0 (431) 起，iOS 的帳本讀寫都在共用資料庫 `BuyLedger-shared.db`，SwiftData 只在「還有舊資料等著匯入」時開啟。為了這個用途，App 保留了讀取、比對、匯入、切換、冷備份、退役標記、遷移狀態檔與資料遷移頁，啟動流程也要先判斷裝置處於哪一種狀況。

使用者確認現行沒有 2.x 版本，3.0.0 也還沒有上架，所以決定在 3.0.0 (433) 完整移除，包含手機上的舊檔案。

限制：

- 有真實帳本的手機只有一台，只能由使用者安裝與確認。
- 帳本資料庫目前是第 1 版，還沒有做過任何升級。這次的第 2 版是第一次。
- 3.0.0 (432) 正在另一個分支修改同一批啟動檔案。本 change 的實作從含有 432 改動的 `features/kmp-3.0.0` 開始。

## Goals / Non-Goals

**Goals:**

- repo 的現行程式、測試、規格、規則與文件不再有 SwiftData，只留下刪除舊檔案需要的檔名清單。
- 使用者的訂單、主檔、開團、提醒與照片在升級前後完全相同。
- 帳本打不開時，使用者仍有可行的下一步，而且不會因為升級失敗而移開完好的帳本。

**Non-Goals:**

- 不提供 2.x 的匯入，也不提示使用者先安裝 432 (使用者決定)。
- 不在 App 內列出、匯出或刪除移開的帳本；之後和匯出功能一起規劃。
- 不改財務公式，也不改訂單、主檔、開團與照片的資料表。
- 不把 iOS 的啟動準備改寫成 Kotlin 共用實作 (理由見「iOS 啟動準備改成小型的 Swift 實作」)。
- 不改 `openspec/changes/archive` 與 git 歷史。

## Decisions

### 在 3.0.0 一併移除 SwiftData，不留匯入路徑

**Supersedes**: 13-finalize-ios-3-0-0 / 不刪除 SwiftData 檔案與 SwiftData schema 程式碼 (留給仍有舊資料的裝置匯入；依 `schema-migration-plan` 在 3.0.0 之後另開 change 移除)。

**Supersedes**: 01-kmp-migration-baseline / SwiftData schema 凍結在 V19

**Supersedes**: 13-finalize-ios-3-0-0 / 啟動判斷的四種情況

**Supersedes**: 13-finalize-ios-3-0-0 / 停止寫回並標記舊 store 退役

**Supersedes**: 13-finalize-ios-3-0-0 / 退役裝置的復原

**Supersedes**: 13-finalize-ios-3-0-0 / 共用資料庫不在時的移開順序

原本保留 SwiftData 的理由是保留成本低，而且能涵蓋從切換前的備份還原。使用者確認已經沒有 2.x 版本，這個理由不再成立 (使用者決定，2027-01-02)。

替代做法：上架之後再移除。沒有採用，因為 App Store 的第一個版本會帶著遷移程式，之後每次移除都要再考慮外部使用者。

### 移除資料遷移頁與遷移用的阻擋畫面

**Supersedes**: 13-finalize-ios-3-0-0 / 資料遷移狀態頁只留匯入、切換與退役

**Supersedes**: 10-migrate-leaf-features / 資料遷移狀態頁維持 Swift

「更多 > 設定 > 資料遷移」頁、它的入口、阻擋畫面通往它的按鈕、`showsMigrationStatusEntry`、`offersMigrationStatus` 與 `LegacyDataState` 一併移除 (使用者決定)。`LaunchReadiness.DataAvailable` 不再帶參數。Android 從不顯示這個入口，只刪除傳遞用的參數。

阻擋畫面的元件留下，只呈現「帳本打不開」這一類原因。

### iOS 啟動準備改成小型的 Swift 實作

`Core/Launch/` 新增啟動準備，實作共用模組的 `AppLaunchPreparer`，流程與 Android 相同：

1. 有還沒做完的移開時，先以紀錄的目標做完。
2. 開啟既有的帳本，需要時升級；只有第一次安裝才建立。
3. 快速完整性檢查，通過後清理照片。
4. 回報可以使用，顯示主內容。
5. 在背景刪除舊檔案。

替代做法：把 `AndroidLaunchPreparer` 搬成 Kotlin 共用實作。沒有採用：檔案系統、時間與紀錄的存取各平台不同，要先抽出介面，會讓這個刪除用的 change 同時重寫 Android 的啟動。兩邊的判斷由同一份規格約束，合併留給之後的 change。

### 有舊檔案而沒有帳本時，不當成第一次安裝

帳本檔案不存在而且沒有照片時，共用模組回報 `Missing`。如果這時 Application Support 還有清單上的舊檔案，代表這台裝置用過 App，帳本是不見了，不是還沒建立。啟動準備會顯示「帳本遺失」的阻擋畫面，不建立空帳本，也不刪除任何檔案。

這也涵蓋兩種少見的情況：432 的移開做到一半就更新到 433，以及從切換前的備份還原。使用者確認移開後才從空白帳本開始；帳本目錄不存在時，移開之前先建立空目錄，讓後續步驟和其他情況相同。

### 升級失敗與檔案毀損分開回報

`UnreadableReason` 新增 `NOT_UPGRADED`：檔案的版本比 App 舊、檔案沒有毀損，而升級沒有完成。升級在一次交易內進行，失敗時檔案維持原本的版本。

兩個平台遇到它時只提供再試一次，不提供移開。`NOT_OPENED` 維持 Android 現在的做法：先列出再試一次，再列出確認後移開。

替代做法：沿用 `NOT_OPENED`。沒有採用：它提供移開，使用者可能因為空間不足或升級程式的錯誤，把完好的帳本移開。

### 帳本資料庫升到第 2 版，移除兩張遷移用的表

**Supersedes**: 05-shared-ledger-database / 遷移狀態表是鍵值表，清空只清帳本

**Supersedes**: 13-finalize-ios-3-0-0 / 不升共用資料庫的 schema (新的 `MigrationMeta` 鍵不需要 `.sqm`)，所以 TestFlight 期間仍可裝回前一個 3.0.0 build。

**Supersedes**: 08-primary-store-switch / Phase 3 期間共用資料庫 schema 不升版

`1.sqm` 只有 `DROP TABLE MigrationMeta` 與 `DROP TABLE MigrationIssue`。`countRecords` 和遷移無關，搬到 `LedgerMaintenance.sq`；`clearLedger` 只剩種子使用，依下面的做法不再需要，一併刪除。

第 1 版的快照 `1.db` 已經隨 build 發出，不修改；新增 `2.db`。

升到第 2 版之後不能裝回 432，那些 build 會回報 `NewerSchema`。使用者已經知道並接受 (2027-01-02)。

替代做法：保留兩張空表，維持可以退回。沒有採用：使用者要求移除所有遷移內容。

### 依固定清單刪除舊檔案

**Supersedes**: 13-finalize-ios-3-0-0 / 冷備份與移開目錄的保留

**Supersedes**: 06-legacy-store-import / 冷備份納入裝置備份並保留原始一份

清單放在一個型別，只比對 Application Support 的第一層：

| 項目 | 名稱 |
| --- | --- |
| SwiftData 資料庫 | `BuyLedger.store`、`BuyLedger.store-wal`、`BuyLedger.store-shm` |
| 更早的 SwiftData 資料庫 | `default.store`、`default.store-wal`、`default.store-shm` |
| SwiftData 的外部儲存目錄 | `.BuyLedger_SUPPORT/`、`.default_SUPPORT/` |
| 打不開而隔離的 SwiftData 資料庫 | `Recovered-<正整數>/` |
| 冷備份 | `MigrationBackups/` |
| 切換期間移開的帳本 | 名稱以 `BuyLedger-shared-retired-` 開頭的目錄 |
| 狀態檔 | `BuyLedger-migration-state.json`、`BuyLedger-migration-sequence.json` |

下列條件都成立才刪除：

- 這次啟動開啟的是既有的帳本，完整性檢查通過
- 帳本至少有一筆訂單
- `LedgerMovedAside/` 不存在，也沒有還沒做完的移開

後兩項避免使用者剛從空白帳本開始時，把最後一份舊資料也刪掉。刪除在背景執行，某一項失敗時記錄原因、繼續下一項，下次啟動再試。清單上沒有東西時不做任何事。

`default.store*`、外部儲存目錄與 `Recovered-<n>` 沒有在討論時逐項列給使用者，依「所有跟 SwiftData 相關的內容全數移除，不留任何檔案」納入。

替代做法：刪除帳本目錄以外的所有檔案。沒有採用，因為會刪到 Firebase 等其他元件的檔案。

### 帳本打不開時的移開改用新的目錄與紀錄檔

**Supersedes**: 06-legacy-store-import / 遷移狀態檔與主要來源標記

**Supersedes**: 06-legacy-store-import / 單一清空入口

移開的帳本放在 Application Support 的 `LedgerMovedAside/<UTC 時間>/`，和 Android 相同，也不會被舊檔案的清單比對到。移開直接使用 `:data` 的 `moveLedgerAside`，不再經過 `:migration` 的 `LedgerReset`。

`BuyLedger-launch.json` 只記兩件事：還沒做完的移開 (目標名稱與原因)，以及連續幾次在開啟帳本途中被中斷。連續三次中斷就不再自動開啟，改成提供再試一次與確認後移開；這是現有的保護，繼續保留。紀錄檔讀不懂時當成沒有紀錄：兩種內容都能從檔案的現況重新判斷，不會造成資料遺失。

### 移除資料集 checksum，保留寫入種子用的資料型別

**Supersedes**: 05-shared-ledger-database / 資料集 checksum 的正規化序列化

checksum 只用來證明匯入前後的內容相同，移除匯入之後沒有使用者。刪除計算程式、`shared/fixtures/dataset/`、parity 主題與 `ledger-dataset-checksum` 規格。

`LedgerDataset` 與 `DatasetEntity` 仍由 `LedgerDatasetRepository`、`LedgerContentWriter` 與 `LedgerSeeder` 使用，搬出 `checksum` 套件後保留。

### 種子以帳本有沒有內容判斷是否寫過

`LedgerSeeder` 目前以 `IMPORT_COMPLETED_AT` 標記寫過種子。改成資料庫裡有任何帳本紀錄就視為寫過；`LedgerDatasetRepository.insertAll` 在一次交易內寫入整份種子，所以不會有只寫一半的紀錄。照片檔在交易之前放好，中斷時只會留下沒有引用的檔案。

測試把所有紀錄 (包含主檔) 都刪除再重新啟動時會再寫入一次。種子帶有主檔，只刪除訂單的測試不受影響。

替代做法：在資料庫加一張種子標記表。沒有採用，正式的資料表不該為了測試存在。

### UI 測試改用空的種子組合代表第一次安裝

移除 `-BLUITestMigration`。空的種子組合不建立資料庫，讓 App 走和第一次安裝相同的路徑。`-BLUITestDamageSharedDatabase` 改成只需要檔案資料庫，不再要求先切換。

### 舊規格中仍有效的兩項規則搬到新的位置

`primary-store-switch` 整份移除，其中兩項和 SwiftData 無關，內容保留：

- 「Every ledger write passes through one ledger writer」搬到 `shared-ledger-database`
- 帳本打不開時擋住一般介面，搬到 `persistence-failure-recovery`，改寫成新的流程

五份整份移除的規格在封存後會留下空檔案，要手動刪除；封存不會更新既有規格的 Purpose，提到已移除規格的 Purpose 也要手動改。

### 用一個 change 與一個 PR，提交分成可以單獨審查的步驟

`kmp-migration-governance` 規定一個 change 一個 PR，而且刪除舊程式與換掉啟動流程分開合併時，中間的版本會有兩套啟動流程。提交依 tasks 的順序切開，每個提交都能建置，審查時先看啟動與升級，再看刪除。

替代做法：拆成兩個 change。沒有採用：兩者共用同一個 build 與同一次手機確認，拆開只會多一次合併與 CI。

## Implementation Contract

**使用者看得到的行為**

- 帳本正常時，啟動直接進入主內容，訂單、主檔、開團與照片和安裝前相同。
- 「更多 > 設定」沒有「資料遷移」。
- 帳本打不開時的處置：

| 原因 | 畫面說明 | 可以做的事 |
| --- | --- | --- |
| 升級沒有完成 | 帳本沒有毀損，更新沒有完成，請確認儲存空間 | 再試一次 |
| 這次打不開 | 沒有發現毀損，請確認儲存空間 | 再試一次、確認後移開 |
| 連續三次中斷 | 前幾次開啟帳本時 App 被中斷 | 再試一次、確認後移開 |
| 毀損或遺失內容 | 帳本毀損或不見了，原本的檔案留在裝置上 | 確認後移開 |
| 版本太新 | 請安裝較新的 App | 確認後移開 |
| 建立不出帳本 | 無法建立帳本，請確認儲存空間 | 再試一次 |

**介面與資料**

- `UnreadableReason` 有 `DAMAGED`、`NOT_OPENED`、`NOT_UPGRADED` 三個值。
- 帳本資料庫的 `user_version` 是 2，沒有 `MigrationMeta` 與 `MigrationIssue`。
- `LaunchReadiness.DataAvailable` 沒有參數；`LaunchReadiness.NeedsResolution` 沒有 `offersMigrationStatus`。
- `BuyLedger-launch.json` 的內容如「帳本打不開時的移開改用新的目錄與紀錄檔」。

**失敗時**

- 升級、開啟、檢查或移開失敗都以回傳值表示，不結束 App，也不建立新的帳本。
- 刪除舊檔案失敗只寫進紀錄，不影響使用，也不通知使用者。
- 診斷紀錄不含路徑、訂單內容、姓名與金額。

**驗收**

- 從第 1 版升級的測試逐表比對升級前後的內容，涵蓋訂單、主檔、開團、提醒與照片紀錄。
- 啟動準備的測試涵蓋上表每個原因、移開中斷後接著做，以及刪除舊檔案的每個條件。
- 在 `apps/`、`shared/`、`.claude/`、`.github/` 與根目錄文件搜尋 `SwiftData`、`ModelContext`、`MigrationMeta`、`LegacyDataState`、`BuyLedger.store`，只在舊檔案清單與它的測試，以及說明這份清單的文件出現。
- 手機安裝 433 之後，由使用者確認訂單數、照片與主檔。

**範圍**

- 包含：iOS App、共用模組、Android 因介面改變而要配合的部分、CI、規格、規則與文件。
- 不包含：Android 的新功能、App Store 送審、Google Play、隱私權政策的部署。

## Risks / Trade-offs

- [升級程式有錯，讓使用者的帳本打不開] → 升級只有兩個 `DROP TABLE`，在交易內執行；以第 1 版快照和從模擬器 432 取得的資料庫測試；安裝前有 Finder 備份；失敗時只提供再試一次。
- [刪除之後才發現帳本少了資料] → 刪除前要通過完整性檢查而且有訂單；安裝前先在 431 或 432 確認移開份數是 0，備份裡也有全部舊檔案。
- [不能退回 432] → 已告知使用者。問題以新的 build 修正。
- [啟動流程重寫造成現有保護消失] → 刪除舊的啟動判斷之前，先逐項對照它的測試，列出仍適用的情況並移到新測試。
- [改動很大，審查容易漏看] → 提交依步驟切開；審查等級 `xhigh` 並加派架構審查。
- [和 432 的改動衝突] → 等 432 合併後才開始寫程式。
- [`15-android-feature-screens` 也改到同名的需求，封存時後套用的整段取代前面的] → `15` 先封存，本 change 的 `android-app` 與 `persistence-failure-recovery` 已經以 `15` 的內容為底；開工時再核對一次。

## Migration Plan

1. 432 完成並由使用者在手機確認，它的改動合併進 `features/kmp-3.0.0`。
2. 把 `features/kmp-3.0.0` 併入本分支後開始實作，通過測試與審查後開 PR。
3. 使用者同意後合併。
4. 上傳之前：使用者關閉這個 App 的 TestFlight 自動更新，做 Finder 備份並核對內容；在資料遷移頁確認移開份數是 0。自動更新開著時，上傳之後手機可能在備份之前就裝上 433。
5. 使用者同意後上傳 433 並安裝，備份要和安裝在同一天；確認訂單、照片、主檔，並重走受影響的操作。
6. 確認後 `features/kmp-3.0.0` 合併進 `main` (PR #78)，由使用者決定。

回退：433 安裝後不能裝回 432。問題以新的 build 修正；帳本無法修復時，由使用者決定是否還原安裝前的 Finder 備份。
