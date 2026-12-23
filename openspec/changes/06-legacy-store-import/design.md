## Context

- KMP 遷移第 6 個 change，Phase 2 第二段，在 `kmp/phase-2-shadow` 接續 `05`。本 change 合併後不單獨出 build；Phase 2 的 2.7.0 在 `07` 之後出，屆時 `06` 與 `07` 一起上 TestFlight。2.7.0 是遷移中唯一以 SwiftData 為主要來源、又能讀共用資料庫的 build，也是 `08` 之後的回退目標，上架後程式碼就凍結，所以回退需要的基礎設施在本 change 與 `07` 定案。
- `05` 已提供共用資料庫 (`:data`)、repository、以檔案路徑進出的 `PhotoStore`、鍵值形式的 `MigrationMeta` 與只開放給 `:migration` 的 `clearLedgerTables()`、資料集 checksum (Kotlin 實作、Swift 測試目標實作、`shared/fixtures/dataset/` 黃金向量、日常與驗證兩種照片模式)。`01` 的正規化十進位轉換與 `Date` 捨去到整毫秒的轉換只在測試目標。
- `02` 的組裝根是 `:bridge` 的 `startSharedKoin`，測試以 `makeSharedEnvironment` 建立隔離環境，並預告本 change 加入資料庫目錄參數；`:migration` 在模組分層表第 3 層、只有 iOS target。`03` 規定照片以檔案路徑跨邊界、Swift 可見的 API 以結果值回報失敗；Kotlin 物件不是 `Sendable`，App 長期持有的共用物件 (例如 `SharedEnvironment`) 要經 `KotlinReference` 包裝，它目前在 `apps/ios/BuyLedgerTests/SharedBridge/`，由本 change 移到 App target 的 `Core/`。它只包裝設計成可以在任何執行緒使用的物件；畫面的 Store (`09`) 由 `@MainActor` 型別直接持有，不包裝。共用模組的命名空間別名叫 `Shared<模組名>`，全部放在同一個檔案。
- iOS 現況 (2026-12-22 讀碼)：
  - `PersistenceContainer.Bootstrap` 的狀態為 `.healthy` 或 `.degraded(reason:)`；degraded 時 App 顯示 PersistenceFailure 畫面。
  - `BuyLedgerDatabase` actor 以 `read`／`write` 每次建立一個 context；`quarantineStore()` 把 `BuyLedger.store` 系列檔案移到 `Recovered-<n>` 目錄 (需使用者確認，見 `persistence-failure-recovery`)。
  - `OrderRecord.photos` 是嵌入式 Codable 的 `[Data]` (已正規化的 JPEG)，`OrderService.fetchOrders` 讀訂單時不含照片。
  - UI 測試的 `BLUITestHarness` 以記憶體或 `BuyLedgerUITest/` 目錄的 SwiftData 執行，Service 由 harness 以 `liveValue` 組成。
  - `LayerBoundaryTests` 禁止 `Core/` 與 `Shared/` 引用 `Features/` 的型別。
  - 遙測：Crashlytics、Analytics、Performance 一律啟用 (`telemetry-transparency`)。
  - 在地化：`Localizable.xcstrings`，來源語言 `zh-Hant`，另有 `en`。
- `01` 的盤點紀錄 (task 3.2) 提供實際資料的筆數、重複與異常數量、照片張數與位元組，是本 change 異常處置與前提檢查的依據。
- 架構審查 (2026-12-22) 與本 change 有關的項目：照片位元組跨邊界 (C4)、回退與再升級需要的主要來源標記 (C1、C2)、清空入口與匯入前提 (C3)、遷移狀態與清空語意 (I1)、匯入期間的寫入 (I2)、操作之間沒有單一擁有者 (I3)、同名主檔合併與 checksum 互斥 (I7)、冷備份取不回來 (I10)、以 store 主檔雜湊證明沒寫入會假通過 (I11)、測試隔離 (I13)、`Core/Migration/` 引用 Feature 型別 (I14)、狀態頁是過渡程式碼 (M2)、命名 (M3)、重跑不必重寫照片 (M5)。原始報告不進 repo，修正寫在下方各節。
- 第二輪架構審查 (2026-12-22) 與本 change 有關的項目：移開共用資料庫的順序在中斷後會讓 2.7.0 清空 SwiftData、狀態檔沒有單一擁有者與前向相容、`moveAside` 需要可重開的連線、`primarySwitchedAt` 有兩種意思、移開目錄的清單與冷備份在中斷時會不一致、混用 Unicode 形式的名稱。修正同樣寫在下方各節。

## Goals / Non-Goals

**Goals:**

- 共用資料庫在每台裝置上取得一份與 SwiftData 快照相同的資料，並以兩端 checksum 證明。
- 任何失敗都不影響 App 使用，也不改動 SwiftData 的檔案。
- 主要來源標記放在共用資料庫之外，所有遷移操作經單一遷移引擎依序執行，是主要來源或尚未落地的共用資料庫只能被移開、不能被清空或刪除 (規則在本 change 建立，`07`、`08` 沿用)。
- 移開、清空、匯入、備份的任何兩步之間行程結束，下次啟動都能接著做完，不會把空的共用資料庫當成主要來源。
- 冷備份取得回來：原始一份永久保留到 `13`，並納入裝置備份。
- 匯入狀態與異常在 App 內可查，遠端只收到不含個人內容的摘要。

**Non-Goals:**

- 不雙寫 (屬 `07`)，不從共用資料庫讀資料給畫面 (屬 `08`)。
- 不匯入 `CurrencyMetadataRecord` (可重抓的快取；共用資料庫的表在 `08` 切換後由 App 重新抓取填入)。
- 不搬設定 (UserDefaults 留在平台端)。
- 不提供 App 內匯出或把冷備份給使用者下載。

## Decisions

### Swift 推送資料、照片以路徑交給 Kotlin

- `:migration` 的 `LegacyImportSession` 由 Swift 依序呼叫：`begin()` → `appendReferenceData(...)`、`appendCampaigns(...)`、`appendReminderLinks(...)`、`appendFeeItems(...)`、`appendOrders(batch)` → 逐筆 `appendPhoto(orderId, position, stagingPath)` → `finish(sourceChecksum)`。參數都是不帶泛型的值型別，金額是正規化十進位字串，時間是捨去到整毫秒的 epoch 毫秒。這些 Swift 看得到的帳本值型別 (訂單、開團、主檔、提醒連結) 與轉換成 Kotlin 領域型別的對映放在 `:data`，`07` 的 repository 入口與 `09` 的寫回操作沿用同一份，不放在 `:migration` 或 `:bridge` (`:data` 不能引用較高層的型別)；名稱不可和 App 型別相同。每批的筆數只依進度更新與中途停止的反應時間決定，不必為跨界成本縮小：`03` 實測 Swift 建立並傳入 5,000 筆訂單 (每筆 3 個品項) 約 125 毫秒 (模擬器、Debug)。每批之間有 `await`，用過的 Kotlin 物件會隨 autorelease pool 清空而釋放；改成沒有 `await` 的迴圈時，要把每一批包進 `autoreleasepool`，否則整個匯入的物件都留到最後。
- Kotlin 端：`appendPhoto` 以 `PhotoStore.adopt` (要求驗證既有檔) 把暫存檔串流算雜湊並搬到雜湊檔名，其餘資料收進匯入暫存；`finish` 在單一交易寫入全部列，再以驗證模式算 checksum 與 `sourceChecksum` 比較。照片清理是 `05` 的獨立操作 `cleanUpPhotos()`，引擎每次啟動只在開啟共用資料庫並確認有匯入完成標記之後呼叫一次；匯入、重建與移開的過程都不呼叫，中斷後已放好的照片才能沿用。任何一步失敗都回傳結果型別 (`ImportOutcome`)，不拋例外到 Swift。
- Swift 端 `LegacyLedgerExporter` 放在 `Core/Migration/`，只用 `BuyLedgerDatabase` 與 `Core/Persistence/Records/` 的 record，不引用任何 Feature 的 Service 或型別：
  - 一次 `BuyLedgerDatabase.read` 讀出主檔、開團、提醒、費用項目與所有訂單 (不含照片)，這就是匯入的快照。
  - 照片逐筆訂單讀出 (`OrderRecord.photos`，每次一個 `read`)，寫到 `photosDirectory/.staging/<識別碼>` 後交出路徑；同一時間只持有一筆訂單的照片。快照之後被刪除的訂單讀不到照片時，該訂單以空的照片清單推送。
  - Swift 對「實際推送的值」(快照的列加上實際寫出的照片雜湊) 算 `sourceChecksum`，與 Kotlin 匯入後的結果比較。
- 決策來源：路徑傳遞由主對話代選 (與 `03` 的規格一致)；不引用 Feature 型別依架構審查建議。未採用「`appendPhoto` 直接傳位元組」：Swift 無法建構 Kotlin 的 primitive array。未採用「照片經 `OrderService.fetchOrderPhotos` 讀取」：會讓 `Core/Migration/` 引用 `Features/`。其他替代見 proposal。

### Swift 端的 checksum 與正規化轉換進入 App 本體

- `01` 的正規化十進位與毫秒轉換、`05` 測試目標內已以黃金向量驗證的資料集序列化，搬到 `apps/ios/BuyLedger/Core/Migration/`，測試目標改用 App 本體的實作 (不留兩份)。
- `LedgerDatasetChecksumTests` 與 `DatasetSerializationKeysTests` (`05` 建立) 改為測試 App 本體的實作，向量與斷言不變。
- 決策來源：主對話代定。

### 遷移狀態檔與主要來源標記

- 兩個檔案都放在 `Application Support/`，在共用資料庫目錄 `BuyLedger-shared/` 之外，納入裝置備份，寫入一律以原子寫入 (`Data.write(options: .atomic)`) 完成：
  - `BuyLedger-migration-state.json`：決定哪一邊是主要來源，只在低頻的時機改寫：建立或重新推斷、換了組建後第一次啟動、匯入開始與結束、重新檢查、切換、落地、移開、退役。每次寫入都要改的欄位放序號檔。
  - `BuyLedger-migration-sequence.json`：`07` 起每次寫入要改兩次的 `writeIntentSequence` 與 `secondaryAppliedSequence`。分開存放讓高頻的改寫不會碰到主要來源標記。
- `MigrationStateStore` (`Core/Migration/State/`) 是兩個檔案的單一擁有者：同步的 `final class`，內部狀態以 `Synchronization.Mutex` 保護 (不需要 `@unchecked Sendable`)，啟動時讀一次，之後以記憶體的副本為準。只提供欄位級的更新函式 (例如「記錄切換」、「記錄落地」、「開始移開」、「完成移開」、「寫入意圖序號」)，呼叫端拿不到可以整份覆寫的介面；寫檔失敗，或寫入後無法確實存進儲存裝置時，記憶體的副本不變，檔案也寫回原本的內容並回傳失敗。
- **每個行程只有一個 `MigrationStateStore` 與一個 `MigrationEngine`**，都由 `MigrationAssembly` 建立，由守門測試確認：各自持有一份副本時，後寫的會蓋掉先寫的。
- 狀態檔的欄位 (`schemaVersion` 為 1)：
  - `primaryStore`：`swiftData` 或 `shared`。
  - `writerBuild`：最後寫入這個檔的 App 版本與 build 號。
  - `everSharedPrimary`：共用資料庫目前是主要來源，或它的資料還沒有落地回 SwiftData (移開還沒完成)。為真時任何流程都不得清空它。落地完成或移開完成後改為假。`primaryStore = swiftData`、`everSharedPrimary = true` 而沒有 `pendingMoveAside` 的組合不會由任何流程寫出；讀到時當作 `primaryStore = shared` 處理。
  - `pendingMoveAside`：正在進行的移開的目標目錄名，沒有進行中的移開時不存在 (見「單一清空入口」)。
  - `unfinishedImportCount`：開始匯入前加 1，匯入結束 (不論成敗) 後移除，沒有時當作 0。用來數被中斷的匯入，見「匯入時機、前提與重跑」。
  - 之後的 change 使用的欄位先列出：`07` 的 `landedAt`；`08` 的 `switchedAt`、`lastSwitchAttemptSourceChecksum`；`13` 的 `writeBackStoppedAt`、`legacyStoreRetiredAt`、`legacyDataThrough`。
- **前向相容**：讀到不認得的欄位時原樣保留，改寫檔案時一起寫回。`schemaVersion` 高於 1 時不改寫檔案、不匯入，引擎進入 `needsAttention` (`07` 改成阻擋畫面)。2.7.0 仍是回退目標的期間，`schemaVersion` 維持 1，只能新增欄位，不改既有欄位的意思。
- **狀態檔存在但讀不出內容** (讀取錯誤，不是檔案不在，也不是內容無法解析) 時，不推斷也不改寫，引擎進入 `needsAttention` 且不匯入 (`07` 改成阻擋畫面)；「重新檢查」會再讀一次。檔案裡可能記著共用資料庫是主要來源，以推斷的結果覆寫會丟掉這項紀錄。
- **狀態檔不在或無法解析時的推斷** (第二份紀錄在 `MigrationMeta`：`08` 切換時寫 `primarySwitchedAt`，`07` 落地時寫 `landedAt`)：
  - 共用資料庫可開啟、`primarySwitchedAt` 有值，且沒有 `landedAt` 或 `landedAt` 較早：視為 `primaryStore = shared`、`everSharedPrimary = true`。
  - 共用資料庫的檔案存在但打不開：無法判斷，同樣視為共用資料庫為主要來源，由使用者決定怎麼繼續，不自動匯入。
  - 其他情況視為從未切換。
  - 推斷的結果立刻寫成新的狀態檔 (`switchedAt`、`landedAt` 取自 `MigrationMeta`)，之後以它為準。
  - 共用資料庫已存在時，先記一筆 `migrationStateMissing` 再寫新的狀態檔 (全新裝置不記)：先寫檔的話，寫完就中斷時下次啟動看到正常的狀態檔，不會再記；序號檔不在而共用資料庫有完成標記時，視為兩個序號不相等。
- 本 change 的 build (SwiftData 為主要來源) 啟動時：狀態顯示 SwiftData 為主要來源或沒有紀錄時，寫入 `primaryStore = swiftData` 與自己的 `writerBuild`；狀態顯示共用資料庫為主要來源時不改寫，引擎進入 `needsAttention` 且不匯入。`07` 把後一種情況改成回退落地程序。
- 決策來源：標記放在資料庫外由主對話代選。同步的單一擁有者、欄位級更新、前向相容、序號拆檔與改看 `landedAt` 依第二輪審查建議 (序號由寫入與寫回兩個工作各自更新，各自「讀檔、改、寫檔」會互相蓋掉，被蓋掉的可能是 `primaryStore`；2.7.0 上架後要讀之後每個 build 寫的檔；`primarySwitchedAt` 在落地後不會清掉，單看它會把已落地的裝置誤判成已切換)，`pendingMoveAside` 由主對話代選。未採用「標記只放 `MigrationMeta`」：資料庫打不開、被隔離或重建時標記會一起不見。未採用 `UserDefaults`：與設定共用同一個檔，遷移狀態的原子性與備份還原時的一致性較難說明。未採用 actor：`09` 的 Kotlin 寫入要以同步成員讀寫序號。

### 遷移引擎

- `MigrationEngine` (`Core/Migration/`) 是遷移模式的唯一擁有者。本 change 的模式：`notImported`、`importing`、`imported`、`needsAttention`；`07` 加入 `shadow`、`paused`、`landing`，`08` 加入 `sharedPrimary`、`switching`、`aligning`。模式由狀態檔與 `MigrationMeta` 推得，狀態頁與之後的 Service 組合都向引擎查詢，不各自讀檔。
- 匯入、重新檢查 (本 change) 以及之後的比對、重建、落地、切換、對齊，都以請求的方式交給引擎；引擎一次只執行一個操作，其餘依 FIFO 排隊，同一種請求在佇列中只保留一個。狀態頁的按鈕只送請求。啟動後的匯入請求每次啟動只接受一次：每個視窗的根畫面出現時都會送，全部接受會在同一次啟動用完自動重試的次數。
- 引擎以單一背景工作依序消費佇列 (不是在 actor 方法內 `await` 長時間操作，避免 actor 重入讓兩個操作交錯)。
- 決策來源：依架構審查建議 I3 (原本的匯入、比對、重建、切換、對齊分散在五個元件與兩個按鈕，沒有互斥規則)，寫法由主對話代選。

### 單一清空入口

- `:migration` 的 `LedgerReset` 是清空或移開共用資料庫的唯一入口，提供兩種模式：
  - `clearLedger`：呼叫 `05` 的 `clearLedgerTables()`，同一個交易刪除帳本列與匯入完成標記，保留其餘 `MigrationMeta`、`MigrationIssue` 與照片檔 (照片以內容定址，重跑時沿用，未被引用的由清理規則處理)。
  - `moveAside(target)`：把整個 `BuyLedger-shared/` 目錄 (資料庫、`-wal`、`-shm`、`OrderPhotos/`) 改名保留，原位置建立新的空資料庫。
- **移開一律先寫狀態檔、後搬檔案**，順序固定為：
  1. Swift 決定目標目錄名 `BuyLedger-shared-retired-<UTC 時間>`，在一次原子寫入內設定 `pendingMoveAside`、`primaryStore = swiftData` (由主要來源退下時同時寫 `landedAt`；`13` 停止寫回後的移開例外，寫了會讓退役標記失效)，`everSharedPrimary` 維持原值。
  2. Kotlin 關閉 `05` 的 `DatabaseHandle`；目標目錄不存在時把 `BuyLedger-shared/` 改名過去 (來源也不存在時略過)。
  3. 在原位置建立新的空資料庫，已存在時直接沿用 (上一次中斷留下的)。以另一個 `DatabaseHandle` 實例開啟被移開的資料庫，把 `MigrationMeta` (匯入完成標記的四個鍵與 `primarySwitchedAt`、`primarySwitchChecksum`、`landedAt`、`landingAttemptCount`、`landingBackupName` 除外) 與 `MigrationIssue` 複製過去；已存在的鍵與編號略過。複製以資料表裡的原字串鍵與 issue 原本的編號進行，不經 `MigrationMetaKey` 列舉：2.7.0 之後的 build 可能寫入 2.7.0 不認得的鍵，逐一列舉會無聲遺失。`05` 的 `MigrationStateRepository` 沒有提供這種讀寫，由本 change 在 `:data` 加入複製操作 (標註 `@LedgerLifecycleApi`，只加查詢，不改資料表)。舊資料庫打不開或讀取失敗時記一筆 `migrationMetaLost`，不中止。
  4. Swift 清掉 `pendingMoveAside` 並把 `everSharedPrimary` 改為假。
- 任何一步之後行程結束，下次啟動看到 `pendingMoveAside` 就在根畫面之前從第 2 步接著做；每一步都可以重做，不會產生「狀態仍以共用資料庫為主，但資料庫是空的」。移開做不完時 (例如空間不足而無法建立新資料庫) 不擋介面：SwiftData 已是主要來源，引擎進入 `needsAttention`，寫入只寫 SwiftData，下次啟動再接著做。
- **什麼時候用哪一種**：
  - 重跑匯入與影子期的重建一律 `clearLedger`：SwiftData 是完整的主要來源，共用資料庫只是副本。
  - `moveAside` 只用在兩種情況，都在根畫面之前、還沒有 repository 使用連線時執行：使用者在阻擋畫面確認後 (`07`、`08`)；共用資料庫的檔案打不開而 SwiftData 是主要來源時，由引擎自動執行，之後重新匯入。
  - 自動移開之前先數既有的 `BuyLedger-shared-retired-*`，已有三份以上時不再自動移開，進入 `needsAttention`，使用者在狀態頁按「重新檢查」才再移開一次，避免反覆毀損時用光空間。資料庫打得開但讀不出遷移狀態時，連線正在使用，「重新檢查」只記下要移開，下次啟動時才搬檔案，狀態頁說明要重新開啟 App。
  - 執行中才發現共用資料庫打不開時，停用共用資料庫、進入 `needsAttention`，留到下次啟動處理。
- **拒絕清空的兩道檢查**：引擎在 `everSharedPrimary` 為真時不呼叫 `clearLedger`；`LedgerReset` 本身在 `MigrationMeta` 有 `primarySwitchedAt` 而沒有較晚的 `landedAt` 時也拒絕。`:data` 沒有刪除資料庫檔案的操作。
- **繞過檢查的路徑由建置擋下**：`build-logic` 比照 `LibraryOwners` 加一張可以使用 `@LedgerLifecycleApi` 的模組表 (`:migration` 與各模組的測試；`14` 再加 Android 的建立入口)，掃描正式原始碼的 `@OptIn`，其他模組使用時 `checkModuleLayers` 失敗。只靠標註時，任何依賴 `:data` 的模組寫一行 `@OptIn` 就能清空帳本。
- 被移開的目錄不記在狀態檔，需要清單時掃描 `BuyLedger-shared-retired-*`；遷移期間不自動刪除。
- 決策來源：單一入口與兩道檢查由主對話代選。先寫狀態檔、落地後就地清空、掃描目錄依第二輪審查建議 (原本先搬檔後改狀態檔，中斷會留下「狀態是共用資料庫為主，加上一個全新的空資料庫」，2.7.0 的落地會以它清空 SwiftData)；目標目錄名先寫進狀態檔、三份的上限由主對話代選。未採用「以 `everSharedPrimary` 記住曾為主要來源，之後每次重建都移開」：落地後每次不符都會多一份含照片的目錄，且要在執行中更換連線。

### 匯入時機、前提與重跑

- App 啟動到根畫面後，向引擎送出匯入請求；匯入在背景 (不在 main actor) 執行，不擋住任何畫面，使用者照常操作 SwiftData。
- 前提檢查 (全部成立才匯入)：
  - SwiftData 啟動狀態為 `.healthy` (degraded 時不匯入)。
  - 遷移狀態顯示 SwiftData 為主要來源，且沒有 `pendingMoveAside`。
  - 可用空間 (`volumeAvailableCapacityForImportantUsage`) 至少為 `BuyLedger.store` 加 `-wal` 檔案大小的兩倍 (照片以嵌入式陣列存在同一個檔案內，一份給冷備份、一份給照片檔)。
  - 冷備份已寫入並驗證 (見「冷備份納入裝置備份並保留原始一份」)。
  - 共用資料庫沒有完成標記 (`MigrationMeta.importCompletedAt`)。資料在匯入後是否變動，只由 `07` 的比對判斷，匯入不以 checksum 決定要不要重跑。
- 前提成立後才以 `05` 的 `create` 建立共用資料庫 (檔案不在時)；啟動時的開啟一律用 `openExisting`，不會自動建檔。
- 重跑：沒有完成標記時，以 `LedgerReset.clearLedger` 清空帳本表後從頭匯入；照片檔沿用，其餘 `MigrationMeta` 與 `MigrationIssue` 保留。被系統終止而中斷的匯入不計入失敗次數，另以狀態檔的 `unfinishedImportCount` 計算。
- **連續中斷五次後也停止自動重試**，顯示「需要處理」：匯入固定讓 App 終止時，失敗次數寫不進去，不設上限會每次啟動都重做。上限比失敗的三次多，因為使用者正常關閉 App 也會中斷匯入。次數存在狀態檔而不是 `MigrationMeta`：要在開啟共用資料庫之前就能讀寫。
- 失敗計數存在 `MigrationMeta.importConsecutiveFailures`：checksum 不符、異常中止或匯入錯誤各算一次，連續三次後停止自動重試，狀態頁顯示「需要處理」，由使用者按「重新檢查」才再試 (兩種計數都歸零)。
- 已完成後，每次啟動不再匯入。
- 決策來源：依架構審查建議，寫法由主對話代選。未採用「SwiftData 的 checksum 與上次來源不同就重匯」：資料一有變動就成立，等於每次啟動都重匯。未採用「重跑前刪除整個資料庫與照片目錄」：連續失敗計數會歸零，照片也要全部重寫。

### 冷備份納入裝置備份並保留原始一份

- 寫法：以 SQLite 線上備份 API (`sqlite3_backup_init`／`step`／`finish`，`import SQLite3`) 從 `BuyLedger.store` 讀出一致的快照，以 `PRAGMA integrity_check` 確認為 `ok`，失敗則不匯入。
- **先寫暫名、驗證後改名**：寫到 `MigrationBackups/.partial-<UTC 時間>/`，驗證通過才改名成正式目錄。啟動時刪除留下的 `.partial-*`，中斷的殘檔不會被當成已存在的備份。
- 位置與保留：
  - 第一次匯入前的冷備份是 `Application Support/MigrationBackups/original-<UTC 時間>/`，之後任何操作都不覆寫或刪除它 (刪除時點由 `13` 決定)。
  - 之後的冷備份 (`07` 的落地、`08` 的對齊之前) 是 `MigrationBackups/<用途>-<UTC 時間>/`，只保留最新兩份。
  - `MigrationBackups/` 不設定 `isExcludedFromBackup`，Finder 與 iCloud 裝置備份都會包含。
- 還原方式寫進 `apps/ios/README.md`：整機以 Finder 備份還原 (含 store 與冷備份)；只要用冷備份時，以 Xcode 從同版本的 tag 安裝開發 build 後，經 `devicectl` 取出 container、以冷備份取代 `BuyLedger.store` (並刪除 `-wal`、`-shm`) 再放回。`devicectl` 的步驟在 apply 時於實機以測試資料實測後才寫入；實測不可行時改寫成只有整機還原一條路徑並記錄原因。
- 演練：在模擬器以冷備份檔建立 `ModelContainer` (以 V19 schema 開啟)，讀出的各實體筆數與備份當時的 store 相同。
- 不動 `Recovered-<n>` 與 `quarantineStore()` 的規則：冷備份是複製，不是移動。
- 決策來源：納入裝置備份與保留原始一份是使用者的決定 (2026-12-22)；保留兩份與還原演練的做法由主對話代選；暫名依第二輪審查建議。未採用「設定 `isExcludedFromBackup`、只留最新一份」：TestFlight 安裝無法用 Xcode 下載 container，備份等於取不回來，匯入前的原始狀態也會被第一次對齊擠掉。

### 異常一律中止並由使用者決定

- 匯入前在快照上掃描，每個發現寫一筆 `MigrationIssue` (代碼、實體、編號或位置，不含姓名、備註、金額、主檔名稱)：

| 異常 | 代碼 | 處置 |
| --- | --- | --- |
| 訂單編號重複 | `duplicateOrderID` | 中止 |
| 開團編號重複 | `duplicateCampaignID` | 中止 |
| 開團名稱重複 (編號不同) | `duplicateCampaignName` | 中止 |
| 主檔名稱完全相同 | `duplicateReferenceName` | 中止 |
| 列舉 raw value 對不到現行 case | `unknownEnumValue` | 中止 |
| 金額無法轉成正規化字串 | `invalidAmount` | 中止 |
| 商品數量超出 32 位元整數的範圍 | `quantityOutOfRange` | 中止 |
| 寫入時任何約束違反 | `constraintViolation` | 中止 |
| 主檔名稱只差大小寫 | `caseOnlyNameDifference` | 照樣匯入並記錄 |
| 訂單引用不存在的主檔名稱 | `missingReference` | 照樣匯入並記錄 |
| 同一開團有多筆提醒連結 | `multipleReminderLinks` | 照樣匯入並記錄 (兩邊都不設唯一鍵) |
| 名稱在 Unicode 正規等價下相同但位元組不同 | `mixedUnicodeForm` | 照樣匯入並記錄 |

- 訂單狀態與客戶等級的未知列舉值不在掃描範圍：SwiftData 讀取 record 時就會解碼這兩個欄位，無法取得原始值；App 對它們的處理和 2.x 相同。
- `mixedUnicodeForm` 掃描主檔、開團、費用與客戶名稱，以及訂單內引用它們的名稱：Swift 的 `==`、`Set` 與 `Dictionary` 把 NFC 與 NFD 的同一個字視為相等，`04` 的 `nameKey` 讓 Kotlin 的公式與 repository 規則跟著相同，但 SQLite 的 `UNIQUE` 與 checksum 的排序逐位元組比較。先知道實際資料有沒有這類名稱，影子期出現不符時才能判斷原因。表中的「完全相同」以位元組判斷，不用 Swift 的 `==`；訂單引用的名稱與主檔只差正規形式時記 `mixedUnicodeForm`，不記 `missingReference`。
- 不實作合併。1.2 依正式資料的盤點結果確認中止類異常與 `mixedUnicodeForm` 在實際資料的數量；中止類不為 0 時停止實作並請使用者決定處置 (例如先在 2.x 版以 App 修正資料，或另定以哪一筆為準的正規化規則並同步序列化規格)，不自行改規則；`mixedUnicodeForm` 不為 0 時列出筆數，請使用者決定是否先把名稱改成同一種形式。
- 決策來源：依架構審查建議；代碼名稱由主對話代選；實際出現中止類異常時由使用者決定。未採用「同名主檔合併成一筆」：Swift 端的序列化仍是兩行，兩端 checksum 永遠不同，付款方式旗標與訂單來源費用不同時也沒有以誰為準的規則。

### 完成判定以匯出快照為準

- `sourceChecksum` 是 Swift 對實際推送的值 (快照的列與實際寫出的照片雜湊) 算的 checksum；`finish` 的交易提交後，Kotlin 以驗證模式 (重算每個照片檔的雜湊) 算共用資料庫的 checksum。兩者相同才寫入完成標記：`MigrationMeta` 的 `importCompletedAt`、`importSourceChecksum`、`importAppVersion`、`importEntityCounts` 在同一個交易寫入，並把 `importConsecutiveFailures` 歸零。
- 不同時以 `LedgerReset.clearLedger` 清空帳本表，記錄 `checksumMismatch` 與兩邊的分項 checksum 與不同的逐筆雜湊 (只記實體與編號)，算一次失敗。
- 快照之後的寫入不在這次匯入內：SwiftData 仍是唯一來源，資料不會遺失；`07` 讓引擎把快照之後送出的影子寫入保留到匯入提交後再依序套用，影子期因此從一致的狀態開始。
- 決策來源：依架構審查建議，寫法由主對話代選。未採用「結束時重讀 SwiftData 比 checksum」：匯入期間的任何一次寫入都會讓整次匯入作廢，使用者開 App 多半就是為了記帳，容易連續失敗三次。

### 設定頁的資料遷移狀態頁

- 設定頁最下方新增「資料遷移」列，進入狀態頁顯示：狀態 (尚未開始、進行中、已完成、需要處理)、各實體筆數 (SwiftData 與共用資料庫並列)、完成時間、異常清單 (代碼的在地化說明、實體、編號)、「重新檢查」按鈕。
- 筆數與異常兩個區段各有三種狀態：讀不到時顯示「—」，沒有內容時顯示說明，有內容時列出。共用資料庫讀不到時顯示「沒有問題」會誤導，所以狀態頁的內容直接帶著共用資料庫是還沒建立、打不開或讀不出來，不從模式推測。共用資料庫沒有開啟時，讀取狀態頁的內容會開啟既有的檔案，不會建立。
- 匯入沒有完成時，共用資料庫的筆數顯示「—」：失敗後帳本已清空，0 不是匯入的結果。
- 介面使用系統 `List` 與既有設計系統元件，字串加入 `Localizable.xcstrings` 的 `zh-Hant` 與 `en`；沒有資料時顯示空狀態文字，不顯示假數字。
- 狀態頁是過渡程式碼：只讀引擎的狀態並送請求，不放任何遷移規則；`07`、`08` 擴充區段，`13` 決定 3.0.0 之後的去留。Phase 4 不把它搬成 Kotlin Store (依架構審查建議 M2，交給 `10` 確認)。
- 決策來源：計畫要求「設定頁診斷」；頁面結構由主對話代定。

### 遠端摘要

- 匯入結束 (成功或失敗) 時以 `TelemetryService` 記錄一次 Crashlytics non-fatal：結果代碼、耗時 (秒，取整)、各實體筆數、異常代碼與數量、App 版本；不含姓名、備註、金額、名稱、訂單編號或照片。
- 決策來源：主對話代定，受 `telemetry-transparency` 約束 (本 change 為它加一條需求)。

### 啟動時傳入儲存位置

- `initKoin()` 改為 `initKoin(configuration: SharedConfiguration)`，`SharedConfiguration` 是 Swift 可見的值型別 (資料庫目錄與照片目錄的路徑字串)，`:bridge` 把它轉成 `05` 的 `LedgerStorageLocation`。Swift 在 `BuyLedgerApp.init` 以 `Application Support/BuyLedger-shared/` 與其下的 `OrderPhotos/` 建立它。遷移狀態檔只由 Swift 讀寫，不傳給 Kotlin。
- **全域容器與獨立環境共用同一個環境型別與設定** (`02` 架構審查移交)：
  - 取用函式只寫在 `SharedEnvironment`；全域容器也以同一個型別提供 (一個回傳 App 環境的函式)，移除頂層的 `sharedClock()`。`09` 至 `12` 約三十個入口因此只寫一次。
  - `initKoin` 與 `makeSharedEnvironment` 收同一個 `SharedConfiguration`：資料庫目錄、照片目錄與可選的固定時間；`09` 的平台綁定加在同一個型別。單元測試各自傳入暫存目錄，不共用全域容器。
  - UI 測試把日期固定為 `referenceDate` 時，經同一個設定固定 Kotlin 端的時鐘，兩端不會有兩個「現在」。
  - `SharedEnvironment` 提供 `close()`，關閉資料庫連線；測試結束時呼叫後才刪除暫存目錄。
  - Swift 只在 `App/` 的組裝根取得 App 環境，以 `prepareDependencies` 注入；單元測試不注入，維持未覆寫即失敗。第一個正式使用端出現時，比照 `DependencyConventionScanTests` 加守門測試。
- **UI 測試的啟動順序**：容器早於 `prepareUITestHarnessIfNeeded()` 建立，而共用資料庫的位置由 harness 決定。`BLUITestConfiguration.current` 是純解析，先由它算出設定再建立容器，不調換順序，並改寫 `BuyLedgerApp.init` 的註解。
- 決策來源：主對話代定 (更新 `02` 的「需要 Swift 提供的東西等第一次用到時才加」)；環境型別、設定與時鐘的合併依 `02` 的架構審查建議。

### Swift 端的放置

- `Core/Migration/` 只放不引用 Feature 型別的通用機制：遷移狀態檔、引擎、冷備份、checksum 與正規化轉換、直接讀 record 的匯出器、`:migration` 的 Swift 呼叫端。
- Swift 與 Kotlin 交換值的寫法 (`CanonicalDecimal`、`EpochMilliseconds`) 放在 `Core/SharedBridge/`，`07` 與 `09` 直接沿用。
- 引擎與匯入的接線 (誰在啟動後送出匯入請求、狀態頁取得引擎) 放在 `App/` 的組裝根，經 TCA 依賴提供給 Feature。
- 決策來源：依架構審查建議 I14 與 `fix-decisions` 的 Swift 端放置規則。

### UI 測試與單元測試的隔離

- UI 測試模式：`BLUITestHarness` 把共用資料庫、照片、遷移狀態檔、序號檔、冷備份與移開的目錄放在 UI 測試專用的遷移目錄，經 `SharedConfiguration` 與 `MigrationStateStore` 的建構參數傳入，不碰正式路徑。記憶體 store 每次啟動建立新的遷移目錄；檔案 store 的遷移目錄放在 store 旁，重設 store 時一起清掉。
- 預設不匯入 (引擎停在 `notImported`)，UI 測試與 2.6.0 的行為相同；啟動參數 `-BLUITestMigration completed` 讓 harness 在根畫面前同步完成匯入，給遷移相關的 UI 測試使用。記憶體 store 沒有檔案可備份，冷備份與空間檢查在這個情況略過。資料來源以 `LegacyStoreSource` 表示，記憶體的 case 只存在於 Debug build，正式 build 編譯不出略過備份的路徑，沒有檔案可以備份時回報備份失敗。
- 單元測試：需要共用資料庫的測試以 `makeSharedEnvironment` 建立自己的環境與暫存目錄，可平行執行；引擎、狀態檔、冷備份的測試以注入的目錄與時鐘建立。
- 決策來源：依架構審查建議 I13 (原本 UI 測試會在每次啟動把種子資料匯入同一個真實路徑的共用資料庫，`initKoin` 又是全域一次)，寫法由主對話代選。

## Implementation Contract

- **checksum 一致**：App 本體的 `LedgerDatasetChecksumTests` 對每個黃金向量的序列化、checksum 與逐筆雜湊與檔案完全相同；`DatasetSerializationKeysTests` 0 失敗。
- **完整匯入**：以 `SchemaMigrationTests` 的 V19 測試 store 加上含照片、多幣別、合併訂單的資料執行匯入，結果為完成，兩端 checksum 相同，共用資料庫各實體筆數等於 SwiftData，照片檔的雜湊以驗證模式確認。
- **匯入期間的寫入**：匯入取得快照後寫入一筆 SwiftData 訂單，匯入仍完成，完成標記的來源 checksum 等於快照的 checksum。
- **異常**：重複訂單編號、重複開團編號、同名開團、同名類別、未知列舉值、無法轉換的金額六種 store 匯入時都中止，各有一筆對應代碼的 `MigrationIssue` 且不含客戶姓名與主檔名稱；只差大小寫的類別照樣匯入並記錄；「が」以 NFC 與 NFD 各存一筆的類別照樣匯入成兩筆並記錄 `mixedUnicodeForm`。
- **中斷與重跑**：在 `finish` 之前終止匯入後重新啟動，帳本表被清空重做並完成，已就位的照片檔被沿用 (檔案的修改時間不變)，失敗計數不增加；連續中斷五次後停止自動匯入，「重新檢查」後再試。
- **SwiftData 不受影響**：以包一層、計算呼叫次數的 `BuyLedgerDatabaseProtocol` 執行匯入，`write` 的呼叫次數為 0，匯入前後 SwiftData 的資料集 checksum 相同。
- **主要來源標記**：狀態檔不在、共用資料庫 `primarySwitchedAt` 有值時，`MigrationStateStore` 回報共用資料庫為主要來源；`landedAt` 較晚時回報 SwiftData；檔案存在但打不開時回報共用資料庫；兩份紀錄都沒有切換時回報從未切換並記錄 `migrationStateMissing`；寫入中途終止 (以注入的失敗模擬) 後檔案仍是寫入前的內容；含未知欄位的檔案在記錄切換後未知欄位仍在；`schemaVersion` 為 2 的檔案、以及存在但讀不出內容的檔案都不被改寫；寫入後無法存進儲存裝置時檔案回到原本的內容；兩個執行緒同時更新序號與記錄切換各 100 次後，`primaryStore` 是切換後的值、序號是最後一次寫入的值。
- **單一清空入口**：`everSharedPrimary` 為真時引擎不呼叫 `clearLedger`；移開的目錄含資料庫與 `OrderPhotos/`，新資料庫保留統計與 `MigrationIssue`，但沒有匯入完成標記與切換、落地的鍵；`primarySwitchedAt` 有值而沒有較晚的 `landedAt` 時 `clearLedger` 回傳拒絕，`landedAt` 較晚時可以清空；`moveAside` 之後經既有的 repository 實例寫入的訂單在新資料庫，被移開的那一份沒有變動。
- **兩步之間中斷後重啟**：移開的四個步驟之後各終止一次再啟動，最後都得到同一個結果 (狀態為 `swiftData`、`pendingMoveAside` 不存在、恰好一份移開的目錄、統計仍在、匯入完成)；冷備份寫到一半終止後重啟會重寫，沒有殘留的 `.partial-*`；清空之後、匯入提交之前終止，重啟時沒有完成標記並重新匯入。
- **引擎**：匯入進行中按「重新檢查」不會開始第二個匯入；同一次啟動第二次送出的匯入請求不執行；兩個請求依送出順序執行。
- **冷備份**：原始冷備份的 `PRAGMA integrity_check` 為 `ok`，`isExcludedFromBackup` 為假；再寫三次之後的冷備份，原始一份仍在，其餘只剩最新兩份；以冷備份建立的 `ModelContainer` 讀出的筆數與原 store 相同。
- **UI**：狀態頁四種狀態與讀不到共用資料庫的 snapshot 測試 (淺色與深色)；`DataMigrationStatusUITests` 以 `-BLUITestMigration completed` 啟動，從設定頁進入狀態頁看到「已完成」與筆數；預設啟動的 UI 測試全集結果與改動前相同。
- **遠端摘要**：以注入的假 `TelemetryService` 斷言事件內容只有規定的鍵，值不含測試資料裡的客戶姓名。
- **範圍外**：雙寫、從共用資料庫讀資料給畫面、匯入幣別快取。

## Risks / Trade-offs

- [照片多的帳本匯入時間長、佔用兩倍空間] → 背景執行、照片逐筆處理；前提檢查保留兩倍空間；耗時寫進遠端摘要以觀察實際分布。
- [冷備份納入裝置備份，佔用使用者 iCloud 空間] → 使用者決定接受 (單一使用者)；原始一份加最新兩份，大小約為 store 的三倍 (估計，`01` 盤點的照片總位元組會給實際數字)。
- [被移開的共用資料庫在遷移期間不自動刪除，每一份都含照片] → 只在檔案打不開或使用者確認移開時發生，自動移開最多三份；`13` 決定清理方式。
- [狀態檔與 `MigrationMeta` 兩處紀錄可能不一致] → 狀態檔存在時一律以它為準，`MigrationMeta` 只在它不在時用來推斷；無法判斷時偏向保守 (視為共用資料庫為主要來源，由使用者決定)。
- [`devicectl` 取出與放回 container 的還原步驟未經實測] → apply 時以測試資料在實機實測，不可行時 README 只寫整機還原並記錄原因。
- [設定頁多一個遷移狀態頁，對一般使用者是雜訊] → 只放在設定頁最下方，3.0.0 之後由 `13` 決定去留。

## Migration Plan

- 2.7.0 (含 `06`、`07`) 發佈前，使用者依 `apps/ios/README.md`「KMP 遷移期間的裝置備份」做 Finder 本機備份。
- 回退：裝回 2.6.0；SwiftData 未被修改，共用資料庫、遷移狀態檔、序號檔、照片目錄與冷備份留在 Application Support，舊版不讀它們。這條回退只在切換 (`08`) 之前成立。
