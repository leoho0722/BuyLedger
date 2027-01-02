KMP 遷移第 5 個 change (Phase 2 第一段)。本 change 不接進 App、不出 build。

**分工**：實作者為主對話；審查者規則同 `01` tasks 開頭。

**平行組**：組 A (3.1，改 `shared/data/src/*/kotlin/.../photo/`)、組 B (4.1，改 `shared/data/src/*/kotlin/.../checksum/` 與 `shared/fixtures/dataset/`)、組 C (5.2，改 `shared/domain/`) 改的檔案不重疊，可以平行；4.2、5.1 改 `apps/ios/BuyLedgerTests/Parity/` 與 `apps/ios/BuyLedgerTests/Guards/`，依序在 4.1 之後；熱點檔 `shared/gradle/libs.versions.toml`、`shared/settings.gradle.kts` 與 `shared/build-logic/` 只在 2.1 改；`shared/data/src/commonMain/sqldelight/` 只在 2.2 改。

**`[after:]` 的理由**：寫在每個 task 的 `[after:]` 之後的括號內。

**提交與 PR**：開 PR 前由未參與實作的子代理以 `/code-review` 審完整 diff，動到架構時另由 `fable-arch-reviewer` 審查 (`kmp-migration-governance`「Every pull request of a phase branch is reviewed independently before it opens」)；審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；CI 與審查都通過後，合併進 `features/kmp-3.0.0` 的 PR 由主對話合併，合併進 `main` 的由使用者決定 (「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

## 1. 開工閘門

- [x] 1.1 核對 Phase 2 進場條件 (`kmp-migration-governance`「Each phase starts only after its entry gate is met」)：Phase 1 的 `02`、`03`、`04` 已 archive，2.6.0 已上 TestFlight 並記下它的上傳日期與到期日 (`kmp-migration-governance`「Every rollback target build stays installable」)；`03` 的結果表已寫明 `binaryTransfer` 的結論 (以檔案路徑傳遞可行，並有 500 KB 照片的傳遞時間)，結論若為不可行先 `/spectra-ingest` 本 change 的 design「照片以檔案路徑進出並在臨界區內處理」；`01` 已把訂單與開團讀取的第二排序鍵 (`id` 升冪、位元組序) 改進 Swift (以 `OrderService`、`CampaignService` 的測試確認)；`01` 盤點紀錄中會影響資料庫結構的發現 (`Decimal` 欄位的實際儲存型別、重複編號、照片張數與單張最大位元組) 已逐項對照本 change 的 design，不一致時先 `/spectra-ingest`。之後自 feature branch 切出 `kmp/phase-2-shadow`。驗證：紀錄列出閘門每項的證據、2.6.0 的到期日與 `git branch --show-current`。

## 2. 模組與 schema

- [x] 2.1 [after: 1.1] (閘門通過後才切出工作分支) 依 design「schema 版本與遷移」建立 `:data` 模組 (依賴 `:core-model`、`:domain`，符合 `02` 的模組分層表與 `checkModuleLayers`)，version catalog 加 SQLDelight 2.x、各平台驅動與 `kotlinx-io` (版本以 Context7 查最新穩定版)，外掛放進 `build-logic` 的 classpath、`:data` 以 id 套用，設定 `verifyMigrations`、`schemaOutputDirectory` 與明確的 `sqlite-3-30-dialect` (先以 Context7 確認當時的清單仍以它為不高於 3.32 的最新一個)，不設 `deriveSchemaFromMigrations`；`build-logic` 加 `checkSchemaSnapshots` (快照恰好涵蓋每個版本，附單元測試) 並納入 `check`；`:bridge` 以 `implementation` 依賴 `:data`，不設 `HIDDEN` (`09` 起 Swift 要實作 `:data` 的寫回介面；公開 API 沒有提到的宣告本來就不匯出)，直接依賴的第三方套件仍設 `HIDDEN`；`build-logic` 的 `checkModuleLayers` 加一張第三方函式庫的歸屬表 (Koin 只在 `:bridge`，SQLDelight 與驅動只在 `:data`)，並加單元測試；CI 的 `shared-ios-tests` 加入 `linkDebugTestIosArm64`，讓 SQLite 驅動在實機架構的連結問題在 PR 就出現；`:data` 套用 `buyledger.parity-fixtures` (`repository-scenarios` 與 `dataset/` 的對應在產生檔案的 5.1、4.1 才加入，否則檢查會因為沒有檔案而失敗)，並依 design「寫入語意以 repository-scenarios fixture 鎖定」擴充外掛 (驗證與讀取分開、內嵌與主題清單分開、可指定 `shared/fixtures/dataset/`) 與 `:parity-support` 的可暫停版本；`:bridge` 註冊的 `Clock` 依 design「資料表與欄位」捨去到整毫秒。讓 spec「The shared database schema evolves only through verified migrations」的建置設定成立。驗證：`./gradlew :data:tasks --all` 列出遷移驗證任務；以只有一張暫時資料表的 `.sq` 逐一試四種錯誤：暫時的 `1.sqm` 引用不存在的欄位、`.sq` 用一個 `RETURNING` 子句 (這兩種在測試前失敗)、`.sq` 加欄位而不寫遷移、有 `1.sqm` 而沒有 `2.db`，`./gradlew :data:check` 每次都失敗，還原後成功；`checkModuleLayers` 與 `checkSwiftInterface` 通過 (介面摘要不變)；`ParityFixturesTest` 涵蓋「讀取的模組不影響剛好一個驗證模組的檢查」與「`dataset/` 有未登記的檔案時失敗」；註冊的 `Clock` 有測試確認 `now()` 沒有毫秒以下的部分。
  - spectra-exclude: shared-ledger-database / A broken migration | 由建置工具擋下，已手動試驗，見紀錄 2.1
  - spectra-exclude: shared-ledger-database / A schema change without a migration | 由建置工具擋下，已手動試驗，見紀錄 2.1
  - spectra-exclude: shared-ledger-database / A query uses newer syntax | 由建置工具擋下，已手動試驗，見紀錄 2.1
- [x] 2.2 [after: 2.1] (需要 2.1 建立的模組與 SQLDelight 設定) 依 design「資料表與欄位」與「遷移狀態表是鍵值表，清空只清帳本」在 `.sq` 寫資料表與查詢 (訂單與開團的清單查詢帶第二排序鍵)、資料列與值型別的對映、`MigrationMeta` 鍵值存取與 `clearLedgerTables()` (只開放給 `:migration` 的 opt-in)，提交第一版快照 `1.db`；依 design「資料庫由可關閉重開的 handle 擁有」寫 `DriverFactory` (各平台的子類別，外鍵與 WAL 開啟，另提供讀 `user_version` 的探測連線) 與 `DatabaseHandle` (`openExisting`、`create`、`close`、`quickCheck`)，資料存取一律經 handle 取得連線。讓 spec「The shared database represents every ledger record without loss」、「Orders reference reference data by name」、「Migration state is kept in key-value tables that survive clearing the ledger」與「One handle owns the database connection and can be closed and reopened」成立。驗證：Kotlin 測試把 `04` 的 `order-mutation` fixture 中每筆訂單寫入後讀回逐欄相等；引用不存在類別的訂單可寫入；刪除訂單後子資料表沒有殘留；金額為 `abc` 時回傳帶訂單編號的資料毀損錯誤；design 的 Implementation Contract「數值邊界」兩項成立；訂單與開團的查詢順序等於 `LedgerReadOrder` 與開團同一規則的排序結果；寫入失敗計數、完成標記與一筆 issue 後清空，帳本表為空、完成標記不在、失敗計數與 issue 仍在；design 的 Implementation Contract「資料庫 handle」列出的每個情境以真實檔案在 iOS 模擬器 target 執行 (關閉、改名、重建後的寫入落在新檔這一項用同一個資料存取實例)；`:data` 沒有刪除資料庫檔案的公開函式 (以介面摘要確認)；兩種 target 0 失敗。

## 3. 照片

- [x] 3.1 [after: 2.2] (需要 `OrderPhoto` 表與交易) 依 design「照片以檔案路徑進出並在臨界區內處理」實作串流 `sha256` (`expect`／`actual`)、`PhotoInput`／`PhotoFile` (`PhotoRef` 沿用 `:core-model` 的型別)、`PhotoStore` (`adopt` 暫存檔、既有檔大小或雜湊不符時取代、`restore` 補檔、原子搬移、臨界區、交易後再確認引用才刪檔、開啟時的清理與年齡門檻、匯入進行中不清理、缺檔回傳資料毀損)，失敗與暫停以測試傳入的寫入步驟模擬，不在正式程式留注入點，時間經注入的 `Clock`。讓 spec「Order photos are stored once per content hash」與「Reading a photo whose file is missing fails without partial results」成立。驗證：`sha256` 對 `abc` 輸出 `ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad`；design 的 Implementation Contract「照片」列出的每個情境測試在兩種 target 0 失敗；變異驗證：暫時拿掉刪檔前的引用再確認，「另一個交易沿用」的測試失敗，還原後通過。

## 4. checksum

- [x] 4.1 [after: 2.2] (需要資料表才能從資料庫讀出資料集) 依 design「資料集 checksum 的正規化序列化」實作 Kotlin 序列化 (實體鍵表、跳脫規則、捨去到整毫秒)、整體與分項 checksum、逐筆雜湊、控制總額、照片的日常與驗證模式，以及對照 SQLDelight 資料表欄位的鍵集合守門；建立 `shared/fixtures/dataset/` 的黃金向量 (空資料集、只有主檔、含照片雜湊的訂單、含正體中文名稱、含 tab 與 `/` 的備註、同一組資料以不同插入順序、兩種幣別的控制總額)，以依規格另外寫的腳本產生 (不進 repo)，主對話逐行檢查序列化內容符合規格後提交；`ParityFixtures` 加入 `dataset/` 的對應。讓 spec「The dataset checksum is the SHA-256 of a canonical serialization」、「The checksum computation reports per-record hashes and control totals」、「Photo hashes are checked against files in a daily mode and recomputed in a verification mode」與「Every implementation reproduces the golden vectors」的 Kotlin 部分成立。驗證：向量測試在兩種 target 0 失敗；改一筆訂單的金額只改變整體、訂單分項 checksum 與該列的逐筆雜湊；改照片檔的內容 (大小不變) 時驗證模式回報資料毀損、日常模式不回報；兩筆訂單的照片檔不在時一次回報兩筆，且其餘紀錄的逐筆雜湊仍有值。
  - spectra-exclude: ledger-dataset-checksum / A note with a tab and a slash / entity key table | 欄位對照表，由兩端的鍵集合守門測試與黃金向量逐欄驗證
- [x] 4.2 [after: 4.1] (需要 4.1 審定後的向量) Swift 測試目標：在 `apps/ios/BuyLedgerTests/Parity/` 以 Swift 實作同一套序列化 (直接讀 SwiftData record，時間經 `01` 的捨去轉換)，新增 `LedgerDatasetChecksumTests` 對每個黃金向量比對序列化、checksum、逐筆雜湊與控制總額；新增 `apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift`，比對序列化的鍵集合等於 9 個 record 與內嵌值的儲存屬性 (`CurrencyMetadataRecord` 與商品項目的 `id` 以排除清單標明理由)。讓 spec「Serialized keys match the stored attributes」與「Every implementation reproduces the golden vectors」的 Swift 部分成立。驗證：兩個測試 0 失敗；變異驗證：暫時在 `OrderRecord` 加一個屬性，`DatasetSerializationKeysTests` 失敗並指出屬性名，還原後 `shasum` 一致。

## 5. repository 與寫入語意

- [x] 5.1 [after: 4.2] (快照要用 4.2 驗證過的 Swift 序列化，格式不再變動) Swift 端：依 design「寫入語意以 repository-scenarios fixture 鎖定」在 `apps/ios/BuyLedgerTests/Parity/` 加入 `repository-scenarios` 的錄製與比對 (記憶體 SwiftData、依序呼叫 Service 閉包、每個操作錄下回傳內容、以 4.2 的序列化產生資料集快照)。先讀三個 Service 列出每個操作與錯誤分支 (含 `saveOrder`、`saveOrders` 的插入分支)，再寫案例 (每個操作至少一個成功案例，加上 design 列出的邊界，含同日期的訂單與開團；名稱排序案例只用 ASCII 名稱)。驗證：錄製後產生 JSON；比對模式 0 失敗；變異驗證：暫時讓 `CampaignService.removeCampaign` 不清訂單的開團名稱，對應案例失敗，還原後 `shasum` 一致。
- [x] 5.2 [after: 2.2] (`:data` 建立後 `:domain` 的規則才有呼叫端可驗證；`:domain` 依序) 把 `Features/Lookups/Domain/` 的寫入規則與 `Features/Orders/Domain/OrderStatusRules` 搬到 `:domain`，以 Swift 對應測試 (`apps/ios/BuyLedgerTests/Features/Lookups/` 與 Orders 的規則測試) 的案例改寫成 Kotlin 測試。驗證：Kotlin 規則測試在兩種 target 0 失敗，案例數不少於對應 Swift 測試的案例數 (逐檔列出對照)。
- [x] 5.3 [after: 3.1, 4.1, 5.1, 5.2] (需要照片存放、Kotlin 序列化、錄好的情境與搬好的規則) 依 design「repository 逐一對應 Swift Service」實作 `OrderRepository` 與 `CampaignRepository` (含照片的 `PhotoInput`／`PhotoFile`、主檔連帶更新)，接上 `repository-scenarios` 中這兩個 Service 的案例 (照片以暫存檔路徑傳入)。讓 spec「Repository writes match the Swift services」對這兩個 repository 成立。驗證：相關案例在兩種 target 0 失敗，回傳內容逐項相等；變異驗證：暫時讓 Kotlin 移除開團時不清訂單的開團名稱，對應案例失敗並指出第一個不同的紀錄；暫時拿掉訂單查詢的第二排序鍵，同日期案例失敗，還原後通過。
- [x] 5.4 [after: 5.3] (同一組 repository 檔案與 fixture，依序) 實作 `LookupRepository` (`fetchCatalog` 以注入的 `NameCollator` 排序，Android host 測試用 `NaturalAsciiCollator`，iOS 模擬器測試用 `04` 的 `LocalizedStandardNameCollator`；以名稱比對與計數經 `nameKey`) 與只有三個資料原語的 `CurrencyMetadataRepository`，接上其餘案例。驗證：`repository-scenarios` 全部案例在兩種 target 0 失敗，執行案例數等於 fixture 案例總數；付款方式名稱為「が」的 NFC 寫法、訂單內為 NFD 寫法時，`countOrders` 與改名的連帶更新都算得到那筆訂單；`CurrencyMetadataRepository` 的單元測試涵蓋整批取代與讀最後更新時間；千筆訂單的主檔改名案例與照片案例的執行時間寫進紀錄。

## 6. 文件、驗收與合併

- [x] 6.1 [after: 4.2, 5.4] (文件描述完成後的結構與規則) 更新 `shared/README.md` (`:data` 結構、資料表一覽、`MigrationMeta` 的鍵清單、照片與 checksum 規則的摘要並指向規格) 與 `shared/CLAUDE.md` (硬規則：schema 變更同時改 `.sq`、新增 `.sqm` 並提交新版本的快照，已散佈的版本不改寫快照；複製或搬移資料庫檔時 `-wal`、`-shm` 一起處理；`.sq`、`.sqm` 只用 SQLite 3.32 以前的語法，dialect 不高於 `sqlite-3-30-dialect`，原生 `PRAGMA` 只寫在 `DatabaseHandle`；資料庫連線只由 `DatabaseHandle` 擁有，repository 不保存驅動，`create` 只給 `:migration`；金額欄位一律 TEXT 正規化字串；repository 不暴露 SQLDelight 型別；照片只以檔案路徑跨邊界；`MigrationMeta` 只用已列出的鍵；`:data` 不提供刪除資料庫檔案的操作；寫入語意或序列化改動須同 PR 重錄 `repository-scenarios` 或黃金向量)；`shared/fixtures/parity/README.md` 加入新主題；root `CLAUDE.md`「KMP 遷移期間」的合併條件依 `kmp-migration-governance`「Decisions made on the user's behalf are recorded for later review」(MODIFIED) 補上複查何時結束、可併入要先合併的 PR 的分支，並在檢查檔案樹的指令前加 `git fetch origin`。驗證：主對話內容審查。
  - spectra-exclude: kmp-migration-governance / Reviewing the decisions of a change | 開發流程規則，沒有可執行的程式；四個欄位由審查逐項核對
  - spectra-exclude: kmp-migration-governance / A decision that changes a financial formula | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A stacked pull request is ready to merge | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / The feature branch gained content that a pull request does not contain | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / No check has been reported yet | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A change that leaves a behavior incomplete | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A required fix rewrites a rule | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A pull request into main is ready to merge | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A second recheck still finds required fixes | 開發流程規則，沒有可執行的程式
- [x] 6.2 [after: 6.1] (驗收在文件完成後的最終狀態上跑) 主對話跑 `cd shared && ./gradlew check` 與 iOS 的 `ParityFixtureTests`、`LedgerDatasetChecksumTests`、`DatasetSerializationKeysTests`、`TestSuiteIntegrityTests`。驗證：全部 0 失敗且執行數大於 0。
- [x] 6.3 [after: 6.2] (審查完成且測試通過的 diff) 審查 (分工見 `01` tasks 開頭)，範圍為本 change 全部 diff，重點是每個 repository 操作與 Swift Service 的分支與回傳內容是否一一對應、照片臨界區的中斷與並行安全、handle 關閉後沒有人仍持有舊連線、序列化鍵表與規格一致。驗證：審查結果與取捨寫進紀錄。
- [x] 6.4 [after: 6.3] (審查修正後的最終 diff) 依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：紀錄逐列寫明結論。
- [x] 6.5 [after: 6.4] (提交前的最後一步) 審查通過後直接提交、archive、推送並開 PR (`kmp/phase-2-shadow` → `features/kmp-3.0.0`)，由主對話合併；phase branch 保留給 `06`。本 change 不出 build，不適用 `kmp-migration-governance`「Each phase closes in a fixed order」。驗證：PR 的 CI 全部通過並合併。
  - 結果：PR #32 的 Shared Tests (Android host、iOS simulator) 與 iOS Unit Tests 都通過，UI Regression 依條件略過；2026-12-23 由主對話合併，合併提交 `80ece4d5`，合併前後的檔案樹相同。

## 紀錄

代選的決定寫在 `decisions.md`，這裡只記驗證結果。

- **1.1 (2026-12-23)**：前提都成立，`git branch --show-current` 是 `kmp/phase-2-shadow`，切自 `38b5bbe2`。
  - `01` 至 `04` 都在 `openspec/changes/archive/`，最後的收尾 PR #31 已合併。
  - 2.6.0 (423) 於 2026-12-23 上傳 TestFlight，tag 是 `ios-v2.6.0-b423`，到期日 2027-03-23；使用者已在手機上確認沒有問題，沒有回退。
  - `binaryTransfer`：以路徑交接 500 KB 檔案，寫檔、讀取與雜湊共約 1 毫秒 (`shared/README.md`「Swift Export 互通實測」)，照片以路徑進出可行。
  - 第二排序鍵：`OrderService` 與 `CampaignService` 的查詢都有 `SortDescriptor(\.id, comparator: .lexical)`，測試是 `fetchOrders_日期相同_依編號排列` 與 `fetchCampaigns_開團日期相同_依編號排列`。
  - 盤點結果和 design 對照：金額存成 SQLite 數值，不影響共用資料庫 (匯入以 App 讀到的值為準)；沒有重複的編號與名稱；照片 0 張。盤點的是開發機的測試資料，正式資料要在 `06` 開工前以另一台手機的備份再盤點。
- **2.1 (2026-12-23)**：`./gradlew check` 通過，含 `verifyCommonMainLedgerDatabaseMigration`、`checkSchemaSnapshots`、`checkModuleLayers`、`checkParityFixtures` 與 `checkSwiftInterface`；`linkDebugTestIosArm64` 成功，介面摘要沒有變化。
  - 版本：SQLDelight 2.4.1、dialect `sqlite-3-30-dialect`、`kotlinx-io` 0.9.3。
  - 四種錯誤在正式的資料表上各試一次，`./gradlew :data:check` 都失敗，還原後通過：遷移引用不存在的欄位 (`No column found with name missingColumn`)、`RETURNING` (產生程式碼時失敗)、加欄位不寫遷移 (`columns[LedgerOrder.trialColumn] - ADDED`)、有 `1.sqm` 沒有 `2.db` (`第 2 版沒有快照 2.db`)。前兩種在測試執行之前就失敗。
- **2.2、3.1 (2026-12-23)**：`:data` 在 Android host 63 個、iOS 模擬器 64 個測試，0 失敗；先寫的測試在空的實作下全部失敗 (2.2 為 36 個，3.1 為 20 個)。
  - 變異共 38 項。第一輪有 3 項沒有測試失敗：訂單與開團查詢拿掉第二排序鍵 (索引剛好給出相同的順序，測試改為先刪掉索引)、開啟後不查詢 (補上「版本正確但缺少訂單的資料表」)；補上後都會失敗。
  - 另有 1 項是多餘的檢查：使用照片前檢查雜湊的格式，拿掉也不改變任何結果，所以刪掉；刪除檔案之前的同一個檢查保留，拿掉它會刪到整個暫存目錄。
  - `:data` 的公開函式沒有刪除資料庫檔案的操作；`create` 與 `clearLedgerTables` 要標註 `@LedgerLifecycleApi` 才能呼叫。
  - 照片以 64 KB 的緩衝區分段讀取，不會整張放進記憶體；以大於緩衝區的檔案驗證雜湊。
- **4.1 (2026-12-23)**：`./gradlew check` 通過；`:data` 在 Android host 75 個、iOS 模擬器 76 個測試，0 失敗，兩種 target 都重現 9 個黃金向量。先寫的測試在空的實作下有 10 個失敗，如預期。
  - 變異 30 項。第一輪有 1 項沒有測試失敗：照片的順序相反。向量中那筆訂單的照片剛好左右對稱，改成不對稱後就會失敗。
  - 向量涵蓋名稱依 UTF-8 而不是 UTF-16 排序、同一個字的兩種 Unicode 寫法不轉換、U+0001 到 U+001F 跳脫而 U+007F 與 U+2028 不跳脫、1970 年以前的時間；U+0000 資料庫不接受，不在向量內。
- **5.2 (2026-12-23)**：`./gradlew check` 通過；`:domain` 在 Android host 67 個、iOS 模擬器 68 個測試，0 失敗。
  - 案例數和 Swift 測試對照：費用項目 22 個搬了 22 個 (另加 3 個)、訂單來源設定 14 個搬了 14 個 (另加 6 個)、改名 9 個搬了 9 個 (另加 2 個)、訂單狀態 20 個搬了 20 個。主檔清單 11 個搬了 4 個，其餘 7 個測的是 `replaceItems`，沒有搬 (理由見 `decisions.md` 的 L1)。
  - 另加的案例多半是同一個名稱的兩種 Unicode 寫法。
  - 變異 28 項全部有測試失敗。
  - 草稿由 `sonnet-xhigh-implementer` 子代理撰寫，主對話逐行檢查、補 2 個測試並執行全部驗證；這個子代理不能擔任本 change 的審查者。
- **4.2 (2026-12-23)**：`LedgerDatasetChecksumTests`、`DatasetSerializationKeysTests`、`ParityInputRulesTests`、`ParityFixtureTests` 與 `ParityFixtureLibraryTests` 共 30 個測試，0 失敗。以錄製模式讓 Swift 寫出全部 9 個向量，和獨立腳本的檔案逐位元組相同。
  - 向量改了兩處並重新產生，Kotlin 的兩種 target 重跑後仍 0 失敗：`-1` 毫秒改成 `-1000`，訂單成本改成 15 位有效數字，17 位的數字移到商品單價 (理由見 `decisions.md` 的 C4)。
  - 錄製時 U+007F 也寫成跳脫；既有的對照檔都沒有這個字元，內容不變。
  - 變異：`OrderRecord` 加一個屬性時，失敗訊息列出 `probeAttribute`；序列化少寫費用的 `rounding` 時，內嵌值的測試失敗。還原後 `shasum` 一致。
- **5.1 (2026-12-23)**：`shared/fixtures/parity/repository-scenarios.json` 有 55 個案例、26 種操作，每一種都有成功案例；主對話逐案核對錄下的內容。比對模式與相關測試共 40 個，0 失敗。
  - 訂單 10 個、開團 9 個、主檔名稱 9 個、付款方式 8 個、費用項目 11 個、訂單來源 8 個；包含編號衝突、插入分支、照片沿用與新增混合、每一種違反規則與沒有寫入的情況。
  - 變異：`CampaignService.removeCampaign` 不清訂單的開團名稱時，`removing a campaign` 失敗，指出 `A0001` 的 `campaignNames`；還原後 `shasum` 一致。
  - `fetchReminderLinks` 回傳字典，順序沒有意義，錄製時依開團編號排序；改到的訂單依編號排序，理由相同。
- **5.3、5.4 (2026-12-23)**：`./gradlew check` 通過；`:data` 在 Android host 95 個、iOS 模擬器 96 個測試，0 失敗；`repository-scenarios` 的 55 個案例在兩種 target 全部執行並相同。`:domain` 為 74 個與 75 個，0 失敗。
  - 兩個 task 一起提交：對照檔的主題要能處理全部 26 種操作才編譯得過，分開提交時中間的版本無法通過檢查。
  - 每個案例另外檢查照片目錄 (含暫存目錄) 剛好只有訂單引用的檔案。
  - 指定的變異：移除開團時不清訂單的開團名稱，`removing a campaign` 失敗並指出 `A0001`；訂單查詢拿掉第二排序鍵並停用索引，`orders sharing a date` 失敗 (索引會剛好給出相同的順序，所以要一起停用)。
  - 變異共 76 項。第一輪有 1 項沒有測試失敗：同一筆訂單有兩筆只差 Unicode 寫法的費用時重複回傳，補上測試後會失敗。
  - 付款方式存成「が」的一種寫法、訂單存成另一種時，計數與改名都包含那筆訂單。
  - 執行時間 (資料庫在磁碟上，測試版的程式，量一次)：1,000 筆訂單的類別改名，Android host 0.30 秒、iOS 模擬器 0.74 秒；付款方式編輯 0.23 秒、0.88 秒；沒有訂單使用的名稱 0.01 秒以內。新增含 4 張 500 KB 照片的訂單 0.02 秒、0.03 秒，讀回照片路徑 2 毫秒以內。之後提交改為等內容寫進儲存裝置，重新量測的數字在 6.3 的第一次複查。
- **6.1 (2026-12-23)**：更新 `shared/README.md`、`shared/CLAUDE.md`、`shared/fixtures/parity/README.md`、root 與 iOS 的 `README.md`、root `CLAUDE.md` 的合併條件，以及 `.claude/rules/` 的 `ios-data-layer.md`、`ios-unit-tests.md`。
  - `shared/README.md`「修改資料表」的步驟以暫時的資料表與遷移檔走過一次：沒有快照時失敗，產生快照後通過，第 1 版的快照沒有改變；試驗的檔案已移除。
- **6.3 審查 (2026-12-23)**：審查 `38b5bbe2..fb41e96e`，共 29 項發現，沒有被推翻的；必修 4 項，建議 25 項。
  - 審查者：4 個 `opus-xhigh-reviewer` 分別看資料庫與照片、repository、iOS 測試與對照檔、建置與文件；`fable-arch-reviewer` 看架構；另外 4 個 `opus-xhigh-reviewer` 逐項驗證。都沒有參與實作。審查者環境裡的 `/code-review` 沒有回傳報告，由審查者自己逐檔審查。
  - 必修，都已修正：
    - 提交還沒寫進儲存裝置就刪照片，斷電後訂單會指向不存在的照片 (`decisions.md` 的 F5)。
    - 11 個跨檔的 extension 違反 iOS 規範：情境與比對用的型別改成一個型別一個檔案。
    - 巢狀型別的成員另開 extension 分區，改成寫在型別本體。
    - `decisions.md` 有四項缺少證據或替代做法，已補上。
  - 建議中改了程式的：開啟失敗時關閉探測用的連線；交出的暫存檔必須在暫存目錄 (F6)；提交後的清理不影響結果 (F7)；清理改成獨立的操作 (F2)；讀不懂的費用項目可以刪除 (E2)；改寫的引用用已存的寫法 (E7)；CI 加上遷移驗證與快照檢查 (B3)；對照檔的檢查涵蓋所有層級 (B4)；補上缺少的測試與一個對照案例。
  - 建議中只改文件的：編號與名稱唯一是比 SwiftData 嚴格的規則 (S4)、同一批重複的新編號 (E10)、函式庫歸屬檢查的範圍 (B2)，以及 `README.md` 與 proposal 過時的描述。
  - 留給後續 change 的 6 項已寫進暫存的 `06`、`07`、`09`，Android 的提交設定由 `14` 在模擬器驗證；升級失敗和檔案毀損分成兩種結果寫進 `shared/README.md`「修改資料表」。
  - Swift 測試的檔案重整由 `sonnet-xhigh-implementer` 子代理進行，主對話逐行檢查；其餘修正由主對話撰寫。
- **6.3 第一次複查 (2026-12-23)**：複查審查後的修正 `fb41e96e..e6b8c413`，共 10 項發現，沒有被推翻的；必修 3 項，建議 7 項，全部處理。
  - 複查者：2 個 `opus-xhigh-reviewer` 分別看共用模組與文件、iOS 測試，另外 2 個逐項驗證。都沒有參與實作與修正。iOS 測試的檔案重整確認只有搬移，加上新增的一個案例。
  - 必修，都已修正：
    - 一次寫入多張照片時，後面的暫存檔位置不對，要等前面的照片搬動後才發現；改成動到任何檔案之前先確認全部的路徑。
    - `decisions.md` 的 S2 寫成 App 允許開團同名，和 `campaign-management` 規格相反；改寫理由，並在暫存的 `11` 加上搬移重名檢查的提醒。
    - F5 引用的耗時是加上提交同步之前量的；重新量測。
  - 建議：對照檔搬到另一個目錄時不再誤報同名，列出檔案的部分也有測試 (B4)；照片目錄以斜線結尾時仍認得暫存檔 (iOS 才會發生)；規格寫明開團與訂單來源的設定照送出的內容保存 (E7)；補上改名遇到毀損訂單的情境與測試 (E2)；補一個情境標記；調整三個 Swift 檔案的排版。
  - 重錄 `repository-scenarios`：Swift 的 13 個測試通過，只多了「updating a missing fee item into one with another calculation」一個案例，共 56 個；其他對照檔的 `shasum` 沒有改變。
  - 變異：審查的修正 24 項、複查的修正 7 項。最後只有「使用中的照片也當成沒有用到」沒有測試失敗，因為使用中的暫存檔這時已經搬走，拿掉也不改變結果；其餘都有測試失敗。
  - 執行時間 (每次提交都等內容寫進儲存裝置，量兩次，取較慢的一次)：1,000 筆訂單的類別改名，Android host 0.25 秒、iOS 模擬器 0.86 秒；付款方式編輯 0.32 秒、1.00 秒；沒有訂單使用的名稱約 0.01 秒；新增含 4 張 500 KB 照片的訂單 0.05 秒、0.03 秒；讀回照片路徑 3 毫秒以內；200 次小筆寫入 0.50 秒、0.27 秒。
- **6.3 第二次複查 (2026-12-23)**：複查第一次複查後的修正 `e6b8c413..9caa004f`，共 4 項發現，沒有必修項目，審查到此結束。
  - 複查者：2 個 `opus-xhigh-reviewer` 分別看程式與測試、文件與規格，另外 2 個逐項驗證。都沒有參與實作與修正。
  - 已改：E2 與 F5 的數字寫得更精確，E7 寫明訂單來源設定的範圍，proposal 補上開團名稱是唯一鍵的例外。這些都不是程式、規格或規則，不需要再複查。
  - 留給 `06`：`shared-ledger-database` 規格有兩句話要寫清楚 (訂單來源設定照送出的寫法保存的範圍、開團同名只是資料表不限制)；`LedgerDatasetChecksum` 與 `DatasetSerializationKeysTests` 有 5 處巢狀 closure 要改成多行，兩個參數的 closure 要具名。行為都正確，只是文字與排版。
- **6.2 (2026-12-23)**：在審查修正後的程式 (`9caa004f`) 上執行，0 失敗。
  - `./gradlew check :data:verifySqlDelightMigration :data:checkSchemaSnapshots` 通過。測試數 (Android host／iOS 模擬器)：`:core-model` 51／51、`:domain` 74／75、`:data` 109／112、`:bridge` 4／5。
  - iOS 共 45 個測試：`ParityFixtureTests` 13、`ParityFixtureLibraryTests` 8、`ParityInputRulesTests` 7、`TestSuiteIntegrityTests` 6、`SharedBridgeInterfaceTests` 6、`DatasetSerializationKeysTests` 2、`SharedBridgeTests` 2、`LedgerDatasetChecksumTests` 1。
- **6.4 (2026-12-23)**：對照 `38b5bbe2..9caa004f` 的全部檔案逐列檢查。
  - 新的硬規則、gotcha、慣例：有影響，已同步。資料庫、照片與 checksum 的規則在 `shared/CLAUDE.md`；改 Service 時重錄對照檔的規則在 `.claude/rules/ios-data-layer.md`；`Parity/` 的範圍在 `.claude/rules/ios-unit-tests.md`；合併條件在 root `CLAUDE.md`。
  - 技術棧、外部服務、API key 或環境設定：有影響，已同步。`shared/README.md` 說明 `:data` 以 SQLDelight 存取資料庫，各套件的版本在 `libs.versions.toml`；沒有新的外部服務與金鑰。
  - 目錄結構、模組、build／test 指令：有影響，已同步。root、`apps/ios/` 與 `shared/` 的 `README.md`，以及 `shared/fixtures/` 兩個目錄的 `README.md`。
  - 讓既有描述失效的行為改變：App 的行為沒有改變；兩次複查的修正沒有讓其他描述過時。
