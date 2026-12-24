KMP 遷移第 7 個 change (Phase 2 最後一段)，在 `kmp/phase-2-shadow` 接續已合併的 `06`。PR 合併後出 2.7.0，影子期開始。

**分工**：實作者為主對話；審查者規則同 `01` tasks 開頭。畫面部分 (4.3、5.1) 審查時另依 `ios-hig-ui-ux` skill 檢查。

**待辦超過 15 項的理由**：共 20 項。2.7.0 上架後程式碼凍結，卻要處理 `08` 之後的所有回退，落地程序、每一條失敗出路與它們的中斷測試、根畫面的準備中狀態都必須在本 change 完成；Phase 2 的收尾又依 `kmp-migration-governance`「Each phase closes in a fixed order」分成三個需要使用者確認的步驟 (6.5 至 6.7)。拆開才能讓每項有獨立的驗證。

**平行組**：先寫 2.1 與 2.2，改的檔案不重疊 (前者 `shared/`，後者 `apps/ios/BuyLedger/Core/Migration/Mirroring/` 與 `State/`)，可以平行；兩者完成後先把一個訂單操作從 `OrderService` 接到 Kotlin 編譯並測過，再展開 3.x。3.x 的三個 Service 各改自己的 `Features/<Feature>/Data/`，3.1 定下寫法後 3.2 與 3.3 的 adapter 可以平行。4.2 (`Core/Migration/Alignment/`) 與 4.4 (`Core/Migration/Formula/`、`Features/Dashboard/Domain/`) 在 2.1 之後可與 3.x 平行。熱點檔 `apps/ios/BuyLedger/App/` 的組裝只在 3.3、4.1、4.3、4.4 依序改，`apps/ios/BuyLedger/Features/App/Presentation/` 只在 4.3、4.6 依序改，都由主對話改。平行的部分由主對話交給實作子代理時，子代理只改檔案，建置、測試、逐行檢查與勾選由主對話依序做。

**`[after:]` 的理由**：寫在每個 task 的 `[after:]` 之後的括號內。

**測試命名**：單元測試依 `<方法>_<情境>_<預期>`，Given／When／Then。

**提交與 PR**：開 PR 前由未參與實作的子代理以 `/code-review` 審完整 diff，動到架構時另由 `fable-arch-reviewer` 審查 (`kmp-migration-governance`「Every pull request of a phase branch is reviewed independently before it opens」)；審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；CI 與審查都通過後，合併進 `features/kmp-3.0.0` 的 PR 由主對話合併，合併進 `main` 的由使用者決定 (「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

## 1. 開工閘門

- [x] 1.1 核對前提：`06` 已 archive 並合併，`kmp/phase-2-shadow` 已併入 feature branch 目前的提交；讀 `swift-export-interop` 規格確認 Swift 呼叫 Kotlin `suspend` repository 的錯誤與取消規則，adapter 照此寫；列出 `apps/ios/BuyLedgerTests/Guards/ServiceOwnership/`、`ProjectionWriteBoundary/` 與 `DependencyConvention/` 守門測試讀取的原始碼模式，記錄本 change 可能觸發的守門；依 `kmp-migration-governance`「Every rollback target build stays installable」確認本 change 的回退目標 2.6.0 的上傳日與到期日，到期日早於影子期預計結束時，先續期並記錄 (從 `ios-v2.6.0-b<build>` 切短命分支，只改 build 號，以 `upload-testflight.sh --renew=<tag>` 重傳)；以 `01` 盤點的照片張數與總位元組估算每日比對的暫停時間與總時間。另外先決定 `06` 的審查移交的下列各項，影響設計時先更新 design 再開始 2.x：
  - **匯入期間的存檔不能等整個匯入結束**：`06` 的引擎一件工作從頭跑到尾，把寫入放進同一個佇列時，匯入、重建與比對期間的每次存檔都要等它。選擇兩個序列化點 (遷移操作的佇列，加上只管寫入許可與 primary 寫入的另一個)，或把匯入拆成取得快照前後兩段；兩種做法都要在 `LegacyLedgerExporter` 的 `begin` 之前與取得快照之後各留一個掛點，並讓引擎能回傳單一工作的結果。
  - **`.prepareLedger` 只有第一次算啟動**：現在每次都當作「還沒有畫面使用共用資料庫」，可能在使用中移開。改成引擎記住啟動準備已完成，或只留一次性的 `prepare`；`MigrationService` 另外提供等佇列清空的成員，UI 測試的 harness 不再借用 `prepare()`。
  - **問題代碼集中成一份清單**：`FindingCode` 與 `migrationStateMissing` 放進 Swift 看得到的同一份清單，以參數化測試確認每個代碼都有狀態頁的說明，再加入本 change 的新代碼。
  - **被中斷的重建怎麼計數**：`06` 以狀態檔的 `unfinishedImportCount` 計算連續中斷的匯入，五次後停止自動重試；決定重建是否共用這個次數，以及停止之後影子寫入的狀態。
  - **狀態檔不能用時的啟動判斷**：啟動判斷表沒有「狀態檔存在但讀不出來」與「不在又寫不進去」這一列。分兩種處理：推斷結果確定是 SwiftData 為主 (共用資料庫也不在) 時，不擋一般介面，只寫 SwiftData；推斷是共用資料庫為主或無法判斷時，顯示阻擋畫面，不寫任何檔案。重試一直失敗時也要有出口。阻擋原因的表同步加一列，並更新本 change 的 design 與 4.3，以及 `08` 的 design 與 2.2 寫的列數。
  - **啟動準備固定讓 App 終止時怎麼停下來**：開啟或移開共用資料庫在根畫面之前執行，這時終止就每次都進不了 App。以 `unfinishedImportCount` 的做法在開始前計次，達到上限後先不碰共用資料庫，讓使用者至少能開啟 App 或看到說明。狀態檔遺失時要先開啟共用資料庫才能重建它，這時次數沒有地方寫，要決定放在哪裡，或寫明接受這個缺口的理由。
  - **每次啟動只接受一次的請求**：現在引擎只認得 `.importLegacyStore`。改成 `MigrationRequest` 自己的屬性，不接受時留下 log；重建使用自己的請求，不受這個限制。
  - **引擎與狀態檔只有一個擁有者**：Service 組合需要同一個引擎與 `MigrationStateStore`，由 `MigrationAssembly` 建立一次後一起交出。正式程式只留這一個入口，測試取得操作的入口保留或換成新的 (`MigrationTestDevice.launch` 跟著改)。`MigrationOwnershipScanTests` 跟著改並加上 `prepareMigrationService`，列入本 change 可能觸發的守門。
  - **狀態頁的內容由引擎提供**：現在 `MigrationReporter` 在引擎之外呼叫 `SharedLedger.readAccess()`，共用資料庫沒開啟時會開啟它，繞過上面「先不碰共用資料庫」的判斷。改成引擎交出每件工作結束時的 `SharedLedgerAccess`，狀態頁只在資料庫已開啟時更新內容。同時修正一個罕見的顯示：移開只做到改名就停下 (`moveAsideUnfinished`)，或主要來源是共用資料庫而檔案不在時，狀態頁顯示「沒有記錄到問題」，應該顯示讀不到；`MigrationStatusFeatureTests` 補這兩個案例。
  - **共用資料庫打不開的原因**：Kotlin 端把錯誤轉成布林或列舉，App 沒有留下原因。決定是否帶出 `diagnosticCode`；`sharedUnavailable` 的五種成因在現場要能分辨。
  - **狀態檔寫回後再存一次的測試**：`06` 的 `restoreStateFile` 會再同步一次檔案與目錄，拿掉它沒有測試會失敗。加一個只有第一次同步失敗、並記下同步位置的替身。

  驗證：紀錄列出 commit、守門清單、2.6.0 的到期日與估算，以及移交各項的決定與理由。
- [x] 1.2 [after: 1.1] (接在開工閘門之後記錄規則的改變) 依使用者的決定 (`decisions.md` G3) 修改 `kmp-migration-governance` 的「Migration work flows through one feature branch and per-phase branches」與「Each phase starts only after its entry gate is met」：Phase 3 與 Phase 4 的 change 可以在條件成立之前先在自己的分支實作、測試與審查，條件成立之前不合併、不出 build；觀察期發現問題時，修正併進後面的分支並重跑受影響的測試。root `CLAUDE.md` 與 `README.md` 同步。驗證：`spectra validate` 通過；三份文件的說法一致。
  - spectra-exclude: kmp-migration-governance / A change of a phase is completed | 分支與 PR 的流程，由人與 GitHub 執行，App 的測試觀察不到；各 change 的 PR 即為證據
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts | 同上
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts / phase branch names | 分支名稱的對照表，和 root `README.md` 的表格一致，沒有程式讀取它
  - spectra-exclude: kmp-migration-governance / The previous pull request is still open | 分支與 PR 的流程，App 的測試觀察不到
  - spectra-exclude: kmp-migration-governance / The next change of a phase starts while the previous one is open | 同上
  - spectra-exclude: kmp-migration-governance / The next phase has an unmet entry gate | 同上
  - spectra-exclude: kmp-migration-governance / A change is developed ahead of its gate | 同上；`08` 的分支切出點與 PR 的合併時間即為證據
  - spectra-exclude: kmp-migration-governance / A fix is needed on main during the migration | 同上
  - spectra-exclude: kmp-migration-governance / Opening Phase 3 too early | 閘門由 change 的紀錄核對，App 的測試觀察不到
  - spectra-exclude: kmp-migration-governance / The shadow phase finds a problem while a later change is in development | 同上；觀察期間發現問題時才會發生
  - spectra-exclude: kmp-migration-governance / Starting Android before the iOS release change | 同上
  - spectra-exclude: kmp-migration-governance / A finding contradicts a later design | 同上
  - spectra-exclude: kmp-migration-governance / Reviewing the decisions of a change | 紀錄的內容由審查核對，App 的測試觀察不到
  - spectra-exclude: kmp-migration-governance / A decision that changes a financial formula | 由使用者決定的流程，App 的測試觀察不到
  - spectra-exclude: kmp-migration-governance / A stacked pull request is ready to merge | PR 的合併流程，App 的測試觀察不到；PR 的合併紀錄即為證據
  - spectra-exclude: kmp-migration-governance / The feature branch gained content that a pull request does not contain | 同上
  - spectra-exclude: kmp-migration-governance / No check has been reported yet | 同上
  - spectra-exclude: kmp-migration-governance / A change that leaves a behavior incomplete | 同上
  - spectra-exclude: kmp-migration-governance / A required fix rewrites a rule | 審查的流程，App 的測試觀察不到；各 change 的審查紀錄即為證據
  - spectra-exclude: kmp-migration-governance / A pull request into main is ready to merge | PR 的合併流程，App 的測試觀察不到
  - spectra-exclude: kmp-migration-governance / A second recheck still finds required fixes | 審查的流程，App 的測試觀察不到

## 2. 基礎

- [x] 2.1 [after: 1.1] (adapter 的錯誤與取消寫法依閘門確認的規則) `:bridge` 匯出訂單、開團與主檔 repository 的 Swift 可呼叫入口 (不帶泛型、結果型別、金額字串、照片以路徑，值型別沿用 `06` 放在 `:data` 的那一份)、依 design「每天比對資料與讀取結果，不符時保留差異後重建」拆開的帳本快照、checksum 與照片檢查三個入口，以及依 design「公式對照」的診斷入口 `FormulaReconciliation`；更新 `BuyLedgerShared.swift-api.txt`。驗證：`./gradlew check` 成功 (含 `checkSwiftInterface`、`checkModuleLayers`)；`SharedBridgeTests` 以暫存目錄開啟 repository 並寫讀一筆訂單，並呼叫診斷入口一次；Kotlin 測試確認對快照計算的結果和 `compute` 相同、同一個開團有兩筆提醒連結時快照兩筆都有、照片檢查期間另一個寫入可以完成；暫時讓一個 `:bridge` 的公開函式回傳 `:domain` 的型別，`checkSwiftInterface` 失敗並指出該宣告，還原後通過。
- [x] 2.2 [after: 1.1] (寫入核心依閘門定案的設計) 依 design「寫入依序處理，並以持久化序號偵測遺失」新增 `SerialWorkQueue`、`LedgerWriteCoordinator` (寫入許可 `shadow`、`holding`、`primaryOnly`，寫入佇列與第二個佇列，取快照的分界，停止) 與 `MirrorSequenceTracker`；序號檔經 `MigrationStateStore` 保存意圖、已套用、未解決的不符與啟動次數；匯入與重建的取快照改由協調者執行；依 design「Service 一律組成 mirrored，模式由引擎決定」新增 `MirroredPair`、回傳內容的比較與依賴鍵。讓 spec「Shared writes follow the order of the SwiftData writes」成立。驗證：`LedgerWriteCoordinatorTests` 以可控制完成時間的假主要來源斷言兩個並發寫入不交錯、第二個寫入的順序等於主要來源完成的順序；`holding` 期間第二個寫入不執行、恢復後依序執行；取快照的請求在尚未提交的寫入之後送出時，快照等它提交後才讀且包含它；第二個寫入永遠不返回時存檔與取快照的讀取仍然完成；停止時丟棄的寫入留下缺口。`MirrorSequenceTrackerTests` 走過寫入成功與失敗、相同、不同、不明、停止、取快照、結清與終止的所有短序列，每一步都檢查內容不同時磁碟上有疑點；把 `decisions.md` W2、W3 的每一條規則各拿掉一次，對應的測試失敗，還原後通過。

## 3. Service 組合

- [x] 3.1 [after: 2.1, 2.2] (adapter 需要 2.1 的入口，組合需要 2.2 的寫入許可) 依 design「Service 一律組成 mirrored，模式由引擎決定」與「每次寫入比對結果分類與回傳內容」改 `OrderService`：抽出 `swiftData(database:)`，在 `Features/Orders/Data/` 新增 `SharedOrderAdapter`、`OrderMirror` (操作名稱與回傳內容的攤平)、讀取探針，`liveValue` 以 `\.ledgerMirroring` 組合，`previewValue` 改為明確的 `.swiftData(database:)`。讓 spec「Writes are repeated on the shared database through the shared repositories」對訂單成立。驗證：`MirroredServiceTests` 的訂單案例 (讀取只走 primary、`shadow` 時 secondary 收到相同參數、primary 失敗不呼叫 secondary、secondary 失敗不影響回傳、回傳內容不同時記錄欄位名)；`OrderServiceTests`、`OrderServiceConcurrencyTests`、`OrderServiceResidueTests` 0 失敗。
- [x] 3.2 [after: 3.1] (沿用 3.1 定下的組合寫法) 對 `CampaignService` 做同樣的組合、讀取探針與 `previewValue` 改動。驗證：`MirroredServiceTests` 的開團案例與 `CampaignServiceTests` 0 失敗。
- [x] 3.3 [after: 3.2] (組裝根要等三個 Service 都有組合) 對 `LookupService` 做同樣的組合 (目錄連同順序一起比，adapter 不重新排序)、讀取探針與 `previewValue` 改動，並依 design「Swift 端的放置」在 `App/` 的組裝根建立寫入協調者並注入 `\.ledgerMirroring`；`CurrencyMetadataService` 不改。UI 測試的 harness 先準備資料庫、時間與外部服務的替身，組好遷移之後才組三個 Service (失敗情境包在外面)，讓 `ui-test-launch-harness` 修改後的「UI test launches isolate migration files and do not import by default」成立。驗證：`MirroredServiceTests` 的主檔案例 (含目錄順序不同時記為不符)、`LookupService` 既有測試 0 失敗；`previewValue` 改為明確的 `.swiftData(database:)` 後 snapshot 測試 0 失敗且沒有更新參考圖；幣別刷新只寫 SwiftData 的測試；`Guards` 目錄全部 0 失敗 (若需調整守門條件，紀錄寫明原意圖與新條件)。

## 4. 比對、重建、落地與對照

- [x] 4.1 [after: 3.3] (比對要用三個 Service 的讀取探針) 依 design「每天比對資料與讀取結果，不符時保留差異後重建」與「影子期統計與狀態頁」實作比對 (放行後與每次回到前景的每日比對、啟動時有疑點、寫入結果不同或不明、手動；存檔只等 SwiftData 的列快照與讀取探針；照片不同的訂單才重讀一次) 與重建 (同一件工作的後半段；差異、次數與 `shadowRebuildPending` 在同一個交易寫入後才清空並匯入；SwiftData 沒有訂單而共用資料庫有時不重建)、統計更新。讓 spec「Divergence is detected per write and by a daily checksum comparison」、「A mismatch rebuilds the shared database from SwiftData」、「Shadow period statistics are kept across rebuilds」，以及 `legacy-store-import` 修改後的「The import starts only when its preconditions hold」與「An interrupted import starts over and stops retrying after repeated failures」成立。驗證：單元測試涵蓋 design 分類表的六格與只有讀取探針不同時不重建、記不下差異時不重建、同一天回到前景不重複比對、跨日回到前景會比對 (時間與曆法注入)、冷啟動放行後會比對一次、連續中斷 5 次後停止自動執行、注入少做一步的 secondary 後記錄差異的編號與欄位名並重建、讀取少一筆時記 `shadowReadMismatch`、落地過的裝置重建時就地清空且統計保留、沒有多出移開的目錄、清空之後與匯入提交之前各終止一次再啟動都會重新匯入、共用資料庫少一個照片檔時重建會補上、SwiftData 為空而共用資料庫有訂單時不重建並記 `legacyStoreEmpty` (沒有完成標記時也不重建)；端到端：V19 測試 store 匯入後經 `mirrored` Service 執行 `repository-scenarios` 的操作，最後兩邊相同；在模擬器與實機量測存檔等待的時間與總時間並記錄 (實機量測要先取得使用者同意在 iPhone 12 安裝)，等待超過 1 秒時先 `/spectra-ingest`。另量測共用資料庫單筆寫入的時間 (不含照片與含 4 張照片各一次)：`05` 讓每次提交都等內容寫進儲存裝置，這項代價只在模擬器與電腦上量過。
  - 模擬器的量測結果在 `decisions.md` I7，實機 (iPhone 12) 在 V4。
- [x] 4.2 [after: 2.1] (讀共用資料庫快照與照片路徑需要 2.1 的入口) 依 design「回退落地程序」落地步驟的第 4、5 步實作補照片 (從 SwiftData 找雜湊相符的位元組，經 `PhotoStore.restore` 補回，記 `photoFileRestored` 或 `photoFileMissing`) 與 `ReverseAlignment` (開始前檢查護欄、以逐筆雜湊找差異、以共用資料庫為準新增、更新、刪除、照片以外的差異在一次 `write` 內先新增與更新、最後刪除，刪除前記 `alignmentRemoved`，照片只重寫雜湊清單不同且檔案齊全的訂單、每次 `write` 最多 50 筆、可重跑)。驗證：單元測試涵蓋多一筆訂單、少一筆主檔、照片不同三種差異對齊後兩邊驗證模式 checksum 相同，被刪的主檔留下一筆不含名稱的 `alignmentRemoved`；沒有完成標記的共用資料庫，以及訂單 0 筆而 SwiftData 不為 0 的共用資料庫，都回傳拒絕且 `BuyLedgerDatabaseProtocol` 的 `write` 次數為 0；缺少與內容毀損的照片檔都從 SwiftData 補回，SwiftData 也沒有時不動那筆訂單的照片並繼續處理其他差異；處理到一半終止後重跑只寫剩下的差異；合併訂單的新舊兩邊在同一次 `write` 內；1,000 筆訂單的照片對齊在記憶體中只持有一批 (以每次 `write` 的筆數斷言)。
  - 審查後的修正：訂單只有部分照片找不到時，其餘的照片照常寫回，一張都找不到時才不動它的照片 (`decisions.md` R1)。
- [x] 4.3 [after: 4.1, 4.2] (落地完成後進入影子期，需要 4.1 的比對；對齊需要 4.2) 依 design「回退落地程序」與「根畫面的準備中與阻擋狀態」實作啟動判斷 (`LaunchFacts` 與 `LaunchDecision`)、落地流程 (清掉沒完成的備份、空間、次數與預定名稱、`landing-` 冷備份與沿用、補照片、對齊、驗證、狀態檔改回、收尾)、「以這台裝置上的舊資料繼續」(經 `06` 的 `moveAside`，先寫狀態檔) 與 `RootFeature` 的遷移閘門狀態 (`ready`、`preparing`、`blocked` 與各原因的動作) 及畫面，字串加入 `zh-Hant` 與 `en`。讓 spec「A device that returns to SwiftData as primary first aligns SwiftData to the shared database」、「A SwiftData build does not import over a missing shared primary store」、「A launch that cannot use the shared database still has an exit」，以及修改後的「The primary-store marker is kept outside the shared database」、「Migration operations run one at a time through a migration engine」、「Degraded launch blocks the normal interface」(`persistence-failure-recovery`) 與「One setting controls both locking and authentication」(`app-lock`) 成立。驗證：單元測試涵蓋啟動判斷表的九列 (`LaunchDecision` 以參數化逐列測試)、會改變磁碟的決定在同一次啟動最多執行一次 (補寫永遠失敗時仍會放行)、除了 `newerState` 每一種阻擋原因都有動作、帶著舊原因的動作被丟棄、`sharedUnavailable` 的五種成因下 SwiftData 的 checksum 不變且沒有新增檔案、落地成功、驗證兩次仍不同時狀態不變並阻擋、第二次失敗與照片無法補回時才出現「以舊資料繼續」、確認後才移開並匯入、較高的 `schemaVersion` 不寫任何檔；`RootFeatureTests` 涵蓋 `.task` 只在 `ready` 後送出、App 鎖啟用時改變主要來源的動作先要求解鎖；snapshot 涵蓋準備中與每一種阻擋原因的淺色與深色。
- [x] 4.4 [after: 2.1] (診斷入口在 2.1 加入) 依 design「公式對照」實作逐筆對照 (`Core/Migration/Formula/`) 與每個有訂單月份的總覽統計探針 (`Features/Dashboard/Domain/` 旁)，接進每日比對與手動對照，更新 `formulaCheckCount`、`formulaMismatchCount`、`formulaLastCheckAt`。讓 spec「Formula reconciliation compares both formula implementations on the device data」成立。驗證：以含多幣別、合併訂單與比例費用的測試資料執行，兩邊每筆每項、每月每項相同；注入錯誤的 Kotlin 結果時記錄 `formulaMismatch` 且不含金額。
- [x] 4.5 [after: 4.3, 4.4] (摘要內容包含比對、落地與公式對照的結果) 依 design「遠端摘要」加入比對與落地摘要的記錄。讓 spec「Shadow comparison reports carry no personal content」成立。驗證：注入的假 recorder 斷言欄位只有規定的鍵、內容不含識別碼與姓名；落地摘要帶新增與刪除筆數。
- [x] 4.6 [after: 4.3] (要在完整的落地流程上才能逐步中斷，也改同一組根畫面檔案) 依 design「SwiftData 沒有訂單而共用資料庫有時由使用者決定」實作啟動檢查與兩個選項，並為整條流程寫中斷測試 `MigrationInterruptionTests`：以注入的中斷點在 Implementation Contract「落地的每兩步之間中斷後重啟」、「移開被中斷後不會清空 SwiftData」、「SwiftData 沒有訂單」列出的每個位置終止，再以同一組檔案重新啟動引擎。讓 spec「An empty SwiftData store does not erase the shared database」成立，並讓「A device that returns to SwiftData as primary first aligns SwiftData to the shared database」的中斷情境成立。驗證：每個中斷點各一個測試，0 失敗；每個測試都斷言最後的狀態檔內容、兩邊訂單數、SwiftData 的 checksum、移開的目錄數與 `landing-` 冷備份數；變異驗證：暫時把 `moveAside` 改成先搬檔後寫狀態檔，對應測試失敗，還原後通過；snapshot 涵蓋選擇畫面的淺色與深色。

## 5. 狀態頁

- [x] 5.1 [after: 4.5, 4.6] (狀態頁顯示 4.x 產生的所有統計) 依 design「影子期統計與狀態頁」與「公式對照」在狀態頁加入影子期與公式對照區段、「立即比對」與「立即對照」(只送請求)，字串加入 `zh-Hant` 與 `en`。讓 spec「The status screen shows the shadow period」，以及修改後的「The settings screen offers a migration status screen」與「Migration issues are shown without personal content」成立。驗證：`MigrationStatusFeatureTests` 涵蓋顯示、立即比對、連按兩次只多排一次、最近一次落地有刪除時顯示筆數與冷備份目錄；snapshot (淺色與深色)；以 mobilebuildmcp UI automation 在 iPhone 17 模擬器新增一筆訂單後回到狀態頁，寫入次數加 1 (截圖紀錄)。

## 6. 文件、驗收、合併與 2.7.0

- [x] 6.1 [after: 5.1] (文件描述完成後的結構與規則) 更新 `apps/ios/README.md` (影子期的運作、狀態頁、落地程序、每一種阻擋畫面的意義與各選項的後果)、`.claude/rules/ios-data-migration.md` 與 `.claude/rules/ios-data-layer.md` (遷移的規則放前者，Service 的寫法放後者；硬規則：遷移期間三個資料庫 Service 的 `liveValue` 一律是 `mirrored`，模式只向引擎查詢；新增寫入操作時 Kotlin repository、`repository-scenarios`、adapter 與讀取探針必須同一個 PR 補上；`CurrencyMetadataService` 不鏡像；沒有匯入完成標記的共用資料庫一律視為不在，不得落地或對齊；改變主要來源的步驟一律先寫狀態檔)。驗證：主對話內容審查。
  - **只還原 BuyLedger 的步驟**：`06` 沒有在實機驗證，README 只寫整機還原。草稿在提交 `e7b73b86` 的 `apps/ios/README.md`「4. 還原」。開工前或 2.7.0 發佈前請使用者決定要不要在開發用的 iPhone 12 演練 (會換成開發版並清空 App 的資料)；同意並通過後才寫回 README，不做時維持現況。
- [x] 6.2 [after: 6.1] (驗收在文件完成後的最終狀態上跑) 主對話跑全部 iOS 單元測試 (含 `Guards`) 與 `cd shared && ./gradlew check`，再跑 `RootNavigationLaunchUITests` 與 `DataMigrationStatusUITests`。驗證：全部 0 失敗且執行數大於 0。
- [x] 6.3 [after: 6.2] (審查完成且測試通過的 diff) 審查 (分工見本檔開頭)，重點是使用者操作不受 secondary 影響、寫入順序與序號、重建期間不遺失寫入、沒有任何情況以空的一邊清空另一邊、每兩步之間中斷後的結果、每一種阻擋畫面都有出口 (2.7.0 上架後補不了，逐列走一遍啟動判斷表)。驗證：審查結果與取捨寫進紀錄。
- [x] 6.4 [after: 6.3] (審查修正後的最終 diff) 依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：紀錄逐列寫明結論。
- [x] 6.5 [after: 6.4] (版號要與實作在同一個 PR) 先查 Maven Central 有沒有 Kotlin 2.5.10 以上的正式版：有就依 `shared/README.md`「升級 Kotlin」另開 PR 升級並移除 KT-90382 的修正，沒有就在紀錄寫明查詢日期；依 design「Phase 2 依固定順序收尾」改版號 (`MARKETING_VERSION` 2.7.0、build 號為最大的 build tag 加 1，先 `git fetch --tags`)，審查通過後直接提交、推送並開 PR (`kmp/phase-2-shadow` → `features/kmp-3.0.0`)。feature branch 這段期間有新的提交時先併入本分支；CI 與審查都通過後由主對話合併，再刪除 `kmp/phase-2-shadow`。驗證：PR 的 CI 全部通過並合併；`git branch -r` 不再有 `origin/kmp/phase-2-shadow` 開頭的分支。
- [x] 6.6 [after: 6.5] (build 只能從已合併的 feature branch 出) 使用者先完成 Finder 本機備份 (依 `apps/ios/README.md` 的步驟，回報備份日期)，再從 `features/kmp-3.0.0` 以 `apps/ios/scripts/upload-testflight.sh` 上傳、標 `ios-v2.7.0-b<build>`，並把 2.7.0 的上傳日與到期日 (上傳日加 90 天) 寫進 `apps/ios/README.md` 的遷移小節與紀錄。驗證：腳本以 0 結束；tag 存在；README 寫有到期日。
- [x] 6.7 [after: 6.6] (archive 要等使用者在實機確認) 使用者在實機確認狀態頁顯示匯入完成與影子期開始日期 (使用者回報)；不通過時修正走 `kmp/phase-2-fix-<m>`，版號維持 2.7.0、只加 build 號，回到 6.6。通過後以自 feature branch 切出的短命分支 archive 本 change，經自己的 PR 合併。驗證：使用者的確認紀錄；archive 的 PR 已合併。
  - 使用者已確認 (`decisions.md` V7)。使用者決定把封存放進 PR #38，合併後由 `08` 勾選。
