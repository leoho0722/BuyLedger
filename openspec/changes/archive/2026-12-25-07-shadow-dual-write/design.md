## Context

- KMP 遷移第 7 個 change，Phase 2 最後一段，在 `kmp/phase-2-shadow` 接續已合併的 `06`；本 change 的 PR 合併後 Phase 2 的開發結束，出 2.7.0，影子期從使用者安裝 2.7.0 開始計算。
- `05` 提供 Kotlin repository (逐一對應 Swift Service 的操作、錯誤與回傳內容)，`repository-scenarios` fixture 已證明兩端在測試資料上寫出與回傳相同結果；資料集 checksum 輸出整體、各實體、逐筆雜湊與依幣別的控制總額，照片有日常與驗證兩種模式。`MigrationMeta` 是鍵值表，影子期用到的鍵已在 `05` 列出。
- `06` 提供匯入 (以快照為準)、`LedgerReset` (清空或移開)、遷移狀態檔 `BuyLedger-migration-state.json`、`MigrationEngine` (單一背景工作依序執行請求)、冷備份 (原始一份加最新兩份)、`MigrationIssue`、狀態頁與遠端摘要。
- iOS 現況 (2026-12-22 讀碼與 `.claude/rules/ios-data-layer.md`)：
  - `OrderService`、`CampaignService`、`LookupService` 是 TCA 依賴 struct，每個操作是一個 `async throws(...)` 閉包，`liveValue` 以唯一的 `BuyLedgerDatabase` 建立；Feature 只經 `@Dependency` 使用它們。`LookupService` 的寫入回傳同一筆交易結尾讀出的完整目錄，目錄以 `LookupNameOrdering` 排序。
  - 訂單編號等識別碼由呼叫端 (Feature) 產生後傳入 Service，Service 本身對同樣的參數寫出同樣的結果。`CurrencyMetadataService.refreshIfStale` 例外：它讀時間、判斷過期、發 HTTP 再寫入。
  - 根畫面 `RootView` 依序判斷 PersistenceFailure、`RootLaunchFeature` 的關卡 (`preparing`、`ready`) 與一般介面；一般介面的 `.task` 同時觸發開團與主檔載入 (`RootFeature`)；App 鎖畫面在一般介面之內。
  - `apps/ios/BuyLedgerTests/Guards/` 有讀原始碼的守門測試 (`ServiceOwnership`、`ProjectionWriteBoundary` 等)，約束 Service 與寫入邊界的寫法。
- `01` 的治理規格：2.7.0 的收尾依「Each phase closes in a fixed order」；本 change 依賴的回退目標 2.6.0 要記錄上傳日與到期日 (「Every rollback target build stays installable」)；Phase 4 的閘門要求公式對照零不符，對照由本 change 實作 (`04` 已放寬 Non-Goal)。
- 架構審查 (2026-12-22) 與本 change 有關的項目：回退時 SwiftData 落後會被清掉重建 (C1)、回退後再升級時的標記協定 (C2)、清空入口 (C3)、匯入到雙寫之間的空窗 (I2)、主要來源由依賴第一次求值決定 (I3)、讀取路徑與回傳內容沒被驗證 (I5)、`CurrencyMetadataService` 套不進鏡像 (I8)、暫停寫入的時間沒有量測依據 (I16)、回退目標的生命週期 (I17)、閘門以 actor 實作會重入 (M4)、重建重寫全部照片 (M5)。原始報告不進 repo，修正寫在下方各節。
- 第二輪架構審查 (2026-12-22) 與本 change 有關的項目：落地會拿空的共用資料庫清空 SwiftData、缺一個照片檔就永遠落地失敗、落地後每次不符都移開一份目錄、SwiftData 被隔離成空的之後影子副本會被清掉、匯入取快照沒有走寫入的序列化點、反向刪除沒有留下可查的編號。這些都要在 2.7.0 上架前定案，修正寫在下方各節。

## Goals / Non-Goals

**Goals:**

- 匯入完成的裝置上，每一次訂單、開團與主檔寫入都在共用資料庫以 Kotlin repository 重做一次，順序與 SwiftData 相同，且不因 App 被終止而默默遺失。
- 不符能被發現 (每次寫入的結果與回傳內容、每天的資料與讀取結果)、被記錄到可以追查的程度、被修復 (重建)，且不影響使用者。
- 裝置從 `08` 以上的 build 裝回 2.7.0 時，資料完整：SwiftData 先對齊共用資料庫再成為主要來源。
- 落地的任何兩步之間中斷、連續失敗、共用資料庫不可用或照片缺檔，使用者都有一個不會靜默遺失資料的出口；沒有任何情況會以空的一邊清空另一邊。
- 影子期統計與公式對照結果可在 App 內查到，作為 Phase 3 與 Phase 4 的進場依據。

**Non-Goals:**

- 不從共用資料庫讀資料給畫面 (屬 `08`)。
- 不改任何 Feature 的程式碼或行為。
- 不鏡像幣別快取 (`CurrencyMetadataService`)。

## Decisions

### Service 一律組成 mirrored，模式由引擎決定

- `OrderService`、`CampaignService`、`LookupService` 各有 `swiftData(database:)` (現有實作，原本 `liveValue` 的內容)。`liveValue` 以 `\.ledgerMirroring` 取得寫入協調者與 Kotlin 的入口，組成 `OrderMirror`、`CampaignMirror`、`LookupMirror`；沒有注入時回報問題並只寫 SwiftData。
- 第二個資料庫的實作是 `SharedOrderAdapter`、`SharedCampaignAdapter`、`SharedLookupAdapter`：經 `:data` 的 iOS 入口呼叫 Kotlin repository，參數與結果的轉換沿用 `06` 匯出器的函式，產生的也是同一個 Service 型別。
- `MirroredPair<Service>` 收一個以 Service 為參數的 closure，先後以兩個 Service 執行它，兩邊的參數因此一定相同。三個 `…Mirror` 只列出操作名稱與回傳內容怎麼攤平。
- 每次寫入由 `LedgerWriteCoordinator` 依當下的「寫入許可」決定第二個寫入怎麼處理：
  - `shadow`：SwiftData 寫完後排進第二個佇列並立刻執行。
  - `holding` (已取得快照，還沒匯入完或還沒比完)：同上，但佇列暫不執行，結束後依序套用。
  - `primaryOnly` (尚未取得快照、需要處理、共用資料庫不可用)：只寫 SwiftData，序號留下缺口。
- 進入 `shadow` 只有兩條路：有一份確認相同的快照，或啟動時沒有疑點。
- 讀取閉包只呼叫 SwiftData。SwiftData 寫入失敗時不呼叫第二個寫入。第二個寫入的失敗或結果不同不改變回傳給呼叫端的結果，也不延遲呼叫端。
- Preview 與 snapshot：三個 Service 的 `previewValue` 改為明確的 `.swiftData(database:)` (Preview 的記憶體 database)，不經 `liveValue`，不需要 Koin、檔案或引擎。
- `CurrencyMetadataService` 維持只有 SwiftData，不鏡像 (它的寫入含網路與過期判斷，同參數再做一次會變成第二次網路請求)；共用資料庫的幣別表在 `08` 切換時由 Swift 的編排填入 (`05` 的資料原語)。
- 仍只有一個 `BuyLedgerDatabase` 實例 (`ios-data-layer` 規則)；守門測試若因結構改變失敗，調整守門條件而不放寬其意圖，並在 PR 說明。
- 決策來源：依架構審查建議，寫法由主對話代選 (`decisions.md` S1、S2)。未採用「`liveValue` 依完成標記選擇組合」：依賴第一次求值就定型，匯入在根畫面之後才完成，同一次執行內之後的寫入都不會鏡像。

### 寫入依序處理，並以持久化序號偵測遺失

- **兩個序列化點**：`06` 的 `MigrationEngine` 執行長工作 (啟動判斷、匯入、比對、重建、落地、公式對照)；`LedgerWriteCoordinator` 執行每一筆寫入與取快照。引擎可以等協調者，協調者與第二個寫入都不等引擎，只送出請求後返回。
- `LedgerWriteCoordinator` 有兩個先進先出的佇列 (`SerialWorkQueue`)：
  - 寫入佇列：意圖序號加一並寫檔 → 寫 SwiftData → 依許可排進第二個佇列。SwiftData 完成的順序就是第二個寫入執行的順序，兩個寫入不會交錯。許可只在這個佇列的工作內改變。
  - 第二個佇列：依序套用到共用資料庫並記下結果，以背景優先權執行。
- **硬規則**：寫入佇列裡的工作只碰 SwiftData、鎖與序號檔，不等待任何 Kotlin 呼叫。共用資料庫慢或卡住時，存檔仍會完成。
- **取快照** (匯入、重建與比對共用)：在寫入佇列內讀 SwiftData、記下當下的意圖序號 (基準)、許可改成 `holding`，並在第二個佇列放一件「分界」工作，執行到它時暫停該佇列。引擎在寫入佇列外等分界，之後共用資料庫的內容就固定在基準，直到恢復或停止。
- **停止** (匯入與重建開始、比對或匯入失敗、需要處理)：在寫入佇列內改成 `primaryOnly`、丟棄還沒執行的第二個寫入並留下缺口；引擎在寫入佇列外等執行中的一件結束，之後才開始匯入。
- **序號** (`06` 的序號檔 `BuyLedger-migration-sequence.json`，經 `MigrationStateStore`)，由純值型別 `MirrorSequenceTracker` 計算：
  - `writeIntentSequence`：每一筆寫入在 SwiftData 之前加一並寫入，不論許可。
  - `secondaryAppliedSequence`：處理完的最後一筆，沒有缺口時才寫入。SwiftData 寫入失敗時也排一件只推進序號的工作。
  - `unresolvedMismatchSequence` (新欄位)：結果不同而還沒比對的最後一筆，和已套用序號在同一次寫入保存。
  - 序號檔不在，或兩個序號不等，表示有缺口；預設值是意圖 1、已套用 0，其他欄位先建立檔案時仍表示有缺口。
  - 有缺口時的結果不同只延長缺口，不記為不符。
  - 比對確認相同或匯入提交時結清到基準為止，之後才發生的保留。
- **不變條件**：任何時刻終止，只要共用資料庫有完成標記而內容和 SwiftData 不同，序號檔上一定看得出來。已知的例外都由每日比對找回：
  - 序號檔寫入失敗後立刻終止，或斷電。
  - 裝回 2.6.0 期間的寫入：2.6.0 不寫序號檔，之後再裝 2.7.0 時兩個序號仍然相等。
- 啟動時有缺口或未解決的不符，在顯示一般介面之前取快照，之後在同一件工作內比對 (不等隔天)。
- App 進入背景時以 `beginBackgroundTask` 爭取時間，涵蓋引擎目前的工作與還沒套用的寫入；實作放 `App/`。
- 寫入頻率低 (估計每分鐘數次以內，以 2.7.0 的遠端摘要中的寫入次數確認)，每次寫入多兩次小檔的原子寫入可以接受。
- 決策來源：依架構審查與開工前的設計審查，由主對話代選 (`decisions.md` W1 至 W7)。未採用「以 actor 閘門在方法內 `await` SwiftData 寫入」：actor 會重入，兩個寫入可能交錯。未採用「排進 `06` 引擎的佇列」：匯入期間的存檔要等冷備份與全部照片。未採用「佇列只在記憶體」：App 被終止時遺失，要等隔天比對才發現。

### 每次寫入比對結果分類與回傳內容

- 第二個寫入完成後比較兩邊的結果代碼與回傳內容，得到三種結果：
  - 相同。
  - 不同 (包含失敗)：記一筆 `MigrationIssue` (`shadowResultMismatch`，操作名、兩邊的結果代碼、不同的欄位名)，送出比對請求，由比對決定是否重建。
  - 不明 (取消，或無法確定是否已提交)：記成缺口，用自己的代碼 `shadowResultUnknown`，同樣送出比對請求。
- 回傳內容由各 Feature 攤平成欄位名加文字行 (沿用 `06` 的 `DatasetLine` 與 `DatasetValue`)，逐位元組比較：商品的 `id` 每次讀出都重新產生，不能用 `==`；Swift 的字串 `==` 會把正規等價的不同存法視為相等。紀錄只寫欄位名，不寫內容。
- 記錄編號：訂單與開團記編號；主檔、費用項目與訂單來源的鍵是使用者取的名稱，只記種類。
- 主檔目錄連同順序一起比：Kotlin 端以 iosMain 的 `NameCollator` 排序 (`05`)，adapter 不重新排序。例外是主檔編輯回傳的「受影響訂單」，SwiftData 的查詢沒有指定順序，兩邊都先依編號排序。
- adapter 的錯誤：編號重複對應既有的錯誤；業務拒絕轉成 Swift 的拒絕值後比較；其他失敗帶 Kotlin 的診斷碼。商品數量超出 32 位元整數時算失敗 (`unstorableValue`)，不夾到上限。
- 沒有回傳內容的寫入在當下只能比結果代碼，內容由每日比對負責。
- 決策來源：依架構審查建議，寫法由主對話代選 (`decisions.md` S3、S4)。未採用「只比結果分類」：Kotlin 寫入的回傳內容要到切換當天才第一次被使用。

### 每天比對資料與讀取結果，不符時保留差異後重建

- 時機：一般介面出現、匯入之後固定送一次每日比對；之後每次回到前景送一次 (`scenePhase` 變為 `active`)。今天比對過而且沒有疑點就不做，日期以注入的時間與曆法判斷。另外在啟動時有疑點、寫入結果不同或不明、狀態頁的「立即比對」時執行。全部以請求交給引擎，同種請求合併。
- 存檔只等待 SwiftData 端的讀取：一次 `read` 取得不含照片的列快照與 SwiftData 端的讀取探針。共用資料庫的快照、探針、照片與雜湊都在寫入恢復之後才讀，內容由 `holding` 固定在同一個時點。
- 共用資料庫端的列快照：`05` 的 `DatasetChecksum.compute` 把讀列、雜湊與照片檢查放在同一次獨占操作。本 change 在 `:data` 把它拆成三步並各自提供入口：在獨占區段內讀出不帶照片位元組的帳本快照 (含完整的提醒連結清單，`fetchReminderLinks()` 同一個開團只留一筆)、對快照計算 checksum 的函式、照片檢查 (在獨占區段外檢查，判為不在或毀損的再回到區段內複查一次，避免和剛提交的刪檔相撞)。`compute` 保留為三者的組合，對照檔與黃金向量不變。
- 比對內容：各實體的逐筆雜湊、依幣別的控制總額、讀取探針的內容與順序，以及照片 (日常模式：共用資料庫端只確認檔案存在與位元組數，SwiftData 端逐筆讀出照片算雜湊)。配對以種類加鍵的 UTF-8 位元組分組，同一個鍵可以有多筆。
- 第一輪只有照片不同時，先套用保留的寫入，再取一次快照只重讀那幾筆，仍不同才算不符。結清只到第一次的基準。
- 讀取探針：`fetchOrders`、`fetchCatalog`、`fetchCampaigns`、各付款方式的 `countOrders`、`fetchReminderLinks`。探針放在各 Service 旁 (帶 Feature 型別)，經 `App/` 註冊給引擎，回傳攤平後的內容。不同時記 `shadowReadMismatch`。
- 結果與處置：

| 比對之前的疑點 | 資料相同 | 資料不同 |
| --- | --- | --- |
| 沒有 | 記為相同 | 不符次數加一，重建 |
| 有缺口 | 結清，不計數 | 佇列遺失次數加一，重建 |
| 結果不同過 | 不符次數加一，結清，不重建 | 不符次數加一，重建 |

  - 只有讀取探針不同而資料相同時，不符次數加一但不重建：重建不會改變讀取的規則。
- **重建是同一件工作的後半段**：先在一個 Kotlin 交易內寫入差異 (實體、記錄編號、不同的欄位名，不含值；逐筆雜湊相同但控制總額不同時記總額的種類與幣別)、次數與 `shadowRebuildPending`，寫不進去就不重建；再依 `06` 的匯入流程匯入：SwiftData 的紀錄與照片全部讀出並交給匯入器之後，才就地清空 (`LedgerReset.clearLedger`) 並寫入，讀到一半失敗時共用資料庫的內容不變。`shadowRebuildPending` 隨清空消失，下次啟動看到它就直接重新匯入，不再計一次。
  - 共用資料庫的照片檔不在或毀損也算不符，重建時由匯入以驗證過的暫存檔補上或取代 (`05`)。
  - 就地清空成立的條件是 SwiftData 為主要來源而且已落地 (`06` 的兩道檢查)；落地過的裝置也一樣，因為落地驗證通過後共用資料庫不再是唯一的副本。重建不移開目錄，執行中不更換連線；唯一的例外是可能唯一有訂單的共用資料庫，見「SwiftData 沒有訂單而共用資料庫有時由使用者決定」。
  - 例外：SwiftData 沒有任何訂單而共用資料庫有時，不重建，見下一節。
- **中斷次數**：匯入、重建、比對與公式對照共用 `unfinishedImportCount`，連續 5 次沒做完就停止自動執行，許可維持 `primaryOnly` 並顯示需要處理，直到使用者按「重新檢查」。
- 本節只適用於 SwiftData 為主要來源的期間；`08` 以 MODIFIED 把它限定在尚未記錄切換的裝置。
- 量測：4.1 在實機量測存檔等待的時間與總時間並記錄 (`decisions.md` G1 的估算是 0.1 至 0.3 秒與 1 至 2 秒)；等待超過 1 秒時先 `/spectra-ingest` 調整探針範圍，不直接上 2.7.0。
- 決策來源：依架構審查建議，寫法與 1 秒的門檻由主對話代選 (`decisions.md` C1 至 C5)；落地後就地清空依第二輪審查建議。未採用「只比整體與分項 checksum」：指不出是哪幾筆，重建又清掉出問題的資料庫，Phase 3 閘門要的原因就查不到。未採用「曾為主要來源就每次移開再重建」：每次不符都多一份含照片的目錄，2.7.0 沒有清理它們的入口，空間不足時匯入前提也不成立。

### SwiftData 沒有訂單而共用資料庫有時由使用者決定

- 情境：SwiftData 打不開，使用者在既有的 PersistenceFailure 畫面選「改用空白資料庫繼續」(store 移到 `Recovered-<n>`)，重新啟動後 SwiftData 是空的，共用資料庫卻有完整的影子副本。照一般規則，下一次比對會以空的 SwiftData 重建，把唯一讀得到的副本清掉。
- 啟動時 (根畫面之前) SwiftData 為主要來源、訂單數為 0，而共用資料庫的訂單數大於 0：顯示阻擋畫面，只寫兩邊的訂單筆數，選之前不寫任何資料。這項檢查不看完成標記：匯入寫完帳本、還沒寫標記時被終止，共用資料庫也可能是唯一的一份。
  - 「用共用資料庫的資料還原」(只在有完成標記時提供)：先在一次原子寫入內把狀態檔改為 `primaryStore = shared`、`everSharedPrimary = true`、`switchedAt` (這時共用資料庫才是完整的一邊)，再執行完整的回退落地程序，SwiftData 由共用資料庫填滿後回到以 SwiftData 為主要來源。還原到一半中斷時，下次啟動照落地程序接著跑，不會把只填了一部分的 SwiftData 當成完整的來源。`MigrationMeta.primarySwitchedAt` 由落地的第一個交易補寫。
  - 「維持空白並繼續」：再確認一次後，在同一件工作內匯入空的 SwiftData (匯入時會清空共用資料庫)。空間不足而沒有做成時，改顯示需要多少空間。
- 匯入與重建清空共用資料庫之前，匯入器再檢查一次同樣的條件；只有「維持空白」這一次可以略過。
- 啟動準備連續 3 次沒做完而不開啟共用資料庫時，無法做這項檢查。這時 SwiftData 沒有訂單 (或讀不到筆數)，就在序號檔記下 `keepsLedgerOnRebuild`：之後要重建時改為移開共用資料庫，不就地清空。
  - 匯入器先確認 SwiftData 有訂單才記下移開；仍沒有訂單時回報 `legacyStoreEmpty`，下次啟動照樣由使用者選擇還原或維持空白。
  - 匯入完成、比對相同、落地完成 (兩邊都已確認相同) 或已經移開之後清掉這個記號，之後的重建恢復就地清空。
  - 這個移開不受「已有三份就不再自動移開」限制：不移開就只能清空唯一的一份，而每次略過檢查的啟動最多移開一次。
- 執行中的比對遇到同樣情況 (例如刪掉最後一筆訂單而它的第二個寫入遺失)：不重建，記一筆 `legacyStoreEmpty`，許可改為 `primaryOnly`，顯示需要處理；使用者新增訂單後的下一次比對照常處理，否則下次啟動顯示上面的畫面。
- `08` 的 build 在切換之前沿用同一個檢查 (兩個選項的後續由 `08` 定義)，不會以空的 SwiftData 重建後切換。
- 決策來源：停在需要處理而不重建依第二輪審查建議；在根畫面之前提供兩個選項與不看完成標記由主對話代選 (`decisions.md` C6)。未採用「只在狀態頁顯示需要處理」：使用者若先在空的帳本新增訂單，SwiftData 不再是空的，下一次比對就會清掉共用資料庫。

### 回退落地程序

- 2.7.0 是 `08` 之後到寫回停止為止唯一以 SwiftData 為主要來源的回退目標，上架後程式碼凍結，所以落地程序與它的每一條失敗出路都在本 change 完成 (`08` 沿用其中的 `ReverseAlignment` 與補照片)。
- **啟動判斷** (根畫面之前，由上往下，先成立的先處理)：

| 順序 | 情況 | 處置 |
| --- | --- | --- |
| 1 | 狀態檔的 `schemaVersion` 高於 1 | 阻擋：資料由較新的版本建立，請裝回較新的 build；不寫任何檔 |
| 2 | SwiftData 啟動狀態為 degraded | 既有的 PersistenceFailure 畫面 |
| 3 | 狀態檔不能用 | 不在、寫不出新的，而且推斷是 SwiftData 為主：進入一般介面，只寫 SwiftData，不碰共用資料庫。存在但讀不到，或推斷不出主要來源：阻擋 `stateFileUnavailable`，不寫任何檔 |
| 4 | 啟動準備連續 3 次沒做完 | SwiftData 為主：進入一般介面，不碰共用資料庫；SwiftData 沒有訂單時先記下 `keepsLedgerOnRebuild`。共用資料庫為主：阻擋 `sharedUnavailable` |
| 5 | 有 `pendingMoveAside` | 接著做完移開 (`06`)，以 SwiftData 為主要來源繼續 |
| 6 | `primaryStore = swiftData` | 狀態檔的 `landedAt` 和 `MigrationMeta` 的不同時補寫後者並清掉落地的兩個暫存鍵 (補寫不進去仍然放行)；共用資料庫的檔案存在但打不開時自動移開 (`06`)；再做「SwiftData 沒有訂單而共用資料庫有時由使用者決定」的檢查；其他進入一般介面 |
| 7 | `primaryStore = shared` 但沒有切換的時間 (推斷時打不開共用資料庫)，而且讀得到它的紀錄 | 重新推斷並寫檔，再從頭判斷；寫不進去時阻擋 `stateFileUnavailable` |
| 8 | `primaryStore = shared`，共用資料庫不可用 | 阻擋 (見「共用資料庫不可用」) |
| 9 | `primaryStore = shared`，`landingAttemptCount` 已達 2 | 阻擋，不自動再跑，提供「重試」與「以這台裝置上的舊資料繼續」 |
| 10 | `primaryStore = shared` | 執行落地 |

- 判斷是純函式：`LaunchFacts` 進、`LaunchDecision` 出。`LaunchPreparation` 重複「收集狀況 → 決定 → 執行」直到放行或阻擋；每一步 (`LaunchStep`) 在同一次判斷最多執行一次，由 `LaunchFacts.attemptedSteps` 記錄，失敗時不影響放行。
- 第 1 至 4 列在開啟共用資料庫之前判斷 (開啟就可能產生檔案)。
- 第 4 列的次數 `unfinishedLaunchCount` 存在序號檔：開啟或移開之前加一，得出放行或阻擋的結果才歸零 (檢查途中終止也算)，略過時不歸零；使用者按「重試」或「重新檢查」時歸零。落地自己計次，開始落地就先歸零。
- **共用資料庫不可用**：以 `05` 的 `openExisting` 判斷，下列任一種都算，視同共用資料庫不在，不落地、不對齊、不補寫。Kotlin 回傳帶診斷碼的結果，畫面顯示分類，log 記代碼：
  - 檔案不在、打不開 (schema 版本比這個 build 新另列一種)，或 `quickCheck()` 不是 `ok`。
  - 沒有匯入完成標記 (`importCompletedAt`)：它是還沒填入資料的資料庫，不能當成主要來源。
  - 訂單數為 0 而 SwiftData 的訂單數不為 0：`ReverseAlignment` 會把 SwiftData 清空，所以由使用者決定。
- **落地步驟** (引擎的 `landing` 模式，`preparing` 畫面)：
  1. 清掉沒有完成的暫存備份 (`06` 的 `removeUnfinishedBackups`)，確認空間足夠寫一份冷備份；不足時阻擋並說明需要的空間，不計入次數。上次落地的備份已經寫好時不用再檢查空間。
  2. 在一個 Kotlin 交易內把 `landingAttemptCount` 加一、還沒有 `landingBackupName` 時記下預定的目錄名、`primarySwitchedAt` 比狀態檔舊時補寫。
  3. 寫冷備份 `MigrationBackups/landing-<UTC 時間>/` 並驗證，使用記下的目錄名。重跑時該目錄仍在就沿用，不重寫，落地前的那一份不會被擠掉。
  4. 補照片：以驗證模式檢查共用資料庫引用的每個照片檔；缺少或毀損的，從 SwiftData 找雜湊等於記錄值的位元組 (先找同一筆訂單，再找其他訂單)，寫成暫存檔後以 `PhotoStore.restore` 補回，記一筆 `photoFileRestored`。SwiftData 也沒有的記一筆 `photoFileMissing` (訂單編號與雜湊)，繼續下一步；結果帶著每一筆訂單缺少哪幾張。
  5. `ReverseAlignment`：以兩邊的逐筆雜湊找出差異，以共用資料庫為準更新 SwiftData。
     - 照片以外的差異在一次 `write` 內完成：先新增與更新，最後才刪除共用資料庫沒有的記錄 (訂單、主檔、開團、提醒、費用項目)。合併訂單的新舊兩邊因此不會分在兩次寫入。
     - 照片只在雜湊清單不同的訂單上重寫，從共用資料庫的照片路徑逐筆讀出，每次 `write` 最多 50 筆，記憶體只持有一批；有 `photoFileMissing` 的訂單寫入其餘找得到的照片，一張都找不到時才不動它的照片。
     - 開始前再檢查一次護欄 (有完成標記；不是「共用資料庫 0 筆而 SwiftData 不為 0」)，不成立就回傳拒絕。這道檢查在 `ReverseAlignment` 內，`08` 的呼叫也受它約束。
     - 刪除之前先為每一筆被刪的記錄寫一筆 `alignmentRemoved` (訂單與開團記編號；主檔只記種類與快照內的位置，不記名稱)，細節記這次的冷備份目錄名：相同的問題只留一筆，帶著目錄名才分得出是哪一次落地刪除的，也用它計算這次落地 (含中斷重跑) 的刪除筆數。
  6. 以驗證模式比對兩邊 checksum；不同時從步驟 5 重來一次，仍不同則失敗。有 `photoFileMissing` 時算不出整體 checksum，改比其餘內容的逐筆雜湊與找得到的照片：相同時以「照片無法補回」結束，不同時一樣重來一次。
  7. 相同：記錄新增、更新、刪除的筆數 (`alignmentCount`、`alignmentLastAt`、`alignmentLastResult`)，然後在一次原子寫入內把狀態檔改為 `primaryStore = swiftData`、`everSharedPrimary = false`、`landedAt`、`writerBuild`。這一次寫入是落地是否完成的唯一分界。`landedAt` 取「現在」與「`switchedAt` 加一毫秒」的較大者，使用者把時間調回去時共用資料庫也不會被當成還沒落地。
  8. 收尾：`MigrationMeta` 寫入同一個 `landedAt` 並刪除 `landingAttemptCount`、`landingBackupName`、`landingStop`；結清序號；進入 `shadow`。
- **中斷**：第 7 步之前中斷，狀態仍是 `shared`，下次啟動重跑，逐筆雜湊讓重跑只處理剩下的差異。第 7 步之後中斷，下次啟動由上表的第 6 列補寫，有疑點時多跑一次比對。
- **失敗**：不改狀態檔、不清空也不重建共用資料庫，顯示阻擋畫面，說明資料無法以這個版本開啟，可裝回較新的 build 繼續使用，並提供「重試」。停下的原因 (不同、照片找不到、失敗) 記在 `landingStop`，下次啟動直接顯示同一個原因；沒有記錄時才說是中斷。
- **「以這台裝置上的舊資料繼續」** 是阻擋畫面的另一個出口，在下列情況提供：共用資料庫不可用；狀態檔不能用；落地已開始兩次仍沒有完成 (含中途被系統終止，讓反覆當機也有出路)；照片無法補回。
  - 畫面寫明兩邊的訂單筆數，讀不到的一邊顯示「—」。共用資料庫不可用時寫明最後一次成功寫回之後的資料會不見；落地做過一部分時寫明部分資料可能已經更新；照片無法補回時寫明其他資料已經更新完，只少哪幾筆訂單的照片。
  - 使用者確認後：寫冷備份 (`landingBackupName` 那一份還在就沿用) → 依 `06` 的 `moveAside`，第一步的原子寫入同時設定 `primaryStore = swiftData`、`landedAt` 與 `pendingMoveAside` → 移開共用資料庫 → 進入一般介面，在背景依 `06` 從 SwiftData 匯入。任何兩步之間中斷都依上表的第 5 列接著做。
  - 狀態檔讀不到時，先把它改名保留 (`…-unreadable-<UTC 時間>.json`)，再寫新的。
  - 因為啟動準備連續終止而選這個出口時，這次不移開也不開啟共用資料庫，只進入一般介面，下次啟動再移開。
  - 不自動走這條路。
- 決策來源：落地程序依架構審查建議由主對話代選；分批筆數與重試一次由主對話代選；「以舊資料繼續」(確認後寫冷備份、移開而不刪、再從 SwiftData 匯入) 是使用者決定 (2026-12-22)。第二輪審查 (2026-12-22) 依建議加入：完成標記與 0 筆護欄 (原本中斷在「移開」與「改狀態檔」之間時，會拿空的共用資料庫清空 SwiftData)、補照片、刪除前記錄編號、沿用同一份冷備份、走「以舊資料繼續」也寫 `landedAt`、落地失敗兩次的出路。啟動判斷的第 3、4 列、備份名稱先記、刪除排最後與一次寫完照片以外的差異，依開工前的設計審查由主對話代選 (`decisions.md` L1 至 L5)。未採用「2.7.0 直接以 SwiftData 重建共用資料庫」：SwiftData 可能落後，會刪掉只存在於共用資料庫的寫入。

### 根畫面的準備中與阻擋狀態

- `RootLaunchFeature` 的關卡擴充為 `checking` (判斷通常很快，只顯示空白背景)、`preparing` (落地或執行使用者選的動作)、`blocked(block)` 與 `ready`。`RootView` 依序判斷：較新版本的阻擋畫面 → PersistenceFailure → 關卡 (準備中或阻擋畫面) → 一般介面，與「回退落地程序」的啟動判斷同一個順序。一般介面的 `.task` 只在 `ready` 之後才送出，reducer 也再檢查一次，開團與主檔載入因此讀到落地後的資料。
- `blocked` 的原因與動作：

| 原因 | 動作 |
| --- | --- |
| `newerState` | 說明裝回較新的 build |
| `stateFileUnavailable` | 重試、以這台裝置上的資料繼續 (分不出哪一份較新，所以不稱為舊資料) |
| `insufficientSpace` | 重試，並寫明需要多少空間 |
| `sharedUnavailable` | 重試、以這台裝置上的舊資料繼續 |
| `landingFailed` (第一次) | 重試 |
| `landingFailed` (第二次以後) | 重試、以這台裝置上的舊資料繼續 |
| `landingFailed` (照片無法補回) | 重試、略過找不到的照片並繼續 |
| `legacyStoreEmpty` | 用共用資料庫的資料還原 (有完成標記時)、維持空白並繼續 |

- 每一種原因至少有一個使用者在裝置上就能完成的動作，或明確指出要裝哪一個 build。原因型別提供可用動作的清單，畫面只畫清單內的按鈕；測試確認除了 `newerState`，清單都不是空的。
- 動作送出時帶著使用者看到的原因，引擎執行時和目前的原因不同就丟棄 (兩個視窗各選一個動作時，後者不會用在別的情況)。
- 引擎公布 `MigrationStatus` (關卡、模式、最近一次讀到的共用資料庫狀態、兩邊的筆數)，根畫面與狀態頁都從它取得內容，不自己開啟共用資料庫。
- 請求以 `acceptance` 宣告何時可以執行：一般介面出現之前 (啟動判斷與阻擋畫面的動作)、每次啟動一次 (自動匯入)、隨時 (比對、公式對照、重新檢查)。送出與取出執行時各檢查一次，不接受時留下 log。
- 啟動時引擎先判斷是否需要落地；不需要時直接 `ready`，沒有中間畫面 (與 `persistence-failure-recovery`「Failure state is decided before first render」同一原則)。
- 準備中與阻擋畫面不顯示帳本內容 (只顯示訂單筆數與受影響的訂單編號)；會改變主要來源或清空資料的動作 (以舊資料繼續、還原、維持空白) 在 App 鎖啟用時先要求解鎖。字串加入 `zh-Hant` 與 `en`，畫面依 `ios-hig-ui-ux` 審查。
- `08` 的切換程序沿用這兩個狀態。
- 決策來源：依架構審查建議 (原本 `08` 宣稱的既有啟動中狀態不存在)，提前到本 change 是因為落地程序需要它；原因與動作的對應由主對話代選 (`decisions.md` L2、L5)。

### 影子期統計與狀態頁

- 使用 `05` 列出的鍵：`shadowStartedAt` (第一次進入 `shadow` 的時間)、`shadowWriteCount`、`shadowCheckCount`、`shadowMismatchCount`、`shadowQueueLostCount`、`shadowLastCheckAt`、`shadowLastCheckResult`，以及落地的 `alignmentCount`、`alignmentLastAt`、`alignmentLastResult`。清空帳本表不影響它們；`06` 的移開會把它們帶進新資料庫 (舊資料庫讀不到時從零開始，並有一筆 `migrationMetaLost`)。
- 狀態頁新增「影子期」區段：開始日期、已進行天數、寫入次數、比對次數、不符次數、佇列遺失次數、最後比對時間與結果、最近一次落地的時間與筆數、「立即比對」按鈕 (只送請求)；不符紀錄列在異常清單 (代碼、實體、編號、欄位名或操作名)。另有「公式對照」區段 (見下一節)。
- 最近一次落地的刪除筆數不為 0 時，區段內多一列提示：刪除的筆數、可在異常清單查到編號，以及落地前冷備份的目錄名。
- `08` 的進場閘門依 `kmp-migration-governance` 的 Phase 3 條件以這些數字與不符紀錄判斷。
- 決策來源：主對話代選；佇列遺失與語意不符分開計數依架構審查建議；刪除筆數的提示依第二輪審查建議 (切換後若裝回 2.6.0 以下寫入，那些寫入在落地時會被刪除，要讓使用者看得到)。

### 公式對照

- Phase 4 的閘門要求「以裝置上的實際資料分別用 Swift 與 Kotlin 公式計算，零不符」，由本 change 實作 (`04` 已放寬「不提供 Swift 呼叫公式的 API」)。
- `:bridge` 加只給診斷用的入口 `FormulaReconciliation`：輸入是一筆訂單計算公式所需的欄位 (金額與費率為正規化十進位字串、時間為 epoch 毫秒)，輸出是 `order-financial-formula` 定義的各項結果 (字串)；另有月份彙總的入口，輸出總覽統計 (`DashboardStats`) 的營業額、成本、獲利與毛利率。入口在 `BuyLedgerShared.swift-api.txt` 中，`SharedBridgeTests` 有呼叫。Swift 端的型別叫 `FormulaComparison`，不與入口同名。
- 月份彙總涵蓋全部資料：對每一個有訂單的月份，各以該月為基準計算一次並比較。兩端都沒有「全期營收與毛利」的公式，不為對照新增財務公式 (`decisions.md` F1)。
- 執行：每天比對時在暫停之外，以同一份 SwiftData 列快照，Swift 以 App 現有公式計算、Kotlin 經診斷入口計算，逐筆逐項、逐月逐項比較字串；狀態頁另有「立即對照」。不同時記 `formulaMismatch` (訂單編號或月份，加上公式項目名，不含值)，更新 `formulaCheckCount`、`formulaMismatchCount`、`formulaLastCheckAt`。
- 放置：逐筆對照只用 `Core/Domain/` 的型別，放在 `Core/Migration/Formula/`；月份彙總以 `DashboardStats` 計算，探針放在 `Features/Dashboard/Domain/` 旁，是吃 `[LedgerOrder]` 的純函式，經 `App/` 註冊給引擎。
- 對照與資料庫無關 (輸入都來自 SwiftData)，所以不受重建影響；`10` 起公式改由 Kotlin 提供時，本對照的結果是 Phase 4 閘門的證據。
- 決策來源：依 `01`、`04` 的交接 (第 1 批主對話代選)，入口形狀由主對話代選。

### 遠端摘要

- 每次 checksum 比對後以 Crashlytics non-fatal 記錄一次：結果、各實體筆數、不符的實體名 (實體類型，例如 `order`)、影子期天數、比對與不符次數、寫入次數；不含任何使用者內容或識別碼。
- 另在落地完成或失敗時記錄一次：結果、新增、更新、刪除的筆數與耗時。公式對照的結果併入比對摘要 (對照次數與不符數)；佇列遺失次數併入比對摘要。
- 決策來源：主對話代定，受 `telemetry-transparency` 約束。

### Swift 端的放置

- `Core/Migration/` 依移除的時點分目錄：
  - `Mirroring/` (`09` 移除)：佇列、寫入協調者、許可、序號追蹤、`MirroredPair` 與依賴鍵。比對也用到的 `ReturnedContent`、`ReturnedContentDifference`、`MirroredWriteOutcome`、`MirroredOperationError` 與 `MirrorSequenceTracker.Suspicion`，在 `09` 刪除這個目錄之前先移到 `Comparison/`。
  - `Comparison/`、`Alignment/`、`Launch/`、`Formula/` (`13` 移除)：比對、`ReverseAlignment` 與補照片、啟動判斷與落地、公式對照。只用 record、`06` 的資料集型別與 `Core/Domain/`，不引用 Feature 型別。
- 各 Service 旁 (`Features/<Feature>/Data/`)：`Shared…Adapter` (`12` 移除)、`…Mirror` (`09` 移除) 與讀取探針 (切換後的每日比對仍要用，跟著比對在 `13` 移除；`09` 刪除 `…Mirror` 之前先把探針移出來)。
- `App/`：`MigrationAssembly` 建立引擎、狀態檔、寫入協調者與共用環境各一次，把 adapter、探針與引擎接起來，並一起交出；背景時間也在這裡。
- 新的守門：`Core/Migration/` 只有 `ReverseAlignment` 可以呼叫 SwiftData 的 `write`；`.swiftData(` 只出現在三個 Service 的主檔，`…Mirror(` 另外只能出現在 `MigrationAssembly` (取得讀取探針)；`:data` 與 `:migration` 給 Swift 的每個入口都有 Swift 測試。
- 決策來源：依 `06`「Swift 端的放置」、架構審查建議 I14 與開工前的設計審查。

### Phase 2 依固定順序收尾

- 順序：本 change 的 PR 同時帶實作與版號 (`MARKETING_VERSION` 2.7.0、build 號為最大的 build tag 加 1，先 `git fetch --tags`) → 合併進 feature branch 並刪除 phase branch → 使用者做 Finder 本機備份 → 從 feature branch 以 `apps/ios/scripts/upload-testflight.sh` 上傳並標 `ios-v2.7.0-b<build>` → 記錄 2.7.0 的上傳日與到期日 (`08` 的閘門要用) → 使用者在實機確認 → 以短命分支 archive 本 change 並經自己的 PR 合併。
- 實機確認不通過時，修正走 `kmp/phase-2-fix-<m>`，版號維持 2.7.0、只加 build 號，確認通過後才 archive。
- `08` 合併之後 2.7.0 的程式碼不再改；`ios-v2.7.0-b<build>` 的 tag 也是 `08` 起每次出 build 前演練回退用的版本。`08` 至 `12` 可以在影子期間先在自己的分支開發 (`kmp-migration-governance`「Each phase starts only after its entry gate is met」)，影子期修正 2.7.0 時，修正要併進這些分支並重跑受影響的測試。
- 決策來源：`01` 的規格。

## Implementation Contract

- **啟動判斷**：以檔案組涵蓋「回退落地程序」表中的十列與 `sharedUnavailable` 的每一種成因 (檔案不在、截斷、`quick_check` 失敗、沒有完成標記、0 筆而 SwiftData 不為 0)；`sharedUnavailable` 的每一種成因下，SwiftData 的 checksum 在啟動前後相同，且沒有新增任何檔案。
- **組合行為**：`MirroredServiceTests` 以假的 primary、secondary 與引擎斷言：讀取只呼叫 primary；`shadow` 時寫入成功後 secondary 以相同參數被呼叫一次；primary 失敗時 secondary 不被呼叫；`holding` 時 secondary 在提交後才依序執行；secondary 每次都失敗時回傳給呼叫端的結果與只有 primary 時相同。
- **順序與序號**：兩個並發寫入的 secondary 呼叫順序等於 primary 完成順序；在 secondary 套用前終止後重啟，序號不等並立刻比對，不符計入 `shadowQueueLostCount` 而不是 `shadowMismatchCount`；secondary 永遠不返回時存檔仍然完成；停止雙寫後的寫入、遺失之後又成功套用的寫入、比對前終止的不符，重啟後都仍有疑點。
- **序號追蹤**：以窮舉的事件序列 (寫入成功與失敗、相同、不同、不明、停止、取快照、結清、終止) 走過狀態空間，每一步都檢查「內容不同時磁碟上一定有疑點」。
- **匯入期間的寫入**：匯入取得快照後寫入一筆訂單，匯入提交後該筆經 secondary 套用，下一次比對相同；在取快照之前拿到 `primaryOnly`、但延後提交的寫入 (以可控制完成順序的假 primary 模擬) 出現在快照內，下一次比對相同且不符次數為 0。
- **端到端**：以 V19 測試 store 完成匯入後，透過 `mirrored` Service 依序執行 `repository-scenarios` 中的操作，每次回傳內容相同，最後兩邊 checksum、逐筆雜湊、控制總額與讀取探針都相同。
- **不符與重建**：注入一個在 `removeCampaign` 少做一步的 secondary，執行後記錄不符與差異的記錄編號與欄位名，重建後兩邊相同，不符次數為 1；落地過的裝置重建時就地清空，沒有多出 `BuyLedger-shared-retired-*`，統計保留；清空之後、匯入提交之前終止，重啟後重新匯入且 SwiftData 不變。
- **SwiftData 沒有訂單**：SwiftData 為空、共用資料庫有 12 筆訂單時啟動顯示兩個選項；選還原後 SwiftData 有相同的 12 筆，還原寫到第 6 筆時終止再啟動會接著完成，共用資料庫始終是 12 筆；選維持空白後兩邊都是空的；執行中遇到時不重建並記 `legacyStoreEmpty`。
- **落地**：以「切換後共用資料庫多一筆訂單、少一筆主檔、一筆訂單的照片不同」的檔案組啟動，準備中畫面之後一般介面讀到與共用資料庫相同的資料，狀態檔為 `swiftData`，`landing-` 冷備份存在、被刪的主檔有一筆 `alignmentRemoved`、狀態頁提示刪除 1 筆與冷備份目錄；共用資料庫不在時顯示阻擋畫面且不匯入，確認「以舊資料繼續」後才移開並匯入。
- **落地的每兩步之間中斷後重啟**：在記下次數、冷備份改名、補照片、對齊寫到一半、驗證、改寫狀態檔、收尾之後各終止一次再啟動，最後都得到同一個結果：兩邊相同、狀態檔為 `swiftData`、恰好一份 `landing-` 冷備份 (內容是落地前的 SwiftData)、`landingAttemptCount` 不存在。「以舊資料繼續」在冷備份之後、改寫狀態檔之後、移開之後、匯入提交之前各終止一次再啟動，SwiftData 的 checksum 都不變，最後匯入完成。
- **移開被中斷後不會清空 SwiftData**：狀態檔為 `shared`、共用資料庫是剛建立的空資料庫 (沒有完成標記) 時啟動，顯示阻擋畫面，SwiftData 的訂單數不變；有完成標記但訂單為 0、SwiftData 有 300 筆時，直接呼叫 `ReverseAlignment` 也回傳拒絕。
- **照片缺檔**：共用資料庫少一個照片檔、SwiftData 有相同雜湊的位元組時，落地補回檔案並記 `photoFileRestored`，落地完成；兩邊都沒有時其他差異照樣寫進 SwiftData，阻擋畫面列出那筆訂單編號並提供「以舊資料繼續」，選了之後進入一般介面。
- **連續失敗**：驗證持續不同時，第一次失敗的畫面只有重試，第二次之後另有「以舊資料繼續」；落地開始後連續兩次被終止，第三次啟動不自動再跑並顯示同一個畫面。
- **公式對照**：以含多幣別、合併訂單與比例費用的測試資料執行，兩邊每筆每項相同；注入一個錯誤的 Kotlin 結果時記錄 `formulaMismatch` 且不含金額。
- **守門**：`Guards` 目錄的測試 0 失敗；`checkSwiftInterface` 通過。
- **UI**：狀態頁影子期與公式對照區段、準備中與阻擋畫面的 snapshot (淺色與深色)；UI automation 在模擬器實際新增一筆訂單後，狀態頁的寫入次數加 1。
- **2.7.0**：TestFlight 上有 2.7.0，提交有 tag，上傳日與到期日已記錄；使用者在實機確認狀態頁顯示匯入完成與影子期開始日期。
- **範圍外**：從共用資料庫讀取、切換、切換後的寫回。

## Risks / Trade-offs

- [每次寫入多一次狀態檔的原子寫入] → 寫入頻率低；以 2.7.0 的遠端摘要確認寫入次數。
- [每天比對時寫入要等候] → 暫停只涵蓋清空佇列、取列快照與讀取探針；實機量測超過 1 秒時先調整範圍再出 build。
- [落地程序刪除 SwiftData 中共用資料庫沒有的記錄] → 落地前寫冷備份並保留原始備份；每筆被刪的記錄先留下編號，刪除筆數與冷備份目錄顯示在狀態頁。
- [落地失敗時擋住一般介面] → 寧可擋住也不讓使用者在落後的資料上繼續寫入 (再升級時會遺失)；阻擋畫面說明可裝回較新的 build，連續兩次沒完成時可以改用 SwiftData 繼續。
- [「共用資料庫 0 筆而 SwiftData 不為 0」也可能是使用者真的刪光訂單，而最後一次寫回遺失] → 這時多看到一次阻擋畫面，選「以舊資料繼續」後再刪一次即可；反過來放行的代價是清空整份帳本。
- [2.7.0 上架後無法修改，但它要處理 `08` 到 `12` 的所有回退] → `08` 起凍結共用資料庫 schema 與持久化值的形狀，直到寫回停止；落地程序只依賴 `05` 的 schema 與序列化。
- [狀態頁資訊增加] → 只在設定頁最下方的遷移狀態頁內，`13` 決定 3.0.0 後去留。

## Migration Plan

- 2.7.0 發佈前使用者做 Finder 本機備份；安裝後第一次啟動完成匯入、開始影子期。
- 回退：裝回 2.6.0，SwiftData 未受影響；2.6.0 不讀共用資料庫與遷移狀態檔。這條回退只在切換 (`08`) 之前成立：切換後裝回 2.6.0 以下，那段期間的寫入會在之後的落地或對齊被刪除，所以 `08` 出 build 時把 2.6.0 以下設為過期。
