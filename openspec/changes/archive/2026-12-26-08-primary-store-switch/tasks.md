KMP 遷移第 8 個 change，Phase 3 唯一的 change。合併後出 2.8.0。

**分工**：預設由主對話實作；平行組改的檔案不重疊時可以交給實作子代理，建置、測試與提交由主對話依序執行。審查者規則同 `01` tasks 開頭，參與實作的子代理不算審查者。本 change 改變資料流程，審查加派一次架構審查 (`fable-arch-reviewer`) 專看回退路徑。畫面部分 (2.9、3.1) 審查時另依 `ios-hig-ui-ux` skill 檢查。

**待辦超過 15 項的理由**：Phase 3 是唯一改變主要來源的階段，切換、寫回、對齊與兩個方向的失敗處置各有獨立的驗證；收尾又依 `kmp-migration-governance`「Each phase closes in a fixed order」分成需要使用者確認的步驟 (4.7 至 4.9)。

**開發順序**：2.1 至 3.1 完成之前，`PrimaryLedgerStore` 維持 `.swiftData`，App 的行為與 2.7.0 相同；3.2 才改為 `.shared`。

**平行組**：依序做完 1.1、2.1 與 2.2 之後，各組改的檔案不重疊：

| 組 | 任務 | 檔案 |
| --- | --- | --- |
| 甲 | 2.3 → 2.6 → 2.7 → 2.8 → 2.9 → 2.10 | `Core/Migration/` 的 `State`、`Launch`、`Engine`、`Alignment`、`Backup`、`Comparison`、`Service`、`Ledger`，`App/Migration/`，`Features/App/Presentation/` |
| 乙 | 2.4 | `Core/Migration/Mirroring/`、三個 `…Mirror.swift`、`SharedLookupAdapter.swift`、`SharedLedgerError.swift` |
| 丙 | 2.5 | `Core/Currency/` |
| 丁 | 3.3 | `SharedOrderAdapter.swift`、`CanonicalDecimal.swift`、效能測試、`BuyLedger.xctestplan`、`ci.yml`、`shared/data/` 的測試 |
| 戊 | 3.1 | `Features/Settings/Presentation/MigrationStatus/` |
| 己 | 3.2 | `App/Testing/`、`BuyLedgerUITests/` |

`Localizable.xcstrings`、`MigrationAssembly.swift`、`MigrationReport.swift` 與 `MigrationOwnershipScanTests.swift` 只由甲組修改，其他組把需要的字串與欄位交給甲組。

**`[after:]` 的理由**：寫在每個 task 的 `[after:]` 之後的括號內。

**測試命名**：單元測試依 `<方法>_<情境>_<預期>`，Given／When／Then。

**提交與 PR**：開 PR 前由未參與實作的子代理以 `/code-review` 審完整 diff，動到架構時另由 `fable-arch-reviewer` 審查 (`kmp-migration-governance`「Every pull request of a phase branch is reviewed independently before it opens」)；審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；合併條件都成立後 (包含 Phase 3 的進場條件)，合併進 `features/kmp-3.0.0` 的 PR 由主對話合併，合併進 `main` 的由使用者決定 (「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

## 1. 開工

- [x] 1.1 依 `kmp-migration-governance`「A change is developed ahead of its gate」確認 `07` 的 PR 已開、CI 通過，再自 `kmp/phase-2-shadow` 的頂端切出 `kmp/phase-3-primary-switch`。`07` 之後的修正都要併入這個分支、同步本 change 中同名需求的複本，並重跑受影響的測試。驗證：`git merge-base --is-ancestor` 確認分支包含 `07` 的 PR 最後一個提交；`spectra validate 08-primary-store-switch` 通過。

## 2. 切換、寫回與失敗處置

- [x] 2.1 [after: 1.1] (進入點與持久層是之後所有 task 的熱點，先改完) 依 design「持久層由 App 進入點建立並注入」移除 `PersistenceContainer.bootstrap` 的 `static let` 容器，由 `BuyLedgerApp` 建立 `LaunchPersistence` (SwiftData 的 bootstrap 結果與檔案位置) 並注入 `BuyLedgerDatabaseKey`、引擎與 `AppLaunchConfigurator`；沒有注入時直接失敗，不另開容器。驗證：新增 `LaunchPersistenceTests` 涵蓋開得起來、打不開、UI 測試 harness 只準備一次；`PersistenceRecoveryTests`、`SchemaMigrationTests`、`PersistenceFailureFeatureTests`、`RootFeatureTests`、`RootFeatureLaunchBlockTests`、`BLUITestHarnessMigrationTests` 0 失敗。讓 `persistence-failure-recovery` 修改後的「A single production container is resolved once per process」成立。
- [x] 2.2 [after: 2.1] (Swift 端的切換、對齊與幣別都要呼叫它) 在共用模組提供切換後需要的入口：`SharedPrimaryJournal` (記錄切換並清除未完成的落地紀錄、記錄切換後的比對與預定的冷備份名稱、結束對齊並記下照片找不到的訂單) 與 `CurrencyLedger` (讀取與整批取代幣別快取)；沒有匯入完成標記時不記錄切換。不改 `shared/data/src/commonMain/sqldelight/`。驗證：`SharedPrimaryJournalTest`、`CurrencyLedgerTest`、Swift 的 `SharedLedgerBridgeTests` 與 `SharedLedgerStatusTests` 0 失敗；`:bridge:checkSwiftInterface` 通過。
- [x] 2.3 [after: 2.2] (與 2.4 改的檔案不重疊，可以平行) 依 design「切換程序在根畫面前完成並有明確的重試規則」強化 `MigrationStateStore`：新增選填的 `lastSwitchAttemptSourceChecksum`；寫入失敗又無法還原時視為讀不到狀態檔；有 `pendingMoveAside` 時不記錄切換；共用資料庫為主要來源時，沒有落地時間就不排定移開。驗證：`MigrationStateStoreUpdateTests`、`MigrationStateStoreReadTests`、`MigrationStateStoreEstablishTests` 涵蓋還原失敗後讀到新內容與舊內容各一次、沒有新欄位的檔案、兩種拒絕。
- [x] 2.4 [after: 2.2] (與 2.3 改的檔案不重疊，可以平行) 依 design「反向寫回經引擎依序處理，照片以路徑交給共用資料庫」讓 `LedgerWriteCoordinator` 保存寫入方向，`MirroredPair` 與三個 Service 的讀寫都依方向選擇主要來源；共用資料庫已提交而結果讀不懂時回報失敗、標記為未確認並要求比對。讓 spec「Writes are written back to SwiftData after the switch」成立，並讓 `shadow-dual-write` 修改後的「Writes are repeated on the shared database through the shared repositories」、「Shared writes follow the order of the SwiftData writes」限定在 SwiftData 為主要來源的期間。驗證：`LedgerWriteCoordinatorTests`、`MirroredPairTests`、`OrderMirrorTests`、`CampaignMirrorTests`、`LookupMirrorTests`、`SharedLookupAdapterTests` 與 `MirroredRepositoryScenarioTests` 以兩個方向執行，0 失敗；讓 `campaign-calendar-reminder` 修改後的「Campaign-to-event link with timestamp is stored apart from the campaign」成立 (切換後重新啟動，兩邊都讀得到提醒)；切換後新增含兩張照片的訂單、以 `saveOrder` 插入帶照片的新訂單，SwiftData 都有相同照片；改狀態後 SwiftData 照片不變。
- [x] 2.5 [after: 2.4] (依 2.4 保存的方向選擇資料來源) 依 design「幣別快取在切換時複製，之後由 Swift 維護」新增 `SharedCurrencyCache`，`CurrencyMetadataService` 每次呼叫依方向選擇資料來源；複製時 SwiftData 的快取是空的或共用快取較新就不寫。驗證：`SharedCurrencyCacheTests`、`CurrencyMetadataServiceTests` 兩個方向 0 失敗。讓 `persistence-error-contract` 修改後的「Currency metadata preserves cache and API error categories」成立。
- [x] 2.6 [after: 2.3, 2.4, 2.5] (切換要用狀態檔、寫入方向與幣別快取的複製) 依 design「切換程序在根畫面前完成並有明確的重試規則」實作獨立的 `SwitchProcedure`，尚未接上啟動流程。讓 spec「The switch happens only when both stores match」與 `legacy-store-import` 修改後的「The import starts only when its preconditions hold」成立。驗證：`PrimarySwitchTests` 涵蓋相同時切換、不同時重建後切換、重建後仍不同時中止、只有讀取或合計不同時中止而不重建、空間不足、來源 checksum 沒變時不重建、裝置時間倒退、全新裝置 0 筆；`SwitchInterruptionTests` 在 Implementation Contract「切換的每兩步之間中斷後重啟」列出的每個位置終止再重啟，含留有上一次 `primarySwitchedAt` 的再切換；`MigrationSwitchSummaryTests` 0 失敗。
- [x] 2.7 [after: 2.6] (把 2.6 接上啟動流程) 依 design「主要來源由 build 常數與遷移狀態共同決定」加入 `PrimaryLedgerStore` 與啟動判斷表的八列，切換在 `07` 的準備中畫面執行，寫入方向在一般介面出現之前設定一次。讓 spec「The primary store is fixed by a build constant」成立。驗證：`LaunchDecisionTests` 八列各一個測試，並保留常數為 `.swiftData` 的全部既有測試；沒有完成標記時不補寫且 SwiftData 不變；有未完成的落地紀錄時先標記為未確認；`LaunchPreparationTests`、`SharedStoreUnavailableTests`、`UnconfirmedSwitchRecordTests`、`MigrationModeTests`、`RootFeatureLaunchBlockTests`、`RootFeatureTests` (切換完成前一般介面的 `.task` 沒有送出) 0 失敗。
- [x] 2.8 [after: 2.7] (對齊由啟動後的引擎執行) 依 design「切換後的不符以 `07` 的對齊處理，不動共用資料庫」實作 `AlignmentProcedure` 並接到引擎的 `.compareStores`。讓 spec「A mismatch after the switch aligns SwiftData to the shared database」成立。驗證：`SharedPrimaryAlignmentTests` 涵蓋注入一次寫回失敗後對齊 (`alignment-` 冷備份存在、原始冷備份未改動、兩邊相同、寫回恢復)、照片檔由 SwiftData 補回、照片兩邊都沒有時不寫冷備份且列出訂單編號、共用資料庫 0 筆時拒絕且 SwiftData 的 `write` 次數為 0、共用資料庫讀不出來時停止寫回；`SharedPrimaryAlignmentInterruptionTests` 在冷備份之後、對齊寫到一半、驗證之前各終止一次再啟動；`SharedPrimaryWriteBackTests` 確認寫回之前終止後，重啟立刻對齊；`shadow-dual-write` 修改後的「A mismatch rebuilds the shared database from SwiftData」、「Divergence is detected per write and by a daily checksum comparison」與 `legacy-store-import` 修改後的「An interrupted import starts over and stops retrying after repeated failures」在切換後不清空、不重建 (情境「A mismatch after the switch」、「A missing completion marker after the switch」)。
- [x] 2.9 [after: 2.8] (失敗處置要停用 2.4、2.8 的寫回與對齊) 依 design「共用資料庫打不開時擋住一般介面」與「切換後 SwiftData 打不開時不擋介面」調整 `07` 的阻擋畫面與處置 (文字加入 `zh-Hant` 與 `en`)。讓 spec「A shared database that cannot be opened blocks the normal interface」、「SwiftData that cannot be opened after the switch does not block the interface」與 `persistence-failure-recovery`「Degraded launch blocks the normal interface」(修改後) 成立。驗證：截斷檔案、檔案不在、沒有完成標記都顯示阻擋畫面且不讀 SwiftData 的內容，檔案不在時沒有建立新檔，確認後才移開；`SharedPrimaryRecoveryTests` 在 Implementation Contract「失敗處置」列出的五個位置各終止一次再重啟，最後都完成切換且 SwiftData 的 checksum 不變；兩邊都打不開時依 design 的順序可以走完；`LegacyStoreUnavailableTests` 確認一般介面照常、記憶體容器沒有被寫入；`PrimarySwitchTests` 與 `EmptyLegacyStoreTests` 確認毀損的共用資料庫只在 SwiftData 有訂單，或共用資料庫沒有訂單時移開；讓 `shadow-dual-write` 修改後的「A launch that cannot use the shared database still has an exit」與 `legacy-store-import` 修改後的「The shared database is cleared or moved aside only through one entry point」成立；`SnapshotLaunchBlockTests` 涵蓋新文字 (淺色與深色)。
- [x] 2.10 [after: 2.9] (回退與再升級要在完整的切換、寫回與對齊上驗證) 依 design「Phase 3 期間共用資料庫 schema 不升版」寫 `RollbackUpgradeTests`：切換後寫入並遺失一次寫回 → 以 2.7.0 的組合落地 → 在 2.7.0 寫入一筆並遺失它的重做 → 以 2.8.0 啟動，資料完整；落地中斷 → 2.8.0 → 2.7.0 會自動落地並寫新的冷備份。守門測試補上帳本的持久化列舉，與 2.7.0 相同。讓 spec「The previous build can always read the data」與 `schema-migration-plan`「The SwiftData schema stays frozen at V19 during the shared-database migration」(修改後) 成立。驗證：`RollbackUpgradeTests`、`PersistedValueShapeTests`、`SchemaShapeGuardTests` 與 Kotlin 的 `RawValueEnumTest` 0 失敗；`git diff --stat` 比對 2.7.0 的 tag (還沒有 tag 時為 `07` 的最終提交)，`shared/data/src/commonMain/sqldelight` 沒有差異。
  - spectra-exclude: schema-migration-plan / A new field is requested before the write-back stops | 規劃時的決定，沒有程式執行它；實際的形狀由 `SchemaShapeGuardTests` 與 `PersistedValueShapeTests` 檢查

## 3. 狀態頁、測試基礎與照片讀取

- [x] 3.1 [after: 2.9] (狀態頁要顯示 2.9 的回退可用性) 狀態頁加入主要來源、切換時間、寫回狀態、最近一次對齊 (有刪除時加上筆數與冷備份目錄)、無法補回照片的訂單編號與回退是否可用 (寫明只能裝回 2.7.0)，字串加入 `zh-Hant` 與 `en`。讓 spec「The status screen shows the primary store and the rollback path」與 `telemetry-transparency` 修改後的「Shadow comparison reports carry no personal content」成立。驗證：`MigrationStatusFeatureTests` 涵蓋切換後、SwiftData 打不開、對齊有刪除、照片無法補回、切換中止五種狀態；`SnapshotMigrationStatusTests` (淺色與深色)；摘要的測試確認不含編號與名稱。
- [x] 3.2 [after: 2.10, 3.1] (改常數之後，整個 App 都以共用資料庫執行) 把 `PrimaryLedgerStore` 改為 `.shared`，依 design「UI 測試以建置的主要來源執行」改 `BLUITestHarness` 與 `-BLUITestMigration` (`switched`、`notSwitched`、`disabled`)。讓 spec「UI test launches isolate migration files and use the primary store of the build」成立。驗證：`BLUITestHarnessMigrationTests`、`BLUITestConfigurationTests` 與 `BLUITestSeedSwitchTests` (每一種測試種子都能切換而且兩邊相同) 0 失敗；`DataMigrationStatusUITests`、`RootNavigationLaunchUITests`、`BLUITestConfigurationUITests` 0 失敗。
- [x] 3.3 [after: 2.8] (整批讀取與對齊都接好才能量測) 讓 spec「Order collection reads exclude photo bytes」(`order-photo-attachments` 修改後) 對共用資料庫成立，並依 design 量測 `fetchOrders` 與對齊的效能。驗證：刪掉照片檔之後整批讀取仍成功而且照片清單是空的；`OrderServicePropertiesToFetchTests` 0 失敗；以正式資料盤點筆數兩倍、且至少 1,000 筆訂單的合成資料，在最佳化建置下量測，`fetchOrders` 經橋接的時間不超過 SwiftData 的兩倍，對齊的記憶體高峰與時間寫進紀錄 (超過門檻時先 `/spectra-ingest`)；效能測試不列入預設的測試計畫與 CI。

## 4. 驗收、文件與 2.8.0

- [x] 4.1 [after: 3.2, 3.3] (實測要在全部功能完成後) UI automation 在 iPhone 17 模擬器以 2.7.0 狀態的資料啟動，確認準備中畫面之後訂單、開團、主檔與照片都顯示正確、狀態頁顯示已切換；再依 design「以 2.7.0 的 tag 演練回退與再升級」完成六個步驟 (還沒有 tag 時以 `07` 的最終提交演練，合併前以 tag 重做)。驗證：每一步的截圖、兩個 store 的訂單數與最後一筆編號、狀態檔的 `primaryStore`、`landing-` 冷備份的目錄名都寫進紀錄；任一步資料不同時停止出 build。
  - spectra-exclude: primary-store-switch / Rehearsing with the frozen build | 要安裝由 2.7.0 的 tag 建出的 App，單元測試只能以目前的程式碼模擬 (`RollbackUpgradeTests`)；由本 task 的演練紀錄確認
- [x] 4.2 [after: 4.1] (文件描述完成後的結構與規則) 更新 `apps/ios/README.md` (主要來源、反向寫回、回退與再升級的步驟、切換後只能裝回 2.7.0 與原因、2.7.0 的到期日與續期方式、以 2.7.0 的 tag 演練的步驟)、`apps/ios/CLAUDE.md` (刪除「過渡例外」中 `PersistenceContainer.bootstrap` 一條；硬規則：主要來源只由 build 常數與遷移狀態決定；沒有匯入完成標記的共用資料庫不得當成主要來源；每次出 build 之前以 2.7.0 的 tag 演練回退；寫回停止前兩邊都不新增持久化列舉的 case 或值的格式；切換後不得清空、移開或重建共用資料庫)、`.claude/rules/` 的 `ios-data-layer.md`、`ios-data-migration.md`、`ios-navigation.md`、`ios-ui-tests.md`、`ios-firebase-privacy.md`，以及 `shared/CLAUDE.md` 與 `shared/README.md`。驗證：主對話內容審查。
- [x] 4.3 [after: 4.2] (驗收在文件完成後的最終狀態上跑) 主對話跑全部 iOS 單元測試與 snapshot 測試、`cd shared && ./gradlew check`，以及受影響的 UI 測試 (iPhone 17)：`DataMigrationStatusUITests`、`RootNavigationLaunchUITests`、`BLUITestConfigurationUITests`、`OrderDetailUITests`、`DashboardLaunchLoadingUITests`、`PhotoViewerUITests`，以及 `OptionPickerCurrencyUITests` 的 `testSearch_設定頁正體中文輸入代碼_只保留新台幣列`。任一項因資料來源不同而失敗時，才加跑同一功能的其他類別。驗證：全部 0 失敗且執行數大於 0。
- [x] 4.4 [after: 4.3] (審查完成且測試通過的 diff) 審查 (分工見本檔開頭，含架構審查)，重點是回退與再升級、切換失敗時的行為、每兩步之間中斷後的結果、對齊的批次與護欄、切換後主要來源不會被清空。4.1 的演練之後若審查改了程式碼，重做演練再繼續。驗證：審查結果與取捨寫進紀錄。
- [x] 4.5 [after: 4.4] (審查修正後的最終 diff) 依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：紀錄逐列寫明結論。
- [x] 4.6 [after: 4.5] (合併前才需要成立，實作與審查不必等) 核對 Phase 3 進場條件 (`kmp-migration-governance`「Each phase starts only after its entry gate is met」)：`07` 已 archive 並合併進 `features/kmp-3.0.0` (以 `git log` 確認 archive 的 PR 已合併)；使用者回報 2.7.0 狀態頁的影子期統計 (開始日期、天數、比對次數、不符次數、佇列遺失次數、最近一次比對的時間與結果、公式對照結果) 與每個操作的日期，確認 2.7.0 已走完一輪完整代購 (開團、接單、對帳)，並涵蓋新增與更換照片、修改訂單、改狀態、合併與刪除訂單，最後一個操作之後的比對兩邊相同、每次比對都零不符或每個不符都有記錄的原因與修正 (出現不符或遺漏寫入時，那個操作依 `decisions.md` 的 G5 重做一次)，並以 Crashlytics 的比對摘要交叉確認不符的日期；依「Every rollback target build stays installable」記錄 2.7.0 的上傳日與到期日，到期日早於 Phase 3 加 Phase 4 的預計結束時，依 design「回退目標 2.7.0 的到期與續期」續期。2.7.0 出過修正版時，以新的 tag 重做 4.1 的演練。驗證：紀錄逐項寫明數字與來源 (使用者回報或 Crashlytics) 與 2.7.0 的到期日，任一項不成立則不合併。
  - spectra-exclude: kmp-migration-governance / A change of a phase is completed | 分支、PR 與閘門的流程，由人與 GitHub 執行，App 的測試觀察不到；PR 與本 change 的紀錄即為證據
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts | 同上
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts / phase branch names | 分支名稱的對照表，沒有程式讀取它
  - spectra-exclude: kmp-migration-governance / The previous pull request is still open | 同上
  - spectra-exclude: kmp-migration-governance / The next change of a phase starts while the previous one is open | 同上
  - spectra-exclude: kmp-migration-governance / The next phase has an unmet entry gate | 同上
  - spectra-exclude: kmp-migration-governance / A change is developed ahead of its gate | 同上
  - spectra-exclude: kmp-migration-governance / A fix is needed on main during the migration | 同上
  - spectra-exclude: kmp-migration-governance / Opening Phase 3 too early | 同上
  - spectra-exclude: kmp-migration-governance / The shadow phase covers every listed operation within a few days | 同上
  - spectra-exclude: kmp-migration-governance / The shadow phase finds a problem while a later change is in development | 同上
  - spectra-exclude: kmp-migration-governance / Starting Android before the iOS release change | 同上
  - spectra-exclude: kmp-migration-governance / A finding contradicts a later design | 同上
- [x] 4.7 [after: 4.6] (版號要與實作在同一個 PR) 依 design「Phase 3 依固定順序收尾」改版號 2.8.0、build 號為最大的 build tag 加 1 (先 `git fetch --tags`)，審查通過後直接提交、推送並開 PR (`kmp/phase-3-primary-switch` → `features/kmp-3.0.0`)，由主對話合併，合併後刪除 phase branch。驗證：PR 的 CI 全部通過並合併。
- [x] 4.8 [after: 4.7] (build 只能從已合併的 feature branch 出) 從 `features/kmp-3.0.0` 以 `apps/ios/scripts/upload-testflight.sh` 上傳、標 `ios-v2.8.0-b<build>`；使用者安裝之前先完成 Finder 本機備份並回報日期，記錄 2.8.0 的上傳日與到期日；依 design「回退目標 2.7.0 的到期與續期」，使用者安裝 2.8.0 之前在 App Store Connect 把 2.6.0 以下仍可安裝的 build 設為過期 (由使用者操作或明確授權後執行；設為過期後不能復原，先確認 2.7.0 仍可安裝)，並從 `apps/ios/README.md` 的回退 build 表移除 2.6.0 那一列。驗證：腳本以 0 結束；tag 存在；TestFlight 的 build 清單上 2.7.0 可安裝、2.6.0 以下為過期 (紀錄 build 號)。
  - spectra-exclude: primary-store-switch / An older build after the switch | App Store Connect 上的操作，App 的測試觀察不到；由本 task 的紀錄確認
- [x] 4.9 [after: 4.8] (archive 要等使用者在實機確認) 使用者在實機確認資料與 2.7.0 相同、狀態頁顯示已切換 (使用者回報)；使用者再做一次 Finder 本機備份，主對話依 `apps/ios/README.md` 的取檔步驟從備份取出 `BuyLedger-shared/` (含 `OrderPhotos/`)、`BuyLedger-migration-state.json`、`BuyLedger-migration-sequence.json` 與 `MigrationBackups/original-*`，依 README 複製一份再檢查共用資料庫，不改動取出的檔案。不通過時修正走 `kmp/phase-3-fix-<m>`，只加 build 號，重做 4.1 的演練後回到 4.8。通過後以自 feature branch 切出的短命分支 archive 本 change，經自己的 PR 合併。驗證：使用者的確認紀錄；備份內的檔案清單、共用資料庫複本的 `integrity_check` 為 `ok`、訂單筆數與狀態頁相同、狀態檔的 `primaryStore` 為 `shared`；archive 的 PR 已合併。
