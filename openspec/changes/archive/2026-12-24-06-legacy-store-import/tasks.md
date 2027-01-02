KMP 遷移第 6 個 change (Phase 2 第二段)，在 `kmp/phase-2-shadow` 接續 `05`。合併後不單獨出 build，2.7.0 在 `07` 之後。

**分工**：實作者為主對話；審查者規則同 `01` tasks 開頭。UI 部分 (5.x) 審查時另依 `ios-hig-ui-ux` skill 檢查。

**平行組**：組 A (2.x，`shared/migration/`、`shared/data/`、`shared/build-logic/`、`shared/bridge/`、`shared/settings.gradle.kts`、`shared/bridge/api/BuyLedgerShared.swift-api.txt`)、組 B (3.1，`apps/ios/BuyLedger/Core/Migration/Checksum/` 與 `apps/ios/BuyLedgerTests/Parity/`)、組 C (3.2，`apps/ios/BuyLedger/Core/Migration/Backup/`)、組 D (3.3，`apps/ios/BuyLedger/Core/Migration/State/` 與 `Engine/`) 改的檔案不重疊，可以平行；4.x 起依序。熱點檔 `apps/ios/BuyLedger/App/` 的組裝根只在 4.2 與 5.2 改。

**待辦超過 15 項的理由**：共 17 項。照片改以路徑跨邊界、遷移狀態檔與主要來源標記放在共用資料庫之外、單一遷移引擎與 UI 測試隔離都要在 2.7.0 之前就位 (`07` 上架後程式碼凍結)，各自需要獨立的驗證；收尾依 `kmp-migration-governance` 的固定順序分成多個需要使用者確認的步驟。

**`[after:]` 的理由**：寫在每個 task 的 `[after:]` 之後的括號內。

**`shared-ledger-database` 的兩條修改**：承接 `05` 第二次複查的建議，只把「開團同名是資料表不限制」與「訂單來源設定保存的寫法」寫清楚；行為與既有的測試都不變，沒有對應的實作 task。

**測試命名**：單元測試依 `<方法>_<情境>_<預期>`，Given／When／Then；snapshot 與 UI 測試依各自目錄既有慣例 (`apps/ios/BuyLedgerTests/SnapshotTests/`、`apps/ios/BuyLedgerUITests/`)。

**提交與 PR**：開 PR 前由未參與實作的子代理以 `/code-review` 審完整 diff，動到架構時另由 `fable-arch-reviewer` 審查 (`kmp-migration-governance`「Every pull request of a phase branch is reviewed independently before it opens」)；審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；CI 與審查都通過後，合併進 `features/kmp-3.0.0` 的 PR 由主對話合併，合併進 `main` 的由使用者決定 (「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

## 1. 開工閘門

- [x] 1.1 核對前提：`05` 已 archive 並合併進 `kmp/phase-2-shadow`；`03` 的結論 (Swift 呼叫 Kotlin `suspend` 函式時的錯誤與取消行為、照片以檔案路徑傳遞的結果) 已讀，若與 design「Swift 推送資料、照片以路徑交給 Kotlin」的假設不同先 `/spectra-ingest`。驗證：紀錄寫明合併的提交與 `03` 的結論是否相符。
  - 結果：`05` 已封存並以 PR #32 合併 (合併提交 `80ece4d5`)，本 change 從這個提交開始。`03` 的結論和 design 的假設相符：`suspend` 成為 `async throws`、取消會傳到另一端、失敗以結果型別表達、照片以檔案路徑交出；沒有需要 `/spectra-ingest` 的差異。
- [x] 1.2 盤點正式資料 (和 1.1 沒有先後，等得到備份就做；不依賴實際資料的 2.x、3.1、3.3 不用等它)：正式資料 (iPhone 15 Plus) 的備份已盤點，`apps/ios/README.md` 的盤點結論已由開發機 (iPhone 12) 的數字改成它的數字，沒有時停止並請使用者備份；對照這份盤點確認 design「異常一律中止並由使用者決定」表中「中止」類異常在實際資料的數量，若不為 0，停止並請使用者決定處置；混用 Unicode 形式的名稱 (`mixedUnicodeForm`) 不為 0 時列出筆數，請使用者決定是否先改成同一種形式；另查商品數量是否都在 1 到 999 (畫面允許的範圍)，不在範圍內的列出筆數與最大、最小值；記下盤點的照片張數與總位元組，作為冷備份與兩倍空間前提的估算依據。驗證：紀錄列出盤點數字與判斷。
  - 結果：iPhone 15 Plus 的盤點數字寫在 `apps/ios/README.md`「目前的盤點結論」。會讓匯入中止的七種異常都是 0，`mixedUnicodeForm` 是 0，商品 376 項的數量都在 1 到 26；照片 480 張、65,341,062 位元組，資料庫 66.7 MB，冷備份一份約 67 MB，兩倍空間的前提約 134 MB。沒有需要使用者決定的項目。

## 2. 共用模組

- [x] 2.1 [after: 1.1] (閘門確認 `03` 的跨邊界結論後才定介面) 依 design「啟動時傳入儲存位置」把 `initKoin()` 改為 `initKoin(configuration:)`，`SharedConfiguration` 為 Swift 可見的值型別，由 `:bridge` 轉成 `LedgerStorageLocation`；`makeSharedEnvironment` 收同一個 `SharedConfiguration` (含可選的固定時間)；取用函式只留在 `SharedEnvironment`，App 環境也以它提供並移除 `sharedClock()`；`SharedEnvironment` 提供 `close()`；UI 測試的固定日期一併傳入；更新 `BuyLedgerShared.swift-api.txt`；`KotlinReference` 移到 App target 的 `Core/`，命名空間別名集中在一個檔案，並加守門測試：App 只有允許清單裡的型別可以標 `@unchecked Sendable`，持有 Kotlin 物件的只有 `KotlinReference`。驗證：`./gradlew check` 成功 (含 `checkSwiftInterface`、`checkModuleLayers`)；`SharedBridgeTests` 改為傳入暫存目錄後 0 失敗，並斷言 App 環境與獨立環境的時鐘互不影響、`close()` 之後暫存目錄可以刪除。
  - 結果：`./gradlew check` 成功；`SharedBridgeTests` 與其他 `SharedBridge/` 測試、`UncheckedSendableScanTests` 0 失敗。
- [x] 2.2 [after: 2.1] (`:migration` 經 2.1 的設定取得儲存位置) 新增 `:migration` 模組 (只有 iOS target，模組分層表第 3 層)，依 design「Swift 推送資料、照片以路徑交給 Kotlin」、「完成判定以匯出快照為準」與「匯入時機、前提與重跑」實作 `LegacyImportSession` (分批加入、`appendPhoto` 以路徑經 `PhotoStore.adopt`、單一交易寫入、驗證模式 checksum 比較、完成標記與 `importConsecutiveFailures` 寫入 `MigrationMeta`、`MigrationIssue`、`ImportOutcome`)，並依 design「單一清空入口」實作 `LedgerReset` (`clearLedger` 與可重做的 `moveAside(target)`：經 `05` 的 `DatabaseHandle` 關閉、改名、建立、複製；`primarySwitchedAt` 有值而沒有較晚的 `landedAt` 時拒絕清空)。另依同兩節在 `:data` 加入 Swift 看得到的帳本值型別與對映、以原字串鍵複製遷移狀態的操作，並在 `build-logic` 加入 `@LedgerLifecycleApi` 使用者的檢查。讓 spec「The import completes only when both checksums match」、「An interrupted import starts over and stops retrying after repeated failures」與「The shared database is cleared or moved aside only through one entry point」的 Kotlin 部分成立。驗證：Kotlin 測試涵蓋完成、checksum 不符時帳本表被清空且失敗計數加一、清空後計數與 `MigrationIssue` 仍在而完成標記不在、重跑時已就位的照片檔不重寫但毀損的會被取代、`primarySwitchedAt` 有值時清空被拒而 `landedAt` 較晚時可以清空、`moveAside` 搬走整個目錄並建立新資料庫且只複製規定的鍵；在改名之後、建立之後、複製到一半各中斷一次再呼叫同一個 `moveAside(target)`，結果與一次完成相同；`moveAside` 之後經既有的 repository 實例寫入的訂單在新資料庫；被移開的資料庫無法讀取時記 `migrationMetaLost` 且行程不中止；`checkSwiftInterface` 確認 Swift 可見的宣告沒有 `ByteArray`；被移開的資料庫有一個不在 `MigrationMetaKey` 的鍵時，新資料庫也有它，複製到一半中斷再重做時 `MigrationIssue` 沒有重複；`:migration` 以外的模組在正式原始碼 opt in `LedgerLifecycleApi` 時 `checkModuleLayers` 失敗並指出模組。
  - 結果：`:migration` 28 項、`:data` 248 項、`:bridge` 11 項測試 0 失敗，`checkModuleLayers` 與 `checkSwiftInterface` 成功；`LifecycleApiUsersTest` 確認其他模組使用 `LedgerLifecycleApi` 時會失敗並指出模組。

## 3. iOS 基礎

- [x] 3.1 [after: 1.1] (閘門確認 `05` 的黃金向量已合併) 依 design「Swift 端的 checksum 與正規化轉換進入 App 本體」把正規化十進位轉換、毫秒轉換與資料集序列化搬到 `apps/ios/BuyLedger/Core/Migration/Checksum/`，測試目標改用 App 本體實作。搬移時一併處理 `05` 第二次複查留下的排版：`LedgerDatasetChecksum` 與 `DatasetSerializationKeysTests` 中寫在另一個 closure 內的 closure 改成多行，兩個參數的 closure 改成具名。讓 spec「Every implementation reproduces the golden vectors」(`ledger-dataset-checksum`) 對 App 本體的 Swift 實作成立。驗證：`LedgerDatasetChecksumTests` 對 `shared/fixtures/dataset/` 每個向量的序列化、checksum 與逐筆雜湊相同；`DatasetSerializationKeysTests`、`ParityFixtureTests` 與 `CanonicalDecimalTests` 仍 0 失敗。
  - 結果：`LedgerDatasetChecksumTests`、`DatasetSerializationKeysTests`、`ParityFixtureTests`、`CanonicalDecimalTests` 0 失敗；測試目標不再有第二份實作。
- [x] 3.2 [after: 1.1, 1.2] (1.2 記下的照片位元組決定備份測試的資料量) 依 design「冷備份納入裝置備份並保留原始一份」實作 `MigrationColdBackup` (SQLite 線上備份 API、先寫 `.partial-` 暫名並以 `PRAGMA integrity_check` 驗證後改名、原始一份不覆寫、其餘保留最新兩份、不設定 `isExcludedFromBackup`)。讓 spec「A verified cold backup precedes the first import」成立。驗證：以 V19 測試 store 執行後原始備份 integrity 為 `ok`、目錄的 `isExcludedFromBackup` 為假；再寫三次之後原始一份仍在且其餘只剩最新兩份；注入的 integrity 結果不為 `ok` 時回傳失敗；在驗證之前與改名之前各終止一次後重啟，`.partial-*` 被刪除、備份重新寫入，殘檔不會被當成原始備份；模擬器演練：以原始備份建立 V19 的 `ModelContainer`，各實體筆數與備份時的 store 相同。
  - 結果：`MigrationColdBackupTests` 0 失敗，含以原始備份建立 `ModelContainer` 後筆數相同、驗證失敗不留目錄、中斷的暫存目錄被刪除。
- [x] 3.3 [after: 1.1] (引擎的模式定義依閘門確認的 `05` 鍵表) 依 design「遷移狀態檔與主要來源標記」與「遷移引擎」實作 `MigrationStateStore` (兩個檔案的單一擁有者、`Synchronization.Mutex`、欄位級更新、原子寫入、保留未知欄位、`schemaVersion` 較高時不改寫、推斷規則、`migrationStateMissing`、`pendingMoveAside` 的開始與完成) 與 `MigrationEngine` (單一背景工作依序消費、同種請求合併、模式推導)。讓 spec「The primary-store marker is kept outside the shared database」與「Migration operations run one at a time through a migration engine」成立。驗證：單元測試涵蓋 design 的 Implementation Contract「主要來源標記」列出的每一項 (含 `landedAt` 較晚、檔案存在但打不開、未知欄位保留、較高的 `schemaVersion`、兩個執行緒並行更新)、全新裝置不記 issue、狀態記錄共用資料庫為主要來源時 SwiftData 為主的 build 不改寫；匯入進行中再送兩次重新檢查只排一個、不同種請求依送出順序執行。
  - 結果：`Core/Migration/State/` 與 `Engine/` 的測試 0 失敗，涵蓋 design「主要來源標記」的每一項與工作合併、依序執行。

## 4. 匯入流程

- [x] 4.1 [after: 1.2, 2.2, 3.1] (異常的處置要先看過正式資料；需要 2.2 的匯入介面與 3.1 的序列化) 依 design「Swift 推送資料、照片以路徑交給 Kotlin」與「異常一律中止並由使用者決定」實作 `LegacyLedgerExporter` (只讀 record、一次 `read` 取得快照、照片逐筆寫到暫存檔) 與異常掃描。讓 spec「The import reads the legacy store without modifying it」與「Anomalies are recorded and handled by fixed rules」成立。驗證：表中七種中止類異常的 store 都中止且各有一筆對應代碼的 issue、issue 內容不含測試資料的客戶姓名與主檔名稱；只差大小寫的類別，以及以 NFC 與 NFD 各存一筆的同一個名稱，都照樣匯入並各記一筆；以計算呼叫次數的 `BuyLedgerDatabaseProtocol` 包裝執行匯入，`write` 次數為 0 且前後 SwiftData 的資料集 checksum 相同；`LayerBoundaryTests` 確認 `Core/Migration/` 沒有引用 `Features/`。
  - 結果：七種中止類異常逐一中止並各記一筆，內容不含姓名與名稱；`write` 次數為 0，匯入前後的 SwiftData checksum 相同；`LayerBoundaryTests` 通過。
- [x] 4.2 [after: 3.2, 3.3, 4.1] (需要冷備份、引擎與匯出器) 依 design「匯入時機、前提與重跑」與「完成判定以匯出快照為準」把匯入請求接到引擎：前提檢查 (healthy、狀態為 SwiftData 主要來源、兩倍空間、冷備份、沒有完成標記)、啟動到根畫面後在背景送出、以快照算 `sourceChecksum` 後呼叫 `finish`；啟動時依 design「單一清空入口」在根畫面之前接著做完 `pendingMoveAside`，並在 SwiftData 為主要來源而共用資料庫打不開時自動移開 (最多三份)；依 design「Swift 端的放置」把接線放在 `App/` 的組裝根。讓 spec「The import starts only when its preconditions hold」與「The import completes only when both checksums match」成立。驗證：單元測試涵蓋 degraded 不匯入、空間不足 (300 MB 對 500 MB) 不匯入、已完成後 SwiftData 有新資料也不匯入、狀態記錄共用資料庫為主要來源時不匯入、取得快照後寫入一筆訂單仍完成且來源 checksum 等於快照、在 `finish` 前終止後重啟會清空重做且失敗計數不變、移開的四個步驟之後各終止一次再啟動都得到同一個結果、重建到一半終止再啟動時已就位的照片檔都還在 (檔案的修改時間設為 8 天前)、匯入完成後的啟動會呼叫一次 `cleanUpPhotos()`、已有三份移開的目錄時進入需要處理而不再自動移開、匯入前提不成立時沒有建立共用資料庫的檔案；以含照片、多幣別與合併訂單的 V19 store 完整匯入，兩端 checksum 相同、各實體筆數相等。
  - 結果：`Core/Migration/Engine/` 的測試 0 失敗，涵蓋任務列出的每一種前提、中斷與移開。另以兩台手機的資料庫複本在模擬器完整匯入，結果見 `decisions.md` T1。
- [x] 4.3 [after: 4.2] (摘要內容取自 4.2 的匯入結果) 依 design「遠端摘要」在 `TelemetryService` 加入匯入摘要的記錄。讓 spec「Migration summaries sent off device carry no personal content」成立。驗證：注入的假 recorder 斷言鍵只有規定欄位、值不含測試資料的客戶姓名與訂單編號；中止時帶 `duplicateOrderID` 的數量 1。
  - 結果：`telemetryValues_匯入完成_只有規定的欄位` 與 `telemetryValues_訂單編號重複而中止_只有代碼與數量` 通過。

## 5. 狀態頁與 UI 測試

- [x] 5.1 [after: 4.2] (狀態頁讀 4.2 接好的引擎) 依 design「設定頁的資料遷移狀態頁」新增 `MigrationStatusFeature` 與畫面、設定頁最下方的入口與「重新檢查」動作 (只送請求給引擎)，字串加入 `Localizable.xcstrings` 的 `zh-Hant` 與 `en`。讓 spec「The settings screen offers a migration status screen」、「Migration issues are shown without personal content」與「The user can start a new check after automatic retries stop」成立。驗證：`MigrationStatusFeatureTests` 涵蓋四種狀態、重新檢查會把失敗計數歸零、連按兩次不會同時跑兩個匯入；snapshot 測試涵蓋四種狀態的淺色與深色；`xcstrings` 沒有缺翻譯 (以 `jq` 檢查新鍵都有兩種語言)。
  - 結果：`MigrationStatusFeatureTests` 與四種狀態的淺色、深色快照通過，另加一張英文最大字級的快照；新增的字串都有 `zh-Hant` 與 `en` (`LocalizationCatalogTests`)。
- [x] 5.2 [after: 5.1] (UI 測試要進入 5.1 的狀態頁) 依 design「UI 測試與單元測試的隔離」改 `BLUITestHarness`：遷移檔案放在 UI 測試的遷移目錄、預設不匯入、`-BLUITestMigration completed` 在根畫面前完成匯入；新增 `DataMigrationStatusUITests` 從設定頁進入狀態頁，斷言「已完成」與訂單筆數；並依 `mobilebuildmcp` 的 UI automation 在 iPhone 17 模擬器實際點進狀態頁截圖確認。讓 spec「UI test launches isolate migration files and do not import by default」成立。驗證：受影響的 UI 測試 (啟動與 App 鎖定、設定頁、狀態頁、UI 測試啟動參數、轉向冒煙) 在 iPhone 17 與 iPad 模擬器都是 0 失敗，不跑全集 (使用者決定，見 `decisions.md` V1)；截圖紀錄寫明看到的狀態與筆數。
  - 結果：iPhone 17 通過 39 項、略過 9 項，iPad Air 11-inch (M4) 通過 44 項、略過 4 項，都沒有失敗；略過的都是只適用另一種裝置的項目，沒有兩台都略過的。在 iPhone 17 以 8 筆訂單的測試資料點進狀態頁，畫面顯示「已完成」，訂單是「現有資料 8，共用資料庫 8」，其他七種紀錄兩邊的筆數也相同。

## 6. 文件、驗收與合併

- [x] 6.1 [after: 4.3, 5.2] (文件描述完成後的結構與規則) 更新 `shared/README.md` 與 `shared/CLAUDE.md` (`:migration` 模組、`initKoin(configuration:)`、`LedgerReset` 是唯一清空入口，移開一律先寫狀態檔、後搬檔案)、`apps/ios/README.md` (共用資料庫、遷移狀態檔、序號檔、移開的目錄與冷備份的位置、遷移狀態頁、「KMP 遷移期間的裝置備份」加入冷備份的還原方式：只寫整機 Finder 還原，`devicectl` 的步驟沒有實機驗證，原因見 `decisions.md` V2)、`apps/ios/CLAUDE.md` (硬規則：匯入不得寫入 SwiftData 檔案；遷移操作一律經引擎；兩個遷移狀態檔只經 `MigrationStateStore` 的欄位級更新改寫，2.7.0 仍是回退目標時 `schemaVersion` 維持 1、只能新增欄位；`Core/Migration/` 不引用 Feature 型別；資料遷移相關的遠端紀錄只能用規定欄位)。驗證：主對話內容審查。
  - 結果：三份 README、兩份 `CLAUDE.md` 與三份規則檔都已更新；還原只寫整機，原因見 `decisions.md` V2。
- [x] 6.2 [after: 6.1] (驗收在文件完成後的最終狀態上跑) 主對話跑本 change 影響的測試：iOS 的 `Core/Migration` 與 `MigrationStatusFeatureTests`、snapshot 測試、`DataMigrationStatusUITests`、`RootNavigationLaunchUITests`、`LayerBoundaryTests`、`TestSuiteIntegrityTests`，以及 `cd shared && ./gradlew check`。驗證：全部 0 失敗且執行數大於 0。
  - 結果：受影響的 123 個單元測試類別通過 625 項、0 失敗；`./gradlew check` 644 項、0 失敗；UI 測試見 5.2。snapshot 測試通過 99 項、失敗 1 項：`insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊`，是 GitHub issue #19 記錄的既有問題，`main` 也會失敗，已由使用者決定不處理，沒有重錄參考圖。
- [x] 6.3 [after: 6.2] (審查完成且測試通過的 diff) 審查 (分工見本檔開頭)，範圍為本 change 全部 diff，重點是 SwiftData 只讀、個人內容不外流、中斷安全 (移開、清空、備份的每兩步之間)、是主要來源或尚未落地的共用資料庫不會被清空。驗證：審查結果與取捨寫進紀錄。
  - 結果：三次程式碼審查加一次文件審查，必修項目都已修正，見 `decisions.md` R1 至 R4。
- [x] 6.4 [after: 6.3] (審查修正後的最終 diff) 依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：紀錄逐列寫明結論。
  - 結果：逐列檢查整條分支的改動。新規則 (資料遷移、啟動關卡、隱私清單、清空與移開帳本)：有影響，已同步 `apps/ios/CLAUDE.md`、`shared/CLAUDE.md` 與 `.claude/rules/`。技術棧與外部服務：沒有新增套件、服務或金鑰，確認無文件影響。目錄與模組 (`:migration`、`Core/Migration/`、`App/Migration/`、狀態頁)：有影響，已同步兩份 README 的專案結構。讓既有描述失效的改變 (還原步驟、`06` 的合併順序)：有影響，已同步 `apps/ios/README.md` 與 root `README.md`。
- [x] 6.5 [after: 6.4] (提交前的最後一步) 審查通過後直接提交、archive、推送並開 PR (`kmp/phase-2-shadow` → `features/kmp-3.0.0`)，CI 與審查都通過後由主對話合併，不等 `07` (使用者決定，見 `decisions.md` V3)；`07` 在同一條分支接著做。本 change 不出 build，`07` 合併之前也不從 feature branch 出 build，不適用 `kmp-migration-governance`「Each phase closes in a fixed order」。驗證：PR 的 CI 全部通過並合併。
  - 結果：PR #33 的 Shared Tests (Android host、iOS simulator) 與 iOS Unit Tests 都通過，UI Regression 依條件略過；2026-12-24 由主對話合併，合併提交 `e1379567`，合併前後的檔案樹相同。
