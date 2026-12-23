## Context

- KMP 遷移第 5 個 change，Phase 2 的第一段。工作分支 `kmp/phase-2-shadow`，自 `features/kmp-3.0.0` 切出；Phase 2 的 `05`、`06` 依序在這條分支進行，`07` 在 `kmp/phase-2-shadow-07` 接續 `06`；`06` 與 `07` 的 PR 一起依序合併後出 2.7.0。
- `04` 已提供值型別 (`:core-model`)、公式與訂單值變換 (`:domain`)、`LedgerDecimal`、`NameCollator` 與 fixture 轉測試原始碼的 convention plugin `buyledger.parity-fixtures` (主題對模組的對應表是 `shared/build-logic/` 的 `ParityFixtures`)。`02` 的模組分層表把 `:data` 列在第 2 層，可依賴第 0、1 層 (`:interop-probe` 除外)。`03` 的「Binary content crosses the boundary as file paths」規定照片以檔案路徑跨邊界。`01` 規定 `Date` 轉 epoch 毫秒一律捨去到整毫秒。
- SwiftData 現況 (V19，2026-12-22 讀碼)：
  - 9 個 `@Model`：`OrderRecord`、`CategoryRecord`、`PaymentMethodRecord`、`CurrencyMetadataRecord`、`OrderSourceRecord`、`ReconciliationStatusRecord`、`CampaignRecord`、`CampaignReminderRecord`、`FeeItemRecord`。
  - `OrderRecord` 內嵌 Codable 值：客戶 (`customer`：`name`、`initials`、`tier`)、商品 (`items`：`name`、`quantity`、`unitPrice`；`LedgerOrderItem` 的 `Codable` 刻意不寫出 `id`，每次讀出都是新的識別值)、類別名稱、開團名稱 (`campaignNames`)、合併來源 (`mergedSourceIDs`)、費用快照 (`feeEntries`：`name`、`calculation`、`rateBase`、`rounding`、`value`、`origin`，列舉以原始字串存放)、照片 (`photos: [Data]`，已正規化的 JPEG)。訂單以名稱參照主檔。
  - `OrderSourceRecord` 內嵌費用值 (`fees`：`feeItemName`、`value`) 與可用付款方式 (`acceptedPaymentMethods`：`paymentMethodName`、`fees`)。`CampaignReminderRecord` 沒有唯一鍵 (`campaignID`、`eventIdentifier`、`reminderTimestamp`)。
- Swift Service 是 TCA 依賴的 struct，每個操作是一個 `async throws(...)` 閉包，經 `BuyLedgerDatabase` actor 以每次一個 context 讀寫：
  - `OrderService`：`fetchOrders`、`createOrder` (編號衝突回 `OrderError.identifierCollision`)、`saveOrder`、`saveOrders`、`fetchOrderPhotos`、`saveOrderPersistingPhotos`、`removeOrder`、`mergeOrders`。`saveOrder` 與 `saveOrders` 遇到不存在的編號時以 `OrderRecord(order:)` 插入，連照片一起寫入。
  - `CampaignService`：`fetchCampaigns`、`saveCampaign`、`removeCampaign`、`renameCampaign`、`fetchReminderLinks`、`saveReminderLink`、`removeReminderLink`。
  - `LookupService`：`fetchCatalog`、`addItem`、`removeItem`、`renameItem`、`countOrders`、`applyPaymentMethodEdit`、`addFeeItem`、`removeFeeItem`、`updateFeeItem`、`updateOrderSource`、`addAcceptedPaymentMethod`。
  - `CurrencyMetadataService.refreshIfStale(ttl)` 在一個操作內讀最後更新時間、以注入的時鐘判斷是否過期、發 HTTP (讀 API key)、寫入 `CurrencyMetadataRecord`，不是純資料操作。
- SQLDelight 文件 (2026-12-22 以 Context7 查)：`deriveSchemaFromMigrations` 以 `.sqm` 推導 schema；`verifyMigrations` 讓遷移檔錯誤在建置時失敗；`schemaOutputDirectory` 未設定時不會建立遷移驗證任務；`NativeSqliteDriver` 需在 `onConfiguration` 開啟 `foreignKeyConstraints`。
- 開工前的試作 (2026-12-23，在 repo 外以 `shared/` 的副本加一個 `:data` 模組，SQLDelight 2.4.1 搭 Kotlin 2.5.0、AGP 9.4.1、Gradle 9.8.1)：
  - Android host (JDBC)、iOS 模擬器 (原生驅動) 的測試與 `linkDebugTestIosArm64` 都成功，configuration cache 可用；外掛要放在 `build-logic` 的 classpath，`:data` 以 id 套用。
  - `:bridge` 以 `implementation` 依賴 `:data` 後，iOS App 可以連結，並從 Swift 測試經 Kotlin 開啟資料庫、寫入再讀回；Xcode 專案不必加 SQLite 的連結設定，`:data` 不設 `HIDDEN` 時 Swift 介面摘要也沒有變動。
  - `deriveSchemaFromMigrations = true` 時，外掛不註冊 `verify…Migration` 與 `generate…Schema` 兩個任務 (外掛原始碼只在它為 false 時呼叫 `addMigrationTasks`)，也就沒有遷移驗證與快照可用。schema 寫在 `.sq` 時兩個任務都在。
  - schema 寫在 `.sq` 時：改了 `.sq` 沒有寫遷移、遷移引用不存在的欄位、查詢用 `RETURNING`，三種都讓 `:data:check` 失敗；補上正確的 `1.sqm` 後成功；`INSERT … ON CONFLICT DO UPDATE` 可用。
  - 原生驅動延遲開啟：內容毀損的檔案在建構時不報錯，第一次查詢才丟出可以接住的例外；關閉後再查詢丟出 `IllegalStateException`；檔案的版本較新時也是 `IllegalStateException`。
  - 以預設的 schema 開啟 0 位元組的檔案會直接建出空資料庫。App 執行中 (還沒 checkpoint) 只複製主檔也一樣：主檔的 `user_version` 是 0，50 筆訂單都還在 `-wal`；兩個檔一起複製時 50 筆都在。
  - `close()` 之後 `-wal`、`-shm` 仍留在磁碟，但 `-wal` 是 0 位元組，內容都已在主檔。
- 架構審查 (2026-12-22) 與本 change 有關的項目：照片位元組跨邊界 (C4)、遷移狀態表與清空語意 (I1)、讀取路徑與回傳內容沒有比對 (I5)、checksum 欄位清單與完整性 (I6)、幣別快取套不進鏡像 (I8)、PhotoStore 的清理與缺檔 (I9)、tasks 的依賴 (I15)、命名與表的歸屬 (M3)、`saveOrder` 插入分支 (M6)。原始報告不進 repo，修正寫在下方各節。
- 第二輪架構審查 (2026-12-22) 與本 change 有關的項目：資料庫沒有可關閉重開的擁有者、開啟會自動建檔、缺一個照片檔就算不出 checksum、讀取沒有第二排序鍵、SQLite 3.32 的語法限制太晚才檢查。修正同樣寫在下方各節。

## Goals / Non-Goals

**Goals:**

- 共用資料庫能無損表示 V19 的全部資料。
- Kotlin repository 對每個 Swift Service 操作寫出相同的資料集並回傳相同的內容 (以 fixture 鎖定)。
- 兩端共用的資料集 checksum 規則定案，欄位清單寫進規格並有守門與黃金向量；兩端的實作都在本 change 以向量驗證。
- 照片檔案的寫入、清除與讀取在中途失敗或並行時，不留下指向不存在檔案的列，也不回傳殘缺的照片清單。
- 資料庫連線有單一擁有者，可以在執行中關閉、換檔、重開；「檔案不在」與「建立新檔」是兩個不同的操作。
- schema 與查詢在 Android 最低版本的系統 SQLite 上也能執行。

**Non-Goals:**

- 不在 App 開啟共用資料庫，不匯入舊資料 (屬 `06`)，不雙寫 (屬 `07`)。
- 不提供 Swift 呼叫 repository 的 API (屬 `06`、`07`)。
- 不建設定表：設定留在平台端 (`10` 經平台能力介面)。
- 不做雲端同步或 App 內匯出 (3.0.0 之後)。
- 不在 `:data` 判斷幣別快取是否過期或發網路請求。

## Decisions

### 資料表與欄位

- 表名與欄位名採 CamelCase (計畫已決定)。主要的表：`LedgerOrder`、`OrderItem`、`OrderFeeEntry`、`OrderCategory`、`OrderCampaign`、`OrderMergedSource`、`OrderPhoto`、`Category`、`PaymentMethod`、`OrderSource`、`OrderSourceFee`、`OrderSourceAcceptedPaymentMethod`、`OrderSourceAcceptedPaymentMethodFee`、`ReconciliationStatus`、`Campaign`、`CampaignReminder`、`FeeItem`、`CurrencyMetadata`、`MigrationMeta`、`MigrationIssue`。
- 訂單的子資料表 (`OrderItem`、`OrderFeeEntry`、`OrderCategory`、`OrderCampaign`、`OrderMergedSource`、`OrderPhoto`) 以 `orderId` 外鍵連到 `LedgerOrder` 並 `ON DELETE CASCADE`，以 `position` 欄保留 Swift 陣列的順序；`OrderSource` 的子資料表比照。`OrderItem.id` 存寫入當時的識別值，讓 Kotlin 端的畫面有穩定的識別；SwiftData 沒有保存它，所以 checksum 與寫入語意的比對都不含它。`CampaignReminder` 與 SwiftData 一樣不設唯一鍵 (同一開團多筆提醒連結照樣保存)。
- 訂單對主檔照 Swift 現況以名稱參照 (例如 `LedgerOrder.paymentMethod` 是名稱、`OrderCategory.categoryName`)，不設外鍵；主檔名稱 `UNIQUE` (大小寫視為不同，與 SwiftData 的實際內容一致，大小寫衝突由寫入規則處理)；開團例外，它以編號識別，資料表不限制同名，儲存時的重名檢查留在畫面層 (`campaign-management`)。SwiftData V19 沒有宣告任何唯一性限制，編號與主檔名稱唯一是這裡刻意加上的；舊資料有重複時由 `06` 的匯入中止並回報。
- 金額、費率、比例一律 TEXT，存 `04` 的正規化十進位字串，由 `:data` 的紀錄對映以 `CanonicalDecimal` 轉換 (不用 SQLDelight 的 column adapter：它拿不到紀錄的編號，錯誤說不出是哪一筆)；讀到無法解析的字串時 repository 回傳資料毀損錯誤，不以 0 代替。列舉存 Swift 的 raw value 字串。
  - `CanonicalDecimal` 只接受 38 位以內的有效位數。寫入時超過的金額回傳寫入失敗，不寫入任何列：寫得進去卻讀不回來，會讓整筆訂單變成資料毀損。
  - 商品數量是 INTEGER，讀到超出 `Int` (32 位元) 範圍的值時回傳資料毀損錯誤，不截斷。
- 時間一律 INTEGER 的 epoch 毫秒。捨去到整毫秒只在兩個來源做：從 Swift 傳入的時間由 Swift 依 `01` 的規則捨去；Kotlin 自己取得的現在時間由 `:bridge` 註冊的 `Clock` 捨去 (包一層 `Clock.System`，`now()` 只回傳整毫秒)。`:domain` 與 repository 都不再處理，寫入後讀回的時間才會和記憶體中的值相等 (合併訂單會把現在時間寫進訂單日期)。
- 驅動一律開啟外鍵檢查與 WAL；iOS 用 `NativeSqliteDriver`，Android 用 `AndroidSqliteDriver`；iOS 的驅動綁定文字時遇到 U+0000 會截斷，所以含這個字元的文字回傳寫入失敗；Android host 測試用 JDBC 的記憶體資料庫，iOS 模擬器測試用 `NativeSqliteDriver` 的記憶體資料庫。
- `MigrationMeta` 與 `MigrationIssue` 也在 Android 的 schema 中，Android 不寫入它們 (兩張空表)。接受這個代價：把它們拆到另一個資料庫要在寫回期間多一份檔案與交易邊界 (依架構審查 M3，主對話代選)。
- 決策來源：表名風格與 SQLDelight 是使用者的決定 (計畫標「暫定」，本 change 依此實作)；表的切分、名稱參照與欄位型別由主對話代定。

### 遷移狀態表是鍵值表，清空只清帳本

- `MigrationMeta(key TEXT PRIMARY KEY, value TEXT NOT NULL)`：值是字串 (時間為 epoch 毫秒的十進位字串、計數為整數字串、結構化內容為 JSON)。之後的 change 新增鍵不需要 `.sqm` 遷移，符合 `08` 的「寫回期間 schema 不升版」。
- 本 change 先列出已知的鍵 (程式的 `MigrationMetaKey` 只宣告 `06` 的鍵，之後的鍵由使用它的 change 加入)，各 change 只能使用列出的鍵或在自己的 design 新增並同步 `shared/README.md`：
  - `06`：`importCompletedAt`、`importSourceChecksum`、`importAppVersion`、`importEntityCounts`、`importLastOutcome`、`importConsecutiveFailures`。
  - `07`：`shadowStartedAt`、`shadowWriteCount`、`shadowCheckCount`、`shadowMismatchCount`、`shadowQueueLostCount`、`shadowLastCheckAt`、`shadowLastCheckResult`、`formulaCheckCount`、`formulaMismatchCount`、`formulaLastCheckAt`、`landedAt`、`landingAttemptCount`、`landingBackupName`。
  - `08`：`primarySwitchedAt`、`primarySwitchChecksum`、`alignmentCount`、`alignmentLastAt`、`alignmentLastResult` (三個 `alignment` 鍵也由 `07` 的回退落地程序寫入)。
  - `13`：`writeBackStoppedAt`、`legacyStoreRetiredAt`、`legacyDataThrough` (舊 store 退役標記的備援，與遷移狀態檔的同名欄位一致)；`legacyStoreAbsent`、`startedEmptyAt` (新安裝與以空白帳本開始的完成標記，只存在這張表)。
- `MigrationIssue(id, createdAt, code, entity, reference, detail)`：`reference` 只放編號或位置，`detail` 只放代碼與欄位名，兩者都不放姓名、備註、金額、主檔名稱。
- `:data` 提供 `clearLedgerTables()`：在一個交易內刪除所有帳本表的列與匯入完成標記 (`importCompletedAt`、`importSourceChecksum`、`importAppVersion`、`importEntityCounts`)，保留其餘的 `MigrationMeta`、`MigrationIssue` 與 `CurrencyMetadata` (可重抓的快取，不屬於帳本)，照片檔交給清理規則處理。完成標記與帳本列同一個交易刪除，所以「有完成標記」一定代表「資料已填入」，`07`、`08` 以它判斷這個資料庫能不能當主要來源。
- 這個函式加 `@RequiresOptIn` 的註記，只有 `:migration` 的單一清空入口 (`06`) 能呼叫；`:data` 不提供刪除資料庫檔案的函式。`06` 的「移開」建立新資料庫時要複製哪些鍵由 `06` 定義。
- 決策來源：依架構審查建議 I1 (原本的固定欄位表與「清空即刪庫」會讓連續失敗計數、異常紀錄與影子期統計在清空時歸零，也與寫回期間 schema 凍結衝突)，鍵名與 opt-in 寫法由主對話代選。未採用「遷移狀態放另一個檔案」：見 proposal 的替代方案。

### schema 版本與遷移

- schema 的現行版本寫在 `.sq` (`deriveSchemaFromMigrations` 維持 false)，第一版沒有 `.sqm`；第二版起每次變更同時改 `.sq` 與新增 `<n>.sqm` (從第 n 版升到 n+1 版)，放在 `shared/data/src/commonMain/sqldelight/migrations/`。
- 開啟 `verifyMigrations` 並設定 `schemaOutputDirectory = shared/data/src/commonMain/sqldelight/databases`，每個版本提交一個 `<n>.db` 快照。`check` 內的遷移驗證任務把每個快照升到現行版本，再與 `.sq` 建出的結構比對。
  - 外掛只驗證存在的快照，漏交某一版不會報錯，所以 `build-logic` 加 `checkSchemaSnapshots`：快照必須恰好是第 1 版到 (`.sqm` 數量 + 1) 版，並納入 `check`。
  - 已隨 build 散佈的版本不得改寫快照：改了 `.sq` 又重新產生同一版的快照，驗證會通過，但使用者的資料庫缺少新欄位。這條寫進 `shared/CLAUDE.md`；第一次散佈是 `07` 的 build。
- **SQLite 語法上限是 3.32**：Android 的最低版本 (`14`，API 31) 到 API 33 用系統內建的 SQLite 3.32，而 iOS 與 JDBC 測試的 SQLite 較新，執行測試抓不到用了新語法的查詢。
  - SQLDelight 的 dialect 明確設為 `app.cash.sqldelight:sqlite-3-30-dialect` (官方清單中不高於 3.32 的最新一個，2026-12-22 以 Context7 查；下一個是 3.33)，不留給外掛依預設推導。`.sq`、`.sqm` 用到較新的語法時，建置在解析階段就失敗。
  - 因此不能用：`RETURNING`、`ALTER TABLE … DROP COLUMN`、`UPDATE … FROM`、`STRICT` 表、`GENERATED` 欄位、JSON 的 `->` 運算子。
  - 不經 dialect 檢查的原生 SQL (`PRAGMA`、`quick_check`) 只能放在 `DatabaseHandle` 與各平台的 `DriverFactory` (連線的設定)，只用 3.32 已有的 `PRAGMA`。
- 資料庫檔名 `BuyLedger-shared.db`。位置由呼叫端以 `LedgerStorageLocation(databaseDirectory, photosDirectory)` 傳入，`:data` 不自行決定平台路徑 (iOS 的路徑在 `06` 由 Swift 以 `SharedConfiguration` 傳入，`:bridge` 把它轉成 `LedgerStorageLocation`；兩個名稱分屬 Swift 可見的設定與 `:data` 內部)。
- 決策來源：主對話代定；語法上限提前到本 change 依第二輪審查建議 (原本到 `14` 的閘門才檢查，那時 schema 已在 iOS 上線，只能在使用者資料上改表)，dialect 版本由主對話代選。schema 改寫在 `.sq` 由主對話依試作結果代選；未採用「由 `.sqm` 推導 schema」：外掛在那個模式下不提供遷移驗證與快照，遷移寫錯只能在執行時發現。

### 資料庫由可關閉重開的 handle 擁有

- `:data` 的 `DatabaseHandle` 是資料庫連線的唯一擁有者 (Koin 單例)。repository 與 `MigrationMeta` 的存取不保存驅動，每次操作都經 handle 取得目前的連線；`DriverFactory` 只由 handle 呼叫，它是抽象類別而不是 `expect`／`actual`，同一個 target 的測試才能換成 JDBC 或記憶體的驅動。
- 全部操作以 handle 的一個 `Mutex` 依序執行，開始之後不受呼叫端取消影響 (已提交的寫入若因為取消而沒有回傳結果，呼叫端會以為沒有寫入)；已開啟時再開啟或建立回傳 `alreadyOpen`。
- **開啟分成兩種**：
  - `openExisting(location)`：先以檔案是否存在判斷，不存在時回傳 `missing` 且不建立任何檔案或目錄 (驅動會自動建檔建表，所以不能靠開啟結果判斷)。檔案存在時，先以不檢查版本、不建表的探測連線讀 `user_version`，關閉後再決定：
    - 0：檔案內從未建立過 schema (`create` 做到一半被中斷，或 0 位元組的檔案)，回傳 `missing`，不建表。以驅動直接開啟會得到一個看起來正常的空帳本。
    - 高於這個 build 的 schema 版本：回傳 `newerSchema`。驅動遇到這種檔案丟的是沒有型別可分辨的例外，所以由探測判斷。
    - 讀不出來：回傳 `unreadable`。
    - 其他：以驅動開啟，並執行一次查詢後才回傳成功 (驅動延遲開啟，建構成功不代表檔案可讀)。
    - 版本一律經 SQLite 讀，不直接讀檔頭：App 被系統終止後，最新的內容可能還在 `-wal`，檔頭仍是 0。
  - `create(location)`：建立新的空資料庫，執行一次查詢確定結構已寫入才回傳；已有 schema 或讀不出來的檔案回傳 `alreadyExists`，不覆寫。`user_version` 為 0 的檔案由它接著建完，所以建立到一半被中斷後可以重做。它與 `clearLedgerTables()` 用同一個 `@RequiresOptIn`，只有 `:migration` 的匯入與 `LedgerReset` (`06`) 能呼叫；Android 的第一次建立由 `14` 以同一個 opt-in 處理。
- `close()` 等進行中的操作結束後關閉連線；關閉期間 repository 的操作由 handle 依自己的狀態回傳 `databaseUnavailable` 失敗值，不交給已關閉的驅動 (它會丟 `IllegalStateException`)，不拋例外也不自動重開。之後可以再 `openExisting` 或 `create`，既有的 repository 實例不必重建就會用到新的連線。
- 所有開啟與檢查的例外都在 handle 內接住並轉成結果值，讀毀損的檔案不會讓行程中止。handle 另提供 `quickCheck()` (`PRAGMA quick_check`)，`07`、`08` 在根畫面前使用。
- 複製或搬移資料庫檔時，主檔、`-wal`、`-shm` 一起處理：連線沒有關閉過時，只有主檔等於遺失還沒 checkpoint 的寫入。
- 探測連線由 `DriverFactory` 的各平台實作提供。Android 的探測要用不刪檔的 `DatabaseErrorHandler`：系統預設在檔案毀損時刪除它。
- 決策來源：依第二輪審查建議 (`06` 的 `moveAside` 要關閉連線、改名目錄再建立新資料庫；沒有關乾淨時，之後的寫入會落在被移開的那一份；「不在」若不在建立驅動前判斷，就會得到一個空的主要來源)，介面由主對話代選。未採用「重新啟動 App 才換連線」：移開之後同一次執行就要匯入與使用。先探測版本與「0 視為不在」由主對話依試作結果代選；未採用另立一個「未建立」的結果：呼叫端的處置與檔案不在時完全相同。

### 照片以檔案路徑進出並在臨界區內處理

- 檔案位置與命名：`photosDirectory/<sha256 小寫十六進位>`，`OrderPhoto` 列只存 `orderId`、`position`、`sha256`、`byteCount`；同一張照片被多筆訂單使用時只存一份檔案。
- **進**：呼叫端把正規化後的位元組寫到 `photosDirectory/.staging/<識別碼>` 並交出路徑 (識別碼經注入的 `IdGenerator`)。repository 的照片參數是 `PhotoInput` 清單，每一項是「沿用既有照片 (雜湊)」或「新照片 (暫存檔路徑)」。`PhotoStore.adopt(path)` 串流讀檔計算 SHA-256 (不一次載入整張照片)，把內容寫進儲存裝置後原子搬移到雜湊檔名，再同步照片目錄，回傳 `:core-model` 既有的 `PhotoRef(sha256, byteCount)`。寫入列失敗時把暫存檔搬回原處，呼叫端可以用同一個路徑再試一次。路徑不是直接位於 `.staging/` 的檔案時，在動任何檔案與列之前失敗，把已保存的照片誤當成暫存檔交出時才不會刪掉正本。
- **已存在相同雜湊的檔案**：大小等於 `byteCount` 時刪掉暫存檔並沿用；大小不同時以暫存檔原子取代。呼叫端要求驗證時 (`06` 的匯入與下一項的補檔) 另外重算既有檔的雜湊，不符也取代，讓毀損的檔案在重匯時修好。
- **補檔**：`PhotoStore.restore(expectedHash, stagingPath)` 只在暫存檔的雜湊等於 `expectedHash` 時放進雜湊檔名 (取代既有檔)，否則回傳失敗。`07` 的落地與 `08` 的比對用它從 SwiftData 補回缺少或毀損的照片。
- **出**：讀取回傳 `PhotoFile(sha256, byteCount, path)` 清單，平台自己讀檔或交給圖片元件。Kotlin 端的介面沒有 `ByteArray` 參數或回傳值 (Kotlin 內部的雜湊函式除外)。
- **順序**：先放檔案、後寫列；列的交易提交後，對這次交易失去引用的雜湊在臨界區內再查一次引用，沒有才刪檔。任一步中斷都只會留下可被清理的孤兒檔，不會有指向不存在檔案的列。
- **臨界區**：同一個資料庫的「放檔、寫列的交易、交易後刪檔、清理」就是 handle 的那一個 `Mutex`，任何寫入的放檔到刪檔是一個不可交錯的區段。
- **清理的保護**：只刪「沒有任何列引用、修改時間早於 7 天」的雜湊檔與「早於 1 天」的暫存檔；查引用與刪除在同一個臨界區內；清理是獨立的操作 `cleanUpPhotos()`，開啟時不會自動執行：匯入先放照片、後寫列，而匯入是否完成要開啟後才讀得到，所以由啟動流程 (`06`) 在確認有匯入完成標記後呼叫，每次啟動一次。清理失敗不影響使用，下次啟動會再做一次。時間經注入的 `Clock`。
- **缺檔**：列在但檔案不在、或檔案大小與 `byteCount` 不同時，讀取照片的操作回傳資料毀損錯誤並帶出訂單編號與雜湊，不回傳部分清單；寫入時以雜湊沿用的照片若檔案不在，寫入失敗並回傳同樣的錯誤，不寫入任何列。刪除訂單不需要照片檔存在。
- **雜湊實作**：`expect` 的串流 SHA-256：iOS 用 CommonCrypto 的 `CC_SHA256_Init／Update／Final`，Android 用 `MessageDigest`；檔案操作用 `kotlinx-io` 的 `SystemFileSystem` (版本在 apply 時以 Context7 查)。
- 決策來源：照片存成 SHA-256 檔案是使用者的決定；以路徑傳遞是主對話代選 (與 `03` 的規格一致)；臨界區、年齡門檻與缺檔規則依架構審查建議，門檻天數由主對話代選；取代毀損檔與補檔依第二輪審查建議 (照片缺一個檔就算不出 checksum，沒有補檔就沒有修復路徑)，寫法由主對話代選。未採用「介面以 bytes 進出」：Swift 無法建構 Kotlin 的 primitive array。未採用「缺檔時回傳缺少的項目讓呼叫端決定」：iOS 的編輯流程會把殘缺清單整組寫回；Android 從備份還原後照片可能不在，那條路徑由 `14` 以自己的需求定義。

### repository 逐一對應 Swift Service

- `:data` 提供 `OrderRepository`、`CampaignRepository`、`LookupRepository`，每個 Swift Service 閉包對應一個 `suspend` 函式，名稱相同；每個寫入操作是一個資料庫交易 (對應 Swift 每次 `write` 只 `save()` 一次)。帶照片的操作以 `PhotoInput` 清單取代 Swift 的 `[Data]`，讀照片以 `PhotoFile` 清單取代。
- 錯誤以 sealed 結果型別回傳，case 逐一對應 Swift 的錯誤 enum (`PersistenceError`、`OrderError`、`FeeItemWriteOutcome`、`OrderSourceWriteOutcome`、`PaymentMethodEditResult` 等，apply 時讀 Swift 原始碼列出)，repository 不讓例外拋出交易以外。
- 讀取的排序由 Kotlin 決定，Swift adapter 不重新排序：
  - `fetchCatalog` 以注入的 `NameCollator` 排序。iOS 用 `04` 在 iosMain 的 `LocalizedStandardNameCollator`，它與 Swift 的 `LookupNameOrdering` 呼叫同一個 Foundation 函式；Android host 測試用 `04` 的 `NaturalAsciiCollator`。
  - `fetchOrders` 依 `date` 降冪、`fetchCampaigns` 依 `openDate` 降冪，日期相同時依 `id` 升冪，以位元組序比較 (SQLite 預設的 `BINARY`)。這是使用者決定 (2026-12-22)，`01` 已把 Swift 端改成同一規則。`:domain` 的 `LedgerReadOrder` 是同一條規則的另一份實作 (公式要排序傳入的訂單)，以一個測試比對兩者：同一批訂單 (含日期相同、編號只差大小寫) 由查詢讀出的順序等於以 `LedgerReadOrder` 排序的結果；開團比照。
  - 其餘讀取依 Swift Service 的排序規則。
- 以名稱比對、檢查衝突、計數與連帶更新時一律經 `04` 的 `nameKey` (Unicode 正規等價，與 Swift 的 `==` 相同)，不在 SQL 內以 `=` 比原字串；Swift Service 以 `#Predicate` 查詢的操作 (計數、付款方式、訂單來源與對帳狀態的連帶更新、以名稱找主檔) 是逐位元組比對，和它在記憶體內的比對不一致，這裡不照搬，情境對照檔也不放只差寫法的名稱 (`decisions.md` E1)；保存與輸出的名稱維持原字串，主檔的 `UNIQUE` 與 checksum 仍以位元組判斷。
- `CurrencyMetadataRepository` 不對應 `refreshIfStale`：只提供 `lastUpdatedAt()`、`replaceAll(records, updatedAt)`、`fetchAll()` 三個資料原語。過期判斷、網路與 API key 留在平台端 (iOS 沿用 `CurrencyMetadataService` 的規則，Android 在 `15`)，與 `10` 的 `CurrencyCatalogProvider` 方向一致。
- `Features/Lookups/Domain/` (名稱衝突、訂單來源設定檢查、費用項目規則、付款方式編輯計畫) 與 `Features/Orders/Domain/OrderStatusRules` 搬到 `:domain`，repository 呼叫它們，與 Swift Service 呼叫同名規則的位置一致。
- 主檔改名與移除的連帶更新 (訂單的類別、付款方式、訂單來源、對帳狀態、開團、費用名稱) 用 `04` 的訂單值變換逐筆改寫訂單，不寫成一條 SQL `UPDATE`：與 Swift 的語意一致，且費用名稱改名會牽動同名費用合併這類規則。
- 決策來源：主對話代定；幣別快取只提供原語依架構審查建議 I8 (`refreshIfStale` 含網路與時鐘，同參數送給第二個目標會變成第二次網路請求，且這張表不在 checksum 內，鏡像它沒有驗證價值)。

### 寫入語意以 repository-scenarios fixture 鎖定

- 新 fixture 主題 `repository-scenarios`：每個案例是「初始資料集 + 依序的操作 (操作名與參數) + 每個操作的結果 + 最後的資料集快照」。操作的結果包含成功時的回傳內容 (例如 `fetchOrders` 的訂單清單與順序、`countOrders` 的數字、`mergeOrders` 回傳的訂單)，不只是成功或失敗的分類。Swift 端在 `apps/ios/BuyLedgerTests/Parity/` 以記憶體 SwiftData 建立 `BuyLedgerDatabase`，依序呼叫 Service 閉包錄製；Kotlin 端以暫存目錄內的資料庫檔案依序呼叫 repository 比對。
- 主題加入 `shared/build-logic/` 的 `ParityFixtures` (對 `:data`)，`:data` 套用 `buyledger.parity-fixtures`，`checkParityFixtures` 會擋下沒有對應的檔案。
- `:data` 另外要讀 `:domain` 驗證的 `order-mutation` (無損表示) 與 `shared/fixtures/dataset/` 的黃金向量，`04` 的外掛做不到，先擴充：
  - 對應表分成「驗證」與「讀取」：每個對照檔仍剛好有一個驗證的模組，讀取的模組可以有多個，而且不影響「剛好一個」的檢查。
  - 「把 JSON 內嵌成測試原始碼」與「產生對照測試要用的主題清單」分開：讀取的模組只要前者。
  - 內嵌的來源目錄可以是 `shared/fixtures/` 底下的其他目錄；每個目錄都要有「沒有對應的檔案會讓建置失敗」的檢查。`10` 的 `shared/fixtures/platform/` 用同一個寫法。
  - `ParitySubject` 的 `compute` 不是 `suspend`，repository 的情境測試不能直接套用：在 `:parity-support` 加一個可暫停的版本，案例數、例外與空檔案的處理和現有的相同，不在 `:data` 另寫一份比對。
- 資料集快照使用本 change 定義的正規化序列化 (見下一節)，照片以雜湊表示，所以 fixture 不含照片 bytes (案例用幾 bytes 的測試資料，Kotlin 端寫成暫存檔後以路徑傳入)。名稱排序的案例只用 ASCII 名稱，讓 `04` 的 `NaturalAsciiCollator` 與 Swift 的 `localizedStandardCompare` 結果相同。
- 涵蓋：每個 Service 操作至少一個成功案例；三筆日期相同的訂單與三個開團日期相同的開團 (插入順序與編號順序不同)；`createOrder` 編號衝突；`saveOrder` 與 `saveOrders` 對不存在的編號插入 (含照片)；`mergeOrders`；主檔改名的連帶更新 (含費用名稱改名造成的同名合併)；移除被訂單使用的主檔；費用項目更新同步到訂單來源；`applyPaymentMethodEdit` 的各種結果；照片沿用既有雜湊與新暫存檔混合的寫入。
- 錄製在序列化格式經 4.1 審定後進行，避免格式調整後重錄。
- 決策來源：主對話代定；回傳內容與插入分支依架構審查建議 I5、M6。理由：`07` 的雙寫比對要能把不符歸因到匯入或寫入，寫入語意與讀取結果都必須先有共同基準。

### 資料集 checksum 的正規化序列化

- 序列化成 UTF-8 的 JSON Lines：每列一個物件，每一列 (含最後一列) 以 U+000A 結尾，鍵依規格的實體鍵表的順序、沒有多餘空白；實體依固定順序輸出 (類別、付款方式、訂單來源、對帳狀態、費用項目、開團、提醒連結、訂單)；實體內依主鍵排序 (訂單與開團依 `id`、主檔依名稱的 UTF-8 bytes、提醒連結依 `campaignId`、`eventIdentifier`、`reminderTimestamp`)；訂單內的陣列依原本的順序；金額用正規化十進位字串；時間用捨去到整毫秒的 epoch 毫秒；照片用 SHA-256 雜湊；可為空的值以 `null` 表示；`CurrencyMetadata` 不納入 (它是可重抓的快取，`06` 也不匯入)；商品項目的識別值不納入 (SwiftData 沒有保存它，每次讀出都不同，納入會讓同一份資料每次算出不同的 checksum)。
- 字串的跳脫規則寫死：只跳脫 `"`、`\` 與 U+0000 到 U+001F (後者寫成 `\u` 加四個小寫十六進位數字)，其餘字元 (含 `/` 與非 ASCII) 原樣以 UTF-8 輸出。兩端都自己寫序列化，不依賴 `JSONEncoder` 或 kotlinx.serialization 的預設輸出。
- 每個實體的鍵列在規格 (`ledger-dataset-checksum` 的實體鍵表)。Swift 端加守門測試 `DatasetSerializationKeysTests`：以 `Mirror` 或手寫清單比對序列化的鍵集合等於對應 SwiftData record (含內嵌 Codable 值) 的儲存屬性；Kotlin 端對照 SQLDelight 產生的資料表欄位。任一端新增屬性而沒有加進序列化時測試失敗，與既有的 `OrderServicePropertiesToFetchTests` 同類。
- 輸出：整份序列化 bytes 的 SHA-256 小寫十六進位為整體 checksum；另有每個實體的分項 checksum 與筆數、逐筆雜湊清單 (實體、主鍵、該列不含換行的 SHA-256；提醒連結的主鍵寫成 `<開團編號>/<事件識別碼>`)，以及依幣別的控制總額 (訂單筆數、`chargedAmount` 合計、`itemCost` 合計)。逐筆雜湊讓 `07` 的不符能指出是哪幾筆、`08` 的對齊只處理不同的列；控制總額只供診斷，不參與 checksum。
- 照片有兩種模式：日常模式用資料庫記錄的雜湊，並確認每個被引用的檔案存在且大小等於 `byteCount`；驗證模式重新讀檔計算雜湊。驗證模式用在匯入完成、切換前與 `13` 停止寫回前；日常模式用在每天的比對。檔案不在或大小不符時兩種模式都回報資料毀損 (列出全部受影響的訂單與雜湊，不是遇到第一個就停)，不產生整體與訂單的 checksum，但仍回報其餘紀錄的逐筆雜湊，讓 `08` 在照片補不回來時還能比對其他紀錄。
- 黃金向量放 `shared/fixtures/dataset/`：每個向量是一個資料集 (`input`) 與它的序列化全文、checksum、逐筆雜湊與控制總額 (`expected`)。向量的第一版由依規格另外寫的腳本產生 (不進 repo)，主對話逐行檢查序列化內容符合規格，Kotlin 與 Swift 的實作都要重現它，三份實作互相獨立；之後由 Swift 的錄製模式更新 (`06` 把 Swift 實作搬進 App 本體時沿用同一組測試)。檔案格式與 `shared/fixtures/parity/` 相同，由同一個外掛內嵌。
- 決策來源：主對話代定；鍵表、跳脫規則、毫秒規則、逐筆雜湊、控制總額、照片驗證模式與 Swift 向量驗證提前依架構審查建議 I5、I6、I15。

## Implementation Contract

- **建置與遷移驗證**：`cd shared && ./gradlew :data:check` 成功，包含 SQLDelight 的遷移驗證任務 (`verify…Migration`)、`checkSchemaSnapshots` 與兩種 target 的測試。在 `.sq` 加一個欄位而不寫遷移、遷移引用不存在的欄位、少一個版本的快照，三種都讓它失敗。
- **無損表示**：對 `04` 的 `order-mutation` fixture 中的每筆訂單，寫入後讀回與原值逐欄相等 (含商品、費用快照、類別與開團順序、合併來源)。fixture 的照片是 Base64 文字，`:parity-support` 目前直接把它當成 `PhotoRef.sha256`；這裡改成解碼後計算的雜湊與位元組數，照片檔由測試寫成暫存檔。
- **數值邊界**：39 位有效位數的金額寫入時失敗且沒有寫入任何列；數量欄位是 2147483648 時讀取回傳資料毀損。
- **寫入語意**：`repository-scenarios` 在 Swift 比對模式 0 失敗，在 Kotlin 兩種 target 0 失敗，且每個操作的回傳內容相等。
- **遷移狀態表**：寫入 `importConsecutiveFailures` 與一筆 `MigrationIssue` 後呼叫 `clearLedgerTables()`，帳本表沒有列、匯入完成標記不在，失敗計數與 issue 仍在。
- **資料庫 handle**：對不存在的路徑 `openExisting` 回傳 `missing` 且目錄內沒有新檔案；對截斷的檔案回傳 `unreadable` 且行程不中止；對 0 位元組的檔案回傳 `missing` 且沒有建表，之後 `create` 成功；對 `user_version` 較高的檔案回傳 `newerSchema`；連線未關閉時複製出來的主檔與 `-wal` 開得起來且訂單數相同；`close()` 之後操作回傳 `databaseUnavailable`；關閉、把目錄改名、在原位置 `create` 之後，用同一個 repository 實例寫入的訂單在新資料庫，被改名的那一份沒有變動。
- **語法上限**：在 `.sq` 加入一個 `RETURNING` 子句時 `./gradlew :data:check` 在執行測試前失敗，還原後成功。
- **照片**：測試涵蓋：兩筆訂單共用同一張照片只有一個檔案；刪掉其中一筆後檔案仍在，兩筆都刪後檔案消失；「暫存檔已寫、列未寫」時中斷 (以注入的失敗模擬)，清理後早於門檻的暫存檔不在、資料庫沒有指向不存在檔案的列；一個寫入在放檔後、提交前時，清理不會刪掉它的檔 (以注入的暫停點模擬)；交易 T1 失去雜湊 H 的引用時，另一個交易 T2 沿用 H，兩者都完成後 H 的檔案仍在；刪掉被引用的照片檔後讀取該訂單的照片回傳帶雜湊的資料毀損錯誤；既有的雜湊檔大小不對時，`adopt` 以暫存檔取代它；要求驗證時，大小相同但內容不同的既有檔也被取代；`restore` 對雜湊不符的暫存檔回傳失敗且不動既有檔；以 50 張各 500 KB 的照片寫入時，`adopt` 的記憶體峰值不隨照片大小線性成長 (以串流讀取確認)。
- **checksum**：黃金向量的序列化、checksum、逐筆雜湊與控制總額在 Kotlin 兩種 target 與 Swift 測試目標都相同；改動任一欄位的值會改變 checksum 與對應實體的分項 checksum；`DatasetSerializationKeysTests` 在暫時於 `OrderRecord` 加一個屬性時失敗。
- **資料毀損**：金額欄位被寫入 `abc` 時，讀取該訂單的 repository 呼叫回傳資料毀損錯誤並帶出訂單編號。
- **範圍外**：App 內開啟資料庫、匯入、雙寫、Swift API。

## Risks / Trade-offs

- [以名稱參照主檔，舊資料可能有引用不存在名稱的訂單] → 這是現況，共用資料庫照樣保存；`06` 的異常掃描會記錄筆數。
- [主檔改名逐筆改寫訂單比一條 `UPDATE` 慢] → 個人帳本的訂單數以千計 (估計，`01` 的盤點會給實際筆數)，在一個交易內逐筆改寫的時間以 `repository-scenarios` 的千筆案例量測並記錄。
- [SQLDelight 是計畫標註「暫定」的選擇] → repository 介面不暴露 SQLDelight 型別，若要換資料庫函式庫，只動 `:data` 的實作。
- [照片檔與資料庫列不在同一個交易] → 依「先檔案後列、先列後刪檔」的順序、臨界區與年齡門檻處理，代價是中斷後孤兒檔最多保留 7 天。
- [臨界區讓帶照片的寫入彼此等候] → 個人帳本的寫入頻率低 (估計每分鐘數次以內，`07` 的影子期統計會給實際寫入次數)，等候時間以 `repository-scenarios` 的照片案例量測並記錄。
- [序列化自己寫而不用 JSON 函式庫] → 規則簡單 (固定鍵順序、固定跳脫)，換來兩端逐 byte 相同；黃金向量含正體中文、控制字元與 `/` 的案例。

## Migration Plan

- 本 change 合併進 feature branch 後不出 build；Phase 2 的 build (2.7.0) 在 `07` 之後。
- 回退：revert 本 change 的 PR。

## Open Questions

- (無；SQLDelight 若在 apply 時發現無法滿足需求，停下來請使用者決定是否換資料庫函式庫。)
